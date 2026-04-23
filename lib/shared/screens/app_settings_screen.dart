import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/localization/app_locale_provider.dart';
import '../../core/localization/app_localizations.dart';
import '../../features/auth/presentation/providers/auth_providers.dart';
import '../../features/splash/presentation/screens/splash_screen.dart';

class AppSettingsScreen extends ConsumerWidget {
  const AppSettingsScreen({super.key});

  static final Uri _partnerUri = Uri.parse('https://tevent-app.vercel.app/#auth');
  static final Uri _supportEmailUri = Uri(
    scheme: 'mailto',
    path: 'taanktrust@gmail.com',
  );
  static final Uri _supportCallUri = Uri(
    scheme: 'tel',
    path: '+916263655864',
  );
  static final Uri _supportWhatsAppUri = Uri.parse('https://wa.me/916263655864');
  static final Uri _websiteUri = Uri.parse('https://tevent-app.vercel.app');
  static final Uri _privacyPolicyUri = Uri.parse(
    'https://tevent-app.vercel.app/privacy-policy',
  );

  Future<void> _openExternal(
    BuildContext context,
    Uri uri, {
    String? failureMessage,
  }) async {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!context.mounted || opened) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(failureMessage ?? 'Unable to open link right now.')),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(appLocaleProvider);
    final languageCode = locale.languageCode == 'hi' ? 'hi' : 'en';

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.t('common.settings')),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.t('common.language'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<String>(
                    segments: <ButtonSegment<String>>[
                      ButtonSegment<String>(
                        value: 'en',
                        label: Text(context.l10n.t('common.english')),
                      ),
                      ButtonSegment<String>(
                        value: 'hi',
                        label: Text(context.l10n.t('common.hindi')),
                      ),
                    ],
                    selected: <String>{languageCode},
                    onSelectionChanged: (selection) {
                      final selected = selection.first;
                      if (selected == 'hi') {
                        ref.read(appLocaleProvider.notifier).setHindi();
                      } else {
                        ref.read(appLocaleProvider.notifier).setEnglish();
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Customer Service',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.email_outlined),
                    title: const Text('Email'),
                    subtitle: const Text('taanktrust@gmail.com'),
                    onTap: () => _openExternal(
                      context,
                      _supportEmailUri,
                      failureMessage: 'Unable to open email app right now.',
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.call_outlined),
                    title: const Text('Call'),
                    subtitle: const Text('+91 62636 55864'),
                    onTap: () => _openExternal(
                      context,
                      _supportCallUri,
                      failureMessage: 'Unable to open calling app right now.',
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.chat_outlined),
                    title: const Text('WhatsApp'),
                    subtitle: const Text('+91 62636 55864'),
                    onTap: () => _openExternal(
                      context,
                      _supportWhatsAppUri,
                      failureMessage: 'Unable to open WhatsApp right now.',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _openExternal(
                          context,
                          _websiteUri,
                          failureMessage: 'Unable to open website right now.',
                        ),
                        icon: const Icon(Icons.public),
                        label: const Text('Website'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _openExternal(
                          context,
                          _privacyPolicyUri,
                          failureMessage:
                              'Unable to open privacy policy right now.',
                        ),
                        icon: const Icon(Icons.privacy_tip_outlined),
                        label: const Text('Privacy Policy'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () async {
              await _openExternal(
                context,
                _partnerUri,
                failureMessage: context.l10n.t('auth.partnerOpenFailed'),
              );
            },
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            icon: const Icon(Icons.handshake_outlined),
            label: Text(context.l10n.t('auth.becomePartner')),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () async {
              await ref.read(authControllerProvider.notifier).signOut();
              if (!context.mounted) return;
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute<void>(builder: (_) => const SplashScreen()),
                (route) => false,
              );
            },
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            icon: const Icon(Icons.logout),
            label: Text(context.l10n.t('common.logout')),
          ),
        ],
      ),
    );
  }
}
