import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/subscription_models.dart';
import '../providers/subscription_providers.dart';

class _PlanOption {
  const _PlanOption({
    required this.code,
    required this.planLabel,
    required this.name,
    required this.subtitle,
    required this.price,
    required this.includedCount,
    required this.includedLabel,
    required this.features,
    this.badge,
    this.isHighlighted = false,
    this.isFree = false,
  });

  final String code;
  final String planLabel;
  final String name;
  final String subtitle;
  final int price;
  final int includedCount;
  final String includedLabel;
  final List<String> features;
  final String? badge;
  final bool isHighlighted;
  final bool isFree;
}

class SubscriptionOverviewScreen extends ConsumerWidget {
  const SubscriptionOverviewScreen({
    super.key,
    required this.userId,
    required this.role,
    this.embedInScroll = false,
  });

  final String userId;
  final SubscriptionRole role;
  final bool embedInScroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = role == SubscriptionRole.vendor
        ? ref.watch(vendorSubscriptionProvider(userId))
        : ref.watch(plannerSubscriptionProvider(userId));

    final content = state.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text('Failed to load subscription: $error'),
        ),
      ),
      data: (subscription) => _SubscriptionContent(
        role: role,
        userId: userId,
        subscription: subscription,
      ),
    );

    if (embedInScroll) return content;

    return Scaffold(
      appBar: AppBar(title: const Text('Subscription')),
      body: SafeArea(child: content),
    );
  }
}

class _SubscriptionContent extends StatelessWidget {
  const _SubscriptionContent({
    required this.role,
    required this.userId,
    required this.subscription,
  });

  final SubscriptionRole role;
  final String userId;
  final SubscriptionStatus? subscription;

