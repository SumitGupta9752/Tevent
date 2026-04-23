import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../providers/onboarding_form_provider.dart';
import 'planner_dashboard_screen.dart';

class PlannerOnboardingScreen extends ConsumerStatefulWidget {
  const PlannerOnboardingScreen({super.key});

  @override
  ConsumerState<PlannerOnboardingScreen> createState() =>
      _PlannerOnboardingScreenState();
}

class _PlannerOnboardingScreenState
    extends ConsumerState<PlannerOnboardingScreen> {
  static const _minImages = 0;
  bool _profileLoaded = false;

  @override
  Widget build(BuildContext context) {
    final form = ref.watch(plannerOnboardingFormProvider);
    final notifier = ref.read(plannerOnboardingFormProvider.notifier);
    final user = ref.watch(authStateProvider).valueOrNull;

    if (user != null && !_profileLoaded) {
      _profileLoaded = true;
      Future<void>.microtask(() {
        notifier.loadExistingProfile(userId: user.uid, role: 'planner');
      });
    }

    Future<void> submit() async {
      if (user == null) return;

      try {
        await notifier.submit(
          userId: user.uid,
          role: 'planner',
          minImages: _minImages,
          pricingRequired: false,
        );

        if (!context.mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<void>(
            builder: (_) => const PlannerDashboardScreen(),
          ),
          (route) => false,
        );
      } catch (_) {
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(form.errorMessage ?? 'Submission failed. Try again.'),
          ),
        );
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.t('onboarding.plannerTitle')),
        centerTitle: true,
      ),
      body: user == null
          ? Center(child: Text(context.l10n.t('auth.userNotFound')))
          : SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      initialValue: form.businessName,
                      onChanged: notifier.setBusinessName,
                      decoration: InputDecoration(
                        labelText: context.l10n.t(
                          'onboarding.plannerBusinessName',
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      initialValue: form.location,
                      onChanged: notifier.setLocation,
                      decoration: InputDecoration(
                        labelText: context.l10n.t('requests.location'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      initialValue: form.description,
                      onChanged: notifier.setDescription,
                      minLines: 2,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: context.l10n.t(
                          'onboarding.shortDescription',
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      initialValue: form.category ?? 'Event Planner',
                      onChanged: notifier.setCategory,
                      decoration: const InputDecoration(
                        labelText: 'Specialization',
                      ),
                    ),
                    if (form.errorMessage != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        form.errorMessage!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: form.isSubmitting ? null : submit,
                      child: Text(context.l10n.t('onboarding.submit')),
                    ),
                    if (form.isSubmitting)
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
