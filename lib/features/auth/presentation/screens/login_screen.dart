import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/services/firebase_error_mapper.dart';
import '../../../../shared/widgets/auth_shell.dart';
import '../../../splash/presentation/screens/splash_screen.dart';
import '../providers/auth_providers.dart';
import 'email_verification_pending_screen.dart';
import 'forgot_password_screen.dart';
import 'signup_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.initialEmail});

  final String? initialEmail;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  static final Uri _partnerUri = Uri.parse('https://tevent-app.vercel.app/#auth');

  @override
  void initState() {
    super.initState();
    final initialEmail = widget.initialEmail?.trim() ?? '';
    if (initialEmail.isNotEmpty) {
      _emailController.text = initialEmail;
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    try {
      final email = _emailController.text.trim();
      final password = _passwordController.text;

      await ref.read(authControllerProvider.notifier).login(
            email: email,
            password: password,
          );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Login successful.')),
      );
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const SplashScreen()),
        (route) => false,
      );
    } catch (error) {
      if (!mounted) return;

      if (error is FirebaseAuthException && error.code == 'email-not-verified') {
        final email = _emailController.text.trim();
        final password = _passwordController.text;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<void>(
            builder: (_) => EmailVerificationPendingScreen(
              email: email,
              password: password,
            ),
          ),
          (route) => false,
        );
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(FirebaseErrorMapper.mapAuthException(error))),
      );
    }
  }

  Future<void> _openPartnerPage() async {
    final opened = await launchUrl(
      _partnerUri,
      mode: LaunchMode.externalApplication,
    );
    if (!mounted || opened) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.t('auth.partnerOpenFailed'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(authControllerProvider).isLoading;

    return AuthShell(
      title: 'Welcome back',
      subtitle: 'Sign in to plan, track, and manage your events in one place.',
      footer: Center(
        child: TextButton(
          onPressed: isLoading
              ? null
              : () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SignupScreen(),
                    ),
                  );
                },
          child: const Text("Don't have an account? Sign Up"),
        ),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: context.l10n.t('auth.email'),
                prefixIcon: Icon(Icons.mail_outline),
              ),
              validator: Validators.validateEmail,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _passwordController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: context.l10n.t('auth.password'),
                prefixIcon: Icon(Icons.lock_outline),
              ),
              validator: Validators.validatePassword,
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: isLoading
                    ? null
                    : () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const ForgotPasswordScreen(),
                          ),
                        );
                      },
                child: Text(context.l10n.t('auth.forgotPassword')),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: isLoading ? null : _login,
              child: Text(context.l10n.t('auth.login')),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: isLoading ? null : _openPartnerPage,
              icon: const Icon(Icons.open_in_new),
              label: Text(context.l10n.t('auth.becomePartner')),
            ),
            if (isLoading)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }
}
