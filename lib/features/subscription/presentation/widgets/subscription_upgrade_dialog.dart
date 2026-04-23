import 'package:flutter/material.dart';

import '../../data/subscription_models.dart';

Future<SubscriptionPlan?> showSubscriptionUpgradeDialog(
  BuildContext context, {
  required SubscriptionRole role,
}) {
  final plans = role == SubscriptionRole.vendor ? vendorPlans : plannerPlans;

  return showDialog<SubscriptionPlan>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: const Text('Upgrade to receive more leads'),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: plans
                .map(
                  (plan) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('₹${plan.price}'),
                    subtitle: Text('${plan.requestCount} requests'),
                    trailing: FilledButton.tonal(
                      onPressed: () => Navigator.of(context).pop(plan),
                      child: const Text('Buy Now'),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      );
    },
  );
}
