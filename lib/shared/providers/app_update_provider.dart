import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/app_update_service.dart';

class AppUpdateConfig {
  const AppUpdateConfig({
    required this.updateAvailable,
    required this.updateUrl,
    required this.title,
    required this.message,
    required this.forceUpdate,
  });

  final bool updateAvailable;
  final String updateUrl;
  final String title;
  final String message;
  final bool forceUpdate;

  static const AppUpdateConfig disabled = AppUpdateConfig(
    updateAvailable: false,
    updateUrl: 'https://play.google.com/store/apps/details?id=com.Tevent.app',
    title: 'Update available',
    message:
        'A new version of Tevent is available. Please update the app to continue.',
    forceUpdate: false,
  );

  factory AppUpdateConfig.fromMap(Map<String, dynamic>? data) {
    if (data == null || data.isEmpty) return AppUpdateConfig.disabled;

    final rawUrl = (data['update_url'] as String?)?.trim() ?? '';

    return AppUpdateConfig(
      updateAvailable: _toBool(data['update_available_btn']),
      updateUrl: rawUrl.isEmpty ? AppUpdateConfig.disabled.updateUrl : rawUrl,
      title: (data['update_title'] as String?)?.trim().isNotEmpty == true
          ? (data['update_title'] as String).trim()
          : AppUpdateConfig.disabled.title,
      message: (data['update_message'] as String?)?.trim().isNotEmpty == true
          ? (data['update_message'] as String).trim()
          : AppUpdateConfig.disabled.message,
      forceUpdate: _toBool(data['force_update']),
    );
  }

  static bool _toBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final text = value.trim().toLowerCase();
      return text == 'true' || text == '1' || text == 'yes';
    }
    return false;
  }
}

final appUpdateConfigProvider = StreamProvider<AppUpdateConfig>((ref) {
  return FirebaseFirestore.instance
      .collection('app_level_config')
      .doc('global')
      .snapshots()
      .map((doc) => AppUpdateConfig.fromMap(doc.data()));
});

Future<void> showAppUpdateDialog(
  BuildContext context,
  AppUpdateConfig config,
) async {
  if (!config.updateAvailable) return;

  await showDialog<void>(
    context: context,
    barrierDismissible: !config.forceUpdate,
    builder: (dialogContext) {
      return PopScope(
        canPop: !config.forceUpdate,
        child: AlertDialog(
          title: Text(config.title),
          content: Text(config.message),
          actions: [
            if (!config.forceUpdate)
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Later'),
              ),
            FilledButton(
              onPressed: () async {
                Navigator.of(dialogContext).pop();
                final opened = await AppUpdateService.startUpdateFlow(
                  config.updateUrl,
                );
                if (!context.mounted || opened) return;

                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Unable to open update link.'),
                  ),
                );
              },
              child: const Text('Update now'),
            ),
          ],
        ),
      );
    },
  );
}
