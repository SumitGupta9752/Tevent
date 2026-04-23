import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/services/firebase_error_mapper.dart';
import '../../../splash/presentation/screens/splash_screen.dart';
import '../providers/auth_providers.dart';
import 'login_screen.dart';

class EmailVerificationPendingScreen extends ConsumerStatefulWidget {
  const EmailVerificationPendingScreen({
    super.key,
    required this.email,
    required this.password,
  });

  final String email;
  final String password;

  @override
  ConsumerState<EmailVerificationPendingScreen> createState() =>
      _EmailVerificationPendingScreenState();
}

class _EmailVerificationPendingScreenState
    extends ConsumerState<EmailVerificationPendingScreen>
    with WidgetsBindingObserver {
  bool _isCheckingVerification = false;
  DateTime? _lastBootstrapSignInAt;
  Timer? _verificationPollingTimer;
  String _verificationStatus =
      'Verification pending. Please verify from the email link.';

  static const Duration _bootstrapRetryCooldown = Duration(seconds: 20);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future<void>.microtask(() {
      return ref
          .read(pendingAuthCredentialsStorageProvider)
          .save(email: widget.email, password: widget.password);
    });
    _verificationPollingTimer = Timer.periodic(
      const Duration(seconds: 6),
      (_) => _checkVerificationAndContinue(showPendingSnackBar: false),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _verificationPollingTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;

    // User may have verified from Gmail while app was backgrounded.
    Future<void>.microtask(
      () => _checkVerificationAndContinue(
        showPendingSnackBar: false,
        forceBootstrapSignIn: true,
      ),
    );
  }

  Future<void> _ensureSignedInForVerification({bool force = false}) async {
    final auth = ref.read(firebaseAuthProvider);
    final currentUser = auth.currentUser;
    final signedInEmail = (currentUser?.email ?? '').trim().toLowerCase();
    final targetEmail = widget.email.trim().toLowerCase();

    final needsBootstrap = currentUser == null || signedInEmail != targetEmail;
    if (!needsBootstrap) return;

    final now = DateTime.now();
    final lastAttempt = _lastBootstrapSignInAt;
    final canRetryByCooldown =
        lastAttempt == null ||
        now.difference(lastAttempt) >= _bootstrapRetryCooldown;
    if (!force && !canRetryByCooldown) return;

    _lastBootstrapSignInAt = now;
    final repository = ref.read(authRepositoryProvider);
    await repository.signInAndCheckEmailVerified(
      email: widget.email,
      password: widget.password,
      signOutIfUnverified: false,
    );
  }

  Future<void> _resendVerification() async {
    try {
      await ref
          .read(authControllerProvider.notifier)
          .resendVerificationEmail(
            email: widget.email,
            password: widget.password,
          );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Verification link sent. Please check Inbox and Spam folders.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      final message = error is FirebaseAuthException
          ? FirebaseErrorMapper.mapAuthException(error)
          : 'Unable to resend verification email right now.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _checkVerificationAndContinue({
    bool showPendingSnackBar = true,
    bool forceBootstrapSignIn = false,
  }) async {
    if (_isCheckingVerification) return;
    setState(() => _isCheckingVerification = true);

    try {
      await _ensureSignedInForVerification(force: forceBootstrapSignIn);

      final repository = ref.read(authRepositoryProvider);
      final currentUserStatus = await repository
          .checkCurrentUserEmailVerifiedOrNull();
      final isVerified = currentUserStatus ?? false;

      if (!mounted) return;
      if (!isVerified) {
        setState(() {
          _verificationStatus =
              'Verification pending. Please check Inbox and Spam, then try again.';
        });
        if (showPendingSnackBar) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Verification pending. Please check Inbox and Spam, then try again.',
              ),
            ),
          );
        }
        return;
      }

      _verificationPollingTimer?.cancel();
      setState(() {
        _verificationStatus = 'Verification successful. Redirecting...';
      });

      await ref.read(pendingAuthCredentialsStorageProvider).clear();

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const SplashScreen()),
        (route) => false,
      );
    } catch (error) {
      if (!mounted) return;
      final message = error is FirebaseAuthException
          ? FirebaseErrorMapper.mapAuthException(error)
          : 'Verification is still pending. Please verify and try again.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) {
        setState(() => _isCheckingVerification = false);
      }
    }
  }

  void _openLogin() {
    Future<void>.microtask(() async {
      await ref.read(pendingAuthCredentialsStorageProvider).clear();
      await ref.read(authRepositoryProvider).signOut();
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => LoginScreen(initialEmail: widget.email),
        ),
        (route) => false,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(authControllerProvider).isLoading;
    final isBusy = isLoading || _isCheckingVerification;

    return Scaffold(
      appBar: AppBar(title: const Text('Verify your email')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              const Icon(Icons.mark_email_read_outlined, size: 72),
              const SizedBox(height: 16),
              Text(
                'Verify your email address to continue',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              Text(
                'A verification link was sent to ${widget.email}. Please check Inbox and Spam folders, then tap the button below to verify status.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 10),
              Text(
                _verificationStatus,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: isBusy
                    ? null
                    : () => _checkVerificationAndContinue(),
                icon: const Icon(Icons.verified_outlined),
                label: const Text('Check verification'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: isBusy ? null : _resendVerification,
                icon: const Icon(Icons.refresh),
                label: const Text('Resend verification link'),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: isBusy ? null : _openLogin,
                child: const Text('Back to Login'),
              ),
              if (isBusy)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Center(child: CircularProgressIndicator()),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
