import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/localization/app_locale_provider.dart';
import '../../core/localization/app_localizations.dart';
import '../../features/auth/presentation/providers/auth_providers.dart';
import '../../features/splash/presentation/screens/splash_screen.dart';

Future<void> showAppSettingsSheet(BuildContext context, WidgetRef ref) async {
  final locale = ref.read(appLocaleProvider);
  final languageCode = locale.languageCode;
  final partnerUri = Uri.parse('https://tevent-app.vercel.app/#auth');

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                sheetContext.l10n.t('common.settings'),
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Text(
                sheetContext.l10n.t('common.language'),
                style: Theme.of(sheetContext).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: <ButtonSegment<String>>[
                  ButtonSegment<String>(
                    value: 'en',
                    label: Text(sheetContext.l10n.t('common.english')),
                  ),
                  ButtonSegment<String>(
                    value: 'hi',
                    label: Text(sheetContext.l10n.t('common.hindi')),
                  ),
                ],
                selected: <String>{languageCode == 'hi' ? 'hi' : 'en'},
                onSelectionChanged: (selection) {
                  final selected = selection.first;
                  if (selected == 'hi') {
                    ref.read(appLocaleProvider.notifier).setHindi();
                  } else {
                    ref.read(appLocaleProvider.notifier).setEnglish();
                  }
                  Navigator.of(sheetContext).pop();
                },
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () async {
                  Navigator.of(sheetContext).pop();
                  final opened = await launchUrl(
                    partnerUri,
                    mode: LaunchMode.externalApplication,
                  );
                  if (!context.mounted || opened) return;

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(context.l10n.t('auth.partnerOpenFailed')),
                    ),
                  );
                },
                icon: const Icon(Icons.handshake_outlined),
                label: Text(sheetContext.l10n.t('auth.becomePartner')),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () async {
                  Navigator.of(sheetContext).pop();
                  await ref.read(authControllerProvider.notifier).signOut();
                  if (!context.mounted) return;
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute<void>(builder: (_) => const SplashScreen()),
                    (route) => false,
                  );
                },
                icon: const Icon(Icons.logout),
                label: Text(sheetContext.l10n.t('common.logout')),
              ),
            ],
          ),
        ),
      );
    },
  );
}
