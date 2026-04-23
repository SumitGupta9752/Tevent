import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../providers/onboarding_form_provider.dart';
import 'vendor_dashboard_screen.dart';

class VendorOnboardingScreen extends ConsumerStatefulWidget {
  const VendorOnboardingScreen({super.key});

  @override
  ConsumerState<VendorOnboardingScreen> createState() =>
      _VendorOnboardingScreenState();
}

class _VendorOnboardingScreenState
    extends ConsumerState<VendorOnboardingScreen> {
  static const _minImages = 1;
  static const _maxImages = 5;
  bool _profileLoaded = false;

  @override
  Widget build(BuildContext context) {
    final form = ref.watch(vendorOnboardingFormProvider);
    final notifier = ref.read(vendorOnboardingFormProvider.notifier);
    final user = ref.watch(authStateProvider).valueOrNull;

    if (user != null && !_profileLoaded) {
      _profileLoaded = true;
      Future<void>.microtask(() {
        notifier.loadExistingProfile(userId: user.uid, role: 'vendor');
      });
    }

    Future<void> submit() async {
      if (user == null) return;

      try {
        await notifier.submit(
          userId: user.uid,
          role: 'vendor',
          minImages: _minImages,
          pricingRequired: false,
        );

        if (!context.mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute<void>(
            builder: (_) => const VendorDashboardScreen(),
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
        title: Text(context.l10n.t('onboarding.vendorTitle')),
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
                        labelText: context.l10n.t('onboarding.businessName'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: form.category,
                      onChanged: form.isSubmitting
                          ? null
                          : notifier.setCategory,
                      items: onboardingCategories
                          .map(
                            (item) => DropdownMenuItem<String>(
                              value: item,
                              child: Text(item),
                            ),
                          )
                          .toList(),
                      decoration: InputDecoration(
                        labelText: context.l10n.t('vendor.category'),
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
                      minLines: 3,
                      maxLines: 5,
                      decoration: InputDecoration(
                        labelText: context.l10n.t('onboarding.description'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      initialValue: form.pricing,
                      onChanged: notifier.setPricing,
                      decoration: InputDecoration(
                        labelText: context.l10n.t('onboarding.pricingOptional'),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(context.l10n.t('onboarding.images')),
                        Text(
                          '${form.images.length + form.existingImageUrls.length}/$_maxImages images',
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: form.isSubmitting
                          ? null
                          : () => notifier.pickImages(maxImages: _maxImages),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(context.l10n.t('onboarding.uploadGallery')),
                    ),
                    if (form.images.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: form.images.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                            ),
                        itemBuilder: (context, index) {
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.file(
                                  File(form.images[index].path),
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                top: 2,
                                right: 2,
                                child: InkWell(
                                  onTap: form.isSubmitting
                                      ? null
                                      : () => notifier.removeImageAt(index),
                                  child: const CircleAvatar(
                                    radius: 12,
                                    child: Icon(Icons.close, size: 14),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                    if (form.existingImageUrls.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(context.l10n.t('onboarding.existingImages')),
                      const SizedBox(height: 8),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: form.existingImageUrls.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              mainAxisSpacing: 8,
                              crossAxisSpacing: 8,
                            ),
                        itemBuilder: (context, index) {
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(
                                  form.existingImageUrls[index],
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                top: 2,
                                right: 2,
                                child: InkWell(
                                  onTap: form.isSubmitting
                                      ? null
                                      : () => notifier.removeExistingImageAt(
                                          index,
                                        ),
                                  child: const CircleAvatar(
                                    radius: 12,
                                    child: Icon(Icons.close, size: 14),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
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
