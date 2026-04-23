import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../shared/providers/app_update_provider.dart';
import '../../../../shared/screens/app_settings_screen.dart';
import '../../../notifications/presentation/widgets/notification_bell_button.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../requests/presentation/screens/incoming_requests_dashboard.dart';
import '../../../subscription/data/subscription_models.dart';
import '../../../subscription/presentation/providers/subscription_providers.dart';
import '../../../subscription/presentation/screens/subscription_overview_screen.dart';
import 'profile_screen.dart';
import 'vendor_onboarding_screen.dart';

class VendorDashboardScreen extends ConsumerStatefulWidget {
  const VendorDashboardScreen({super.key});

  @override
  ConsumerState<VendorDashboardScreen> createState() =>
      _VendorDashboardScreenState();
}

class _VendorDashboardScreenState extends ConsumerState<VendorDashboardScreen> {
  bool _limitDialogShown = false;
  DateTime? _lastBackPressedAt;
  int _selectedTabIndex = 0;
  bool _updateDialogShown = false;

  void _onBottomTabTapped(int index) {
    if (index == _selectedTabIndex) return;

    if (index == 3) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const ProfileScreen(forcedRole: 'vendor'),
        ),
      );
      return;
    }

    setState(() => _selectedTabIndex = index);
  }

  bool _shouldExitOnBack() {
    final now = DateTime.now();
    if (_lastBackPressedAt == null ||
        now.difference(_lastBackPressedAt!) > const Duration(seconds: 2)) {
      _lastBackPressedAt = now;
      return false;
    }
    return true;
  }

  Future<bool> _onWillPop() async {
    if (_shouldExitOnBack()) {
      return true;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(context.l10n.t('home.pressBackExit')),
          duration: Duration(seconds: 2),
        ),
      );
    return false;
  }

  Future<void> _openUpgradeFlow(String userId) async {
    await showSubscriptionUpgradePopup(
      context,
      role: SubscriptionRole.vendor,
      userId: userId,
      heading: 'Get more vendor leads',
      message:
          'Choose a plan below. We open secure checkout only after you tap Get Started.',
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<AppUpdateConfig>>(appUpdateConfigProvider, (_, next) {
      final config = next.valueOrNull;
      if (config == null || !mounted) return;

      if (!config.updateAvailable) {
        _updateDialogShown = false;
        return;
      }

      if (_updateDialogShown) return;
      _updateDialogShown = true;

      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await showAppUpdateDialog(context, config);
      });
    });

    final user = ref.watch(authStateProvider).valueOrNull;
    final subState = user == null
        ? const AsyncData<SubscriptionStatus?>(null)
      : ref.watch(vendorSubscriptionProvider(user.uid));

    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.l10n.t('dashboard.title')),
          actions: [
            IconButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ProfileScreen(forcedRole: 'vendor'),
                  ),
                );
              },
              icon: const Icon(Icons.person_outline),
              tooltip: context.l10n.t('home.profile'),
            ),
            IconButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const VendorOnboardingScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.edit_outlined),
              tooltip: context.l10n.t('profile.editProfile'),
            ),
            if (user != null)
              NotificationBellButton(
                userId: user.uid,
                allowedTypes: const <String>{'request_created'},
              ),
            IconButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AppSettingsScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.settings_outlined),
              tooltip: context.l10n.t('common.settings'),
            ),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: _DashboardHero(
                title: context.l10n.t('dashboard.vendorTitle'),
                subtitle: context.l10n.t('dashboard.vendorSubtitle'),
                icon: Icons.storefront,
              ),
            ),
            if (user != null)
              subState.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(16),
                  child: LinearProgressIndicator(),
                ),
                error: (_, _) => const SizedBox.shrink(),
                data: (sub) {
                  if (sub != null && !sub.needsRenewal) {
                    _limitDialogShown = false;
                  }

                  if (sub != null && sub.needsRenewal && !_limitDialogShown) {
                    _limitDialogShown = true;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!mounted) return;
                      _openUpgradeFlow(user.uid);
                    });
                  }

                  final total = (sub?.totalRequestsAllowed ?? 0) <= 0
                      ? 1
                      : sub!.totalRequestsAllowed;
                  final progress = ((sub?.requestsUsed ?? 0) / total).clamp(0.0, 1.0);

                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Theme.of(context)
                              .colorScheme
                              .outline
                              .withValues(alpha: 0.4),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.t(
                              'dashboard.requestsUsed',
                              params: {
                                'used': '${sub?.requestsUsed ?? 0}',
                                'total': '${sub?.totalRequestsAllowed ?? 0}',
                              },
                            ),
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Current plan: ${sub?.planName ?? 'No active plan'}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Leads remaining: ${sub?.leadsRemaining ?? 0}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(value: progress),
                          ),
                          if (sub == null || sub.needsRenewal) ...[
                            const SizedBox(height: 8),
                            Text(
                              sub == null
                                  ? 'No active subscription found. Buy from website.'
                                  : 'Subscription expired or leads finished. Renew from website.',
                            ),
                            const SizedBox(height: 8),
                            FilledButton.tonal(
                              onPressed: () => _openUpgradeFlow(user.uid),
                              child: const Text('Renew on Website'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            if (_selectedTabIndex == 2 && user != null)
              Expanded(
                child: SubscriptionOverviewScreen(
                  userId: user.uid,
                  role: SubscriptionRole.vendor,
                  embedInScroll: true,
                ),
              )
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  _selectedTabIndex == 1
                      ? context.l10n.t('dashboard.chats')
                      : context.l10n.t('dashboard.incomingRequests'),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              Expanded(
                child: IncomingRequestsDashboard(
                  vendorDisplayName: context.l10n.t('dashboard.vendorTitle'),
                ),
              ),
            ],
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedTabIndex,
          onDestinationSelected: _onBottomTabTapped,
          destinations: [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: context.l10n.t('dashboard.title'),
            ),
            NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline),
              selectedIcon: Icon(Icons.chat_bubble),
              label: context.l10n.t('dashboard.chats'),
            ),
            NavigationDestination(
              icon: Icon(Icons.workspace_premium_outlined),
              selectedIcon: Icon(Icons.workspace_premium),
              label: 'Subscription',
            ),
            NavigationDestination(
              icon: Icon(Icons.account_circle_outlined),
              selectedIcon: Icon(Icons.account_circle),
              label: context.l10n.t('home.profile'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardHero extends StatelessWidget {
  const _DashboardHero({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [colorScheme.primary, colorScheme.secondary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: colorScheme.primary.withValues(alpha: 0.18),
            blurRadius: 20,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: Colors.white),
          ),
        ],
      ),
    );
  }
}
