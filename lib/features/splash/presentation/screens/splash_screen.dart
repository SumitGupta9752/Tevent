import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../main.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../auth/presentation/screens/email_verification_pending_screen.dart';
import '../../../auth/presentation/screens/login_screen.dart';
import '../../../role_selection/presentation/providers/role_switch_providers.dart';
import '../../../role_selection/presentation/screens/role_destination.dart';
import '../../../role_selection/presentation/screens/role_switch_screen.dart';
import '../../../../shared/services/push_notification_service.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  static const _minimumSplashDuration = Duration(milliseconds: 2100);
  bool _minimumElapsed = false;
  bool _autoLoginAttempted = false;
  bool _autoLoginInProgress = false;

  Future<void> _tryAutoLoginFromPendingCredentials() async {
    if (_autoLoginAttempted || _autoLoginInProgress) return;

    final creds = await ref.read(pendingAuthCredentialsStorageProvider).read();
    if (creds == null) return;

    _autoLoginAttempted = true;
    if (mounted) {
      setState(() => _autoLoginInProgress = true);
    }

    try {
      await ref
          .read(authControllerProvider.notifier)
          .login(email: creds.email, password: creds.password);
    } catch (error) {
      if (!mounted) return;

      if (error is FirebaseAuthException &&
          error.code == 'email-not-verified') {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<void>(
            builder: (_) => EmailVerificationPendingScreen(
              email: creds.email,
              password: creds.password,
            ),
          ),
          (route) => false,
        );
        return;
      }

      final shouldClearCredentials =
          error is FirebaseAuthException &&
          (error.code == 'wrong-password' ||
              error.code == 'invalid-credential' ||
              error.code == 'user-not-found');
      if (shouldClearCredentials) {
        await ref.read(pendingAuthCredentialsStorageProvider).clear();
      }
    } finally {
      if (mounted) {
        setState(() => _autoLoginInProgress = false);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(_minimumSplashDuration, () {
      if (!mounted) return;
      setState(() => _minimumElapsed = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authStateProvider, (previous, next) {
      final user = next.valueOrNull;
      if (user != null) {
        unawaited(
          ref
              .read(authRepositoryProvider)
              .ensureHosterProfile(user)
              .catchError((_) {}),
        );
        unawaited(PushNotificationService.registerCurrentUserToken());
        PushNotificationService.startInAppNotificationListener(user.uid);
      } else {
        unawaited(PushNotificationService.stopInAppNotificationListener());
      }
    });

    if (!_minimumElapsed) {
      return const _AnimatedSplashView();
    }

    final authState = ref.watch(authStateProvider);

    return authState.when(
      loading: _buildLoading,
      error: (error, stackTrace) => _buildError(context, error.toString()),
      data: (user) {
        if (user == null) {
          Future<void>.microtask(_tryAutoLoginFromPendingCredentials);
          if (_autoLoginInProgress) {
            return _buildLoading();
          }
          return const LoginScreen();
        }

        _autoLoginAttempted = false;

        final emailVerifiedState = ref.watch(
          currentUserEmailVerifiedProvider(user.uid),
        );

        return emailVerifiedState.when(
          loading: _buildLoading,
          error: (error, _) => _buildError(context, error.toString()),
          data: (isEmailVerified) {
            if (!isEmailVerified) {
              final pendingCredsState = ref.watch(
                pendingAuthCredentialsProvider,
              );
              final userEmail = (user.email ?? '').trim().toLowerCase();

              return pendingCredsState.when(
                loading: _buildLoading,
                error: (_, stackTrace) => LoginScreen(initialEmail: user.email),
                data: (creds) {
                  final hasMatchingPendingCreds =
                      creds != null && creds.email == userEmail;

                  if (hasMatchingPendingCreds) {
                    return EmailVerificationPendingScreen(
                      email: creds.email,
                      password: creds.password,
                    );
                  }

                  return LoginScreen(initialEmail: user.email);
                },
              );
            }

            final profileState = ref.watch(userProfileProvider(user.uid));
            final selectedRoleState = ref.watch(selectedRoleProvider(user.uid));
            final rolePickRequiredState = ref.watch(
              rolePickRequiredProvider(user.uid),
            );
            final optionsState = ref.watch(roleOptionsProvider(user.uid));

            return profileState.when(
              loading: _buildLoading,
              error: (error, _) => _buildError(context, error.toString()),
              data: (_) {
                return optionsState.when(
                  loading: _buildLoading,
                  error: (error, _) => _buildError(context, error.toString()),
                  data: (options) {
                    final enabledRoles = options
                        .where((option) => option.isEnabled)
                        .map((option) => option.role)
                        .toList();
                    if (enabledRoles.isEmpty) {
                      return const LoginScreen();
                    }

                    return selectedRoleState.when(
                      loading: _buildLoading,
                      error: (error, _) =>
                          _buildError(context, error.toString()),
                      data: (selectedRole) {
                        return rolePickRequiredState.when(
                          loading: _buildLoading,
                          error: (error, _) =>
                              _buildError(context, error.toString()),
                          data: (rolePickRequired) {
                            if (enabledRoles.length == 1) {
                              final singleRole = enabledRoles.first;
                              Future<void>.microtask(() async {
                                await ref
                                    .read(roleSelectionStorageProvider)
                                    .writeRole(user.uid, singleRole);
                                await ref
                                    .read(roleSelectionStorageProvider)
                                    .setRolePickRequired(user.uid, false);
                                ref.invalidate(selectedRoleProvider(user.uid));
                                ref.invalidate(
                                  rolePickRequiredProvider(user.uid),
                                );
                              });
                              return roleDestination(
                                singleRole,
                                userId: user.uid,
                              );
                            }

                            if (rolePickRequired) {
                              return RoleSwitchScreen(
                                userId: user.uid,
                                forceChoose: true,
                              );
                            }

                            final normalizedSelected = normalizeRoleLabel(
                              selectedRole,
                            );
                            if (normalizedSelected != null &&
                                enabledRoles.contains(normalizedSelected)) {
                              return roleDestination(
                                normalizedSelected,
                                userId: user.uid,
                              );
                            }

                            return RoleSwitchScreen(userId: user.uid);
                          },
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildLoading() {
    return const _AnimatedSplashView();
  }

  Widget _buildError(BuildContext context, String message) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 46),
              const SizedBox(height: 12),
              Text(context.l10n.t('splash.unableLoad')),
              const SizedBox(height: 8),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  if (!mounted) return;

                  setState(() {
                    _minimumElapsed = false;
                    _autoLoginAttempted = false;
                    _autoLoginInProgress = false;
                  });

                  Future<void>.delayed(_minimumSplashDuration, () {
                    if (!mounted) return;
                    setState(() => _minimumElapsed = true);
                  });

                  AppRestart.restartApp(context);
                },
                child: Text(context.l10n.t('common.retry')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnimatedSplashView extends StatefulWidget {
  const _AnimatedSplashView();

  @override
  State<_AnimatedSplashView> createState() => _AnimatedSplashViewState();
}

class _AnimatedSplashViewState extends State<_AnimatedSplashView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Color(0xFFFFF3F8),
              AppTheme.rose,
              AppTheme.accentYellow,
            ],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Positioned(
                top: -50,
                left: -40,
                child: _GlowCircle(
                  size: 170,
                  color: AppTheme.primaryPink.withValues(alpha: 0.14),
                ),
              ),
              Positioned(
                bottom: -80,
                right: -20,
                child: _GlowCircle(
                  size: 220,
                  color: AppTheme.secondaryPink.withValues(alpha: 0.18),
                ),
              ),
              Center(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, child) {
                    final curve = Curves.easeInOut.transform(_controller.value);
                    final scale = 0.94 + (curve * 0.10);
                    final offsetY = (0.5 - curve) * 14;

                    return Transform.translate(
                      offset: Offset(0, offsetY),
                      child: Transform.scale(scale: scale, child: child),
                    );
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 128,
                        height: 128,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.10),
                              blurRadius: 28,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.all(16),
                        child: Image.asset('assets/images/tevent_ico.png'),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Tevent',
                        style: textTheme.headlineMedium?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: 160,
                        child: LinearProgressIndicator(
                          minHeight: 4,
                          borderRadius: BorderRadius.circular(999),
                          color: AppTheme.primaryPink,
                          backgroundColor: Colors.white.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GlowCircle extends StatelessWidget {
  const _GlowCircle({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
