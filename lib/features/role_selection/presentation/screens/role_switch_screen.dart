import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../splash/presentation/screens/splash_screen.dart';
import '../providers/role_switch_providers.dart';
import 'role_destination.dart';

class RoleSwitchScreen extends ConsumerWidget {
  const RoleSwitchScreen({
    super.key,
    required this.userId,
    this.forceChoose = false,
  });

  final String userId;
  final bool forceChoose;
  static final Uri _partnerUri = Uri.parse('https://tevent-app.vercel.app/#auth');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final optionsState = ref.watch(roleOptionsProvider(userId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Switch Role'),
        automaticallyImplyLeading: !forceChoose,
      ),
      body: optionsState.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text('Failed to load roles: $error'),
          ),
        ),
        data: (options) {
          final isHostOnly =
              options.length == 1 && options.first.role == eventHosterRole;

          if (isHostOnly) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Become a Partner',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'You currently have only Event Hoster access. Continue to partner onboarding to become Vendor or Event Planner.',
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(54),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                      ),
                      onPressed: () => _showBecomePartnerDialog(context, ref),
                      icon: const Icon(Icons.handshake_outlined),
                      label: const Text('Become a Partner'),
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Choose how you want to continue',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                'You have multiple profiles',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              for (final option in options) ...[
                _RoleCard(
                  option: option,
                  onTap: option.isEnabled
                      ? () => _selectRole(context, ref, option.role)
                      : null,
                ),
                const SizedBox(height: 10),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _showBecomePartnerDialog(BuildContext context, WidgetRef ref) async {
    final shouldContinue = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Become a Partner'),
          content: const Text(
            'You will be logged out and redirected to partner signup page. Do you want to continue?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Continue'),
            ),
          ],
        );
      },
    );

    if (shouldContinue != true) return;

    await ref.read(authControllerProvider.notifier).signOut();
    if (!context.mounted) return;

    final opened = await launchUrl(_partnerUri, mode: LaunchMode.externalApplication);
    if (!context.mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const SplashScreen()),
      (route) => false,
    );

    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open partner page.')),
      );
    }
  }

  Future<void> _selectRole(
    BuildContext context,
    WidgetRef ref,
    String role,
  ) async {
    await ref.read(roleSelectionStorageProvider).writeRole(userId, role);
    await ref.read(roleSelectionStorageProvider).setRolePickRequired(userId, false);
    ref.invalidate(selectedRoleProvider(userId));
    ref.invalidate(rolePickRequiredProvider(userId));

    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => roleDestination(role, userId: userId),
      ),
      (route) => false,
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({required this.option, required this.onTap});

  final RoleOption option;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: colorScheme.primary.withValues(alpha: 0.12),
                child: Icon(option.icon, color: colorScheme.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      option.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(option.description),
                    if (!option.isEnabled && option.disabledReason != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        option.disabledReason!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colorScheme.error,
                            ),
                      ),
                    ],
                    if (option.needsOnboarding && option.isEnabled) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Profile incomplete. You can complete onboarding after selection.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              Icon(
                option.isEnabled ? Icons.chevron_right : Icons.lock_outline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}