  @override
  Widget build(BuildContext context) {
    final sub = subscription;
    final planList = _planOptionsForRole(role);
    final isRenewalRequired = sub == null || sub.needsRenewal;
    final statusColor = isRenewalRequired
        ? Theme.of(context).colorScheme.errorContainer
        : Theme.of(context).colorScheme.primaryContainer;
    final statusInk = isRenewalRequired
        ? Theme.of(context).colorScheme.onErrorContainer
        : Theme.of(context).colorScheme.onPrimaryContainer;
    final roleLabel = role == SubscriptionRole.vendor ? 'Vendor' : 'Planner';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: statusColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: statusInk.withValues(alpha: 0.25),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$roleLabel Membership',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: statusInk,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                isRenewalRequired
                    ? 'Renew now to continue receiving leads without interruption.'
                    : 'Subscription active and synced with website payments.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: statusInk.withValues(alpha: 0.86),
                    ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _MetricChip(
                    label: 'Plan',
                    value: sub?.planName ?? 'FREE',
                    color: statusInk,
                  ),
                  _MetricChip(
                    label: 'Purchased',
                    value: '${sub?.totalRequestsAllowed ?? 0}',
                    color: statusInk,
                  ),
                  _MetricChip(
                    label: 'Used',
                    value: '${sub?.requestsUsed ?? 0}',
                    color: statusInk,
                  ),
                  _MetricChip(
                    label: 'Remaining',
                    value: '${sub?.leadsRemaining ?? 0}',
                    color: statusInk,
                  ),
                ],
              ),
              if (sub?.endDate != null) ...[
                const SizedBox(height: 10),
                Text(
                  'Valid till: ${_formatDate(sub!.endDate!)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: statusInk.withValues(alpha: 0.8),
                      ),
                ),
              ],
              const SizedBox(height: 14),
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
                  onPressed: () => showSubscriptionUpgradePopup(
                    context,
                    role: role,
                    userId: userId,
                    heading: isRenewalRequired
                        ? 'Choose a plan to continue'
                        : 'Upgrade or manage your subscription',
                    message: isRenewalRequired
                        ? 'Select a plan and then continue to secure checkout on website.'
                        : 'Pick any plan to upgrade. Checkout will open on website.',
                  ),
                  icon: const Icon(Icons.open_in_new),
                  label: Text(isRenewalRequired
                      ? 'Buy / Renew on Website'
                      : 'Manage on Website'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Available Plans',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 10),
        ...planList.map(
          (plan) => Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _SubscriptionPlanCard(
              plan: plan,
              onPressed: () => openSubscriptionWebsite(
                context,
                role: role,
                userId: userId,
                selectedPlan: plan.code,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color.withValues(alpha: 0.7),
                ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}

class _SubscriptionPlanCard extends StatelessWidget {
  const _SubscriptionPlanCard({
    required this.plan,
    required this.onPressed,
    this.compact = false,
  });

  final _PlanOption plan;
  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final borderColor = plan.isHighlighted
        ? const Color(0xFFE9B949)
        : plan.isFree
            ? const Color(0xFF7DDDB4)
            : Theme.of(context).colorScheme.outline.withValues(alpha: 0.35);
    final buttonColor = plan.isHighlighted
        ? const Color(0xFF1E4E86)
        : plan.isFree
            ? const Color(0xFF0A9D6D)
            : Theme.of(context).colorScheme.primary;

    return Container(
      padding: EdgeInsets.all(compact ? 14 : 16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: borderColor, width: 1.1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if ((plan.badge ?? '').isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: plan.isHighlighted
                    ? const Color(0xFF1F2B3C)
                    : const Color(0xFF0A9D6D),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                plan.badge!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          if ((plan.badge ?? '').isNotEmpty) const SizedBox(height: 10),
          Text(
            plan.planLabel,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  letterSpacing: 2,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant
                      .withValues(alpha: 0.8),
                ),
          ),
          const SizedBox(height: 6),
          Text(
            plan.name,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            plan.subtitle,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant
                      .withValues(alpha: 0.9),
                ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: Theme.of(context)
                    .colorScheme
                    .outline
                    .withValues(alpha: 0.2),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  plan.price <= 0 ? 'Free' : 'Rs${plan.price} /time',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${plan.includedCount} ${plan.includedLabel.toUpperCase()} INCLUDED',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        letterSpacing: 1.8,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF9A6526),
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: buttonColor,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(46),
              ),
              child: Text(plan.isFree ? 'Start Free' : 'Get Started'),
            ),
          ),
          const SizedBox(height: 12),
          Divider(color: Theme.of(context).colorScheme.outlineVariant),
          const SizedBox(height: 8),
          ...plan.features
              .take(compact ? 4 : plan.features.length)
              .map(
                (feature) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const CircleAvatar(
                        radius: 10,
                        backgroundColor: Color(0xFFE4EFFA),
                        child: Icon(
                          Icons.add,
                          size: 12,
                          color: Color(0xFF285687),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          feature,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

Future<void> showSubscriptionUpgradePopup(
  BuildContext context, {
  required SubscriptionRole role,
  required String userId,
  String? heading,
  String? message,
}) async {
  final plans = _planOptionsForRole(role);
  final selectedPlan = await showModalBottomSheet<_PlanOption>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) {
      final maxHeight = MediaQuery.sizeOf(sheetContext).height * 0.88;

      return SizedBox(
        height: maxHeight,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                heading ?? 'Select a subscription plan',
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                message ??
                    'Choose a plan. We will open secure checkout on website after your selection.',
                style: Theme.of(sheetContext).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.separated(
                  itemCount: plans.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final plan = plans[index];
                    return _SubscriptionPlanCard(
                      plan: plan,
                      compact: true,
                      onPressed: () => Navigator.of(sheetContext).pop(plan),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const Text('Cancel'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  if (selectedPlan == null || !context.mounted) return;

  await openSubscriptionWebsite(
    context,
    role: role,
    userId: userId,
    selectedPlan: selectedPlan.code,
  );
}

Future<void> openSubscriptionWebsite(
  BuildContext context, {
  required SubscriptionRole role,
  required String userId,
  String? selectedPlan,
}) async {
  final selected = selectedPlan?.trim() ?? '';
  final uri = Uri(
    scheme: 'https',
    host: 'tevent-app.vercel.app',
    path: '/',
    queryParameters: <String, String>{
      'source': 'mobile_app',
      'role': role.name,
      'uid': userId,
      'intent': 'subscription',
      if (selected.isNotEmpty) 'plan': selected,
    },
    fragment: 'auth',
  );

  final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!context.mounted || opened) return;

  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('Unable to open subscription website right now.')),
  );
}

String _formatDate(DateTime value) {
  final mm = value.month.toString().padLeft(2, '0');
  final dd = value.day.toString().padLeft(2, '0');
  return '${value.year}-$mm-$dd';
}

List<_PlanOption> _planOptionsForRole(SubscriptionRole role) {
  if (role == SubscriptionRole.vendor) {
    return const <_PlanOption>[
      _PlanOption(
        code: 'vendor_free',
        planLabel: 'VENDOR PLAN',
        name: 'Free',
        subtitle: 'Get listed and start with a lightweight free profile.',
        price: 0,
        includedCount: 3,
        includedLabel: 'leads',
        features: <String>[
          'Basic public listing',
          '3 starter leads',
          'Profile setup included',
          'No payment required',
        ],
        badge: 'FRONTEND FREE',
        isFree: true,
      ),
      _PlanOption(
        code: 'vendor_starter',
        planLabel: 'VENDOR PLAN',
        name: 'Starter',
        subtitle: 'Perfect for getting started',
        price: 49,
        includedCount: 5,
        includedLabel: 'leads',
        features: <String>[
          '5 High-quality leads',
          'Direct chat with customers',
          '7-day lead validity',
          'Basic analytics',
          'Email support',
        ],
      ),
      _PlanOption(
        code: 'vendor_professional',
        planLabel: 'VENDOR PLAN',
        name: 'Professional',
        subtitle: 'Most popular choice',
        price: 99,
        includedCount: 12,
        includedLabel: 'leads',
        features: <String>[
          '12 High-quality leads',
          'Direct chat with customers',
          '14-day lead validity',
          'Advanced analytics',
          'Priority chat support',
          'Lead insights',
        ],
        badge: 'MOST POPULAR',
        isHighlighted: true,
      ),
      _PlanOption(
        code: 'vendor_enterprise',
        planLabel: 'VENDOR PLAN',
        name: 'Enterprise',
        subtitle: 'For serious vendors',
        price: 149,
        includedCount: 20,
        includedLabel: 'leads',
        features: <String>[
          '20 High-quality leads',
          'Direct chat with customers',
          '30-day lead validity',
          'Advanced analytics',
          'Dedicated account manager',
          'Lead insights',
          'Custom filters',
        ],
      ),
    ];
  }

  return const <_PlanOption>[
    _PlanOption(
      code: 'planner_free',
      planLabel: 'PLANNER PLAN',
      name: 'Free',
      subtitle: 'Launch a planner profile and try the workflow for free.',
      price: 0,
      includedCount: 3,
      includedLabel: 'leads',
      features: <String>[
        'Basic planner listing',
        '3 starter responses',
        'Package profile setup included',
        'No payment required',
      ],
      badge: 'FRONTEND FREE',
      isFree: true,
    ),
    _PlanOption(
      code: 'planner_starter',
      planLabel: 'PLANNER PLAN',
      name: 'Starter',
      subtitle: 'For small events',
      price: 99,
      includedCount: 5,
      includedLabel: 'leads',
      features: <String>[
        '5 Vendor responses',
        'Compare vendors',
        '7-day response window',
        'Basic support',
        'Event timeline template',
      ],
    ),
    _PlanOption(
      code: 'planner_professional',
      planLabel: 'PLANNER PLAN',
      name: 'Professional',
      subtitle: 'Popular for weddings',
      price: 199,
      includedCount: 12,
      includedLabel: 'leads',
      features: <String>[
        '12 Vendor responses',
        'Compare vendors',
        '14-day response window',
        'Priority support',
        'Event timeline template',
        'Guest list management',
      ],
      badge: 'MOST POPULAR',
      isHighlighted: true,
    ),
    _PlanOption(
      code: 'planner_premium',
      planLabel: 'PLANNER PLAN',
      name: 'Premium',
      subtitle: 'For grand events',
      price: 299,
      includedCount: 25,
      includedLabel: 'leads',
      features: <String>[
        '25 Vendor responses',
        'Compare vendors',
        '30-day response window',
        'Dedicated support',
        'Full event management tools',
        'Guest list management',
        'Budget tracking',
      ],
    ),
  ];
}
