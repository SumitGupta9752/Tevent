import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/utils/validators.dart';
import '../../../../shared/services/firebase_error_mapper.dart';
import '../../../../shared/widgets/auth_shell.dart';
import '../providers/auth_providers.dart';
import 'login_screen.dart';

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  static final Uri _gmailWebUri = Uri.parse('https://mail.google.com');
  XFile? _profilePhoto;
  bool _isPickingPhoto = false;

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signup() async {
    if (!_formKey.currentState!.validate()) return;

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    try {
      await ref
          .read(authControllerProvider.notifier)
          .signup(
            name: _nameController.text,
            mobile: _mobileController.text,
            email: email,
            password: password,
            profileImage: _profilePhoto,
          );

      if (!mounted) return;
      await _showRegistrationSnackBarThenOpenLogin(email);
    } catch (error) {
      if (!mounted) return;

      if (error is FirebaseAuthException &&
          error.code == 'email-verification-send-failed') {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<void>(
            builder: (_) => LoginScreen(initialEmail: email),
          ),
          (route) => false,
        );
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Account created, but verification email could not be sent right now. Please login and try again.',
            ),
          ),
        );
        return;
      }

      final message = error is FirebaseAuthException
          ? FirebaseErrorMapper.mapAuthException(error)
          : error.toString().replaceFirst('Exception: ', '').trim();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message.isEmpty ? 'Something went wrong.' : message),
        ),
      );
    }
  }

  Future<void> _openGmailInbox() async {
    var opened = false;
    try {
      opened = await launchUrl(_gmailWebUri, mode: LaunchMode.inAppBrowserView);
    } catch (_) {
      opened = false;
    }
    if (opened) return;

    try {
      opened = await launchUrl(
        _gmailWebUri,
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      opened = false;
    }
    if (!mounted || opened) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Unable to open Gmail right now.')),
    );
  }

  Future<void> _showRegistrationSnackBarThenOpenLogin(String email) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 6),
        content: const Text(
          'Registration link sent to your Gmail. Please verify your email.',
        ),
        action: SnackBarAction(
          label: 'OPEN GMAIL',
          onPressed: () {
            unawaited(_openGmailInbox());
          },
        ),
      ),
    );

    await Future<void>.delayed(const Duration(seconds: 6));
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => LoginScreen(initialEmail: email)),
      (route) => false,
    );
  }

  Future<void> _pickProfilePhoto() async {
    if (_isPickingPhoto) return;

    setState(() => _isPickingPhoto = true);
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1200,
      );

      if (!mounted) return;
      if (picked != null) {
        setState(() => _profilePhoto = picked);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to open gallery. Please try again.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isPickingPhoto = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(authControllerProvider).isLoading;
    final imageProvider = _profilePhoto == null
        ? null
        : FileImage(File(_profilePhoto!.path)) as ImageProvider<Object>;

    return AuthShell(
      title: 'Create your account',
      subtitle: 'One profile, all your event plans and requests in one place.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 38,
                    backgroundImage: imageProvider,
                    child: imageProvider == null
                        ? const Icon(Icons.person_outline, size: 34)
                        : null,
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: InkWell(
                      onTap: (isLoading || _isPickingPhoto)
                          ? null
                          : _pickProfilePhoto,
                      borderRadius: BorderRadius.circular(99),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          shape: BoxShape.circle,
                        ),
                        child: _isPickingPhoto
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.camera_alt_outlined,
                                size: 14,
                                color: Colors.white,
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                onPressed: (isLoading || _isPickingPhoto)
                    ? null
                    : _pickProfilePhoto,
                child: const Text('Add profile photo'),
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: context.l10n.t('auth.fullName'),
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: Validators.validateName,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _mobileController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: context.l10n.t('auth.mobileNumber'),
                prefixIcon: Icon(Icons.call_outlined),
              ),
              validator: Validators.validateMobile,
            ),
            const SizedBox(height: 12),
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
            const SizedBox(height: 20),
            FilledButton(
              onPressed: isLoading ? null : _signup,
              child: Text(context.l10n.t('auth.signup')),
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
