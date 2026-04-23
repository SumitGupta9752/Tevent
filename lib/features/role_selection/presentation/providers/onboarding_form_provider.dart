import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../subscription/data/subscription_models.dart';
import '../../../subscription/presentation/providers/subscription_providers.dart';
import '../../data/service_onboarding_repository.dart';

const onboardingCategories = <String>[
  'Photographer',
  'DJ',
  'Pandit',
  'Band',
  'Venue',
  'Decor',
  'Catering',
  'Cars',
  'More',
];

const plannerServiceOptions = <String>[
  'Photography',
  'Videography',
  'Decor',
  'Catering',
  'Venue Management',
  'Artist Management',
  'Logistics',
  'Sound & Lights',
  'Invitation & Branding',
  'Guest Management',
];

class OnboardingFormState {
  const OnboardingFormState({
    this.businessName = '',
    this.packageName = '',
    this.category,
    this.selectedServices = const [],
    this.location = '',
    this.description = '',
    this.serviceDetails = '',
    this.pricing = '',
    this.images = const [],
    this.existingImageUrls = const [],
    this.isSubmitting = false,
    this.errorMessage,
  });

  final String businessName;
  final String packageName;
  final String? category;
  final List<String> selectedServices;
  final String location;
  final String description;
  final String serviceDetails;
  final String pricing;
  final List<XFile> images;
  final List<String> existingImageUrls;
  final bool isSubmitting;
  final String? errorMessage;

  OnboardingFormState copyWith({
    String? businessName,
    String? packageName,
    String? category,
    bool clearCategory = false,
    List<String>? selectedServices,
    String? location,
    String? description,
    String? serviceDetails,
    String? pricing,
    List<XFile>? images,
    List<String>? existingImageUrls,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return OnboardingFormState(
      businessName: businessName ?? this.businessName,
      packageName: packageName ?? this.packageName,
      category: clearCategory ? null : (category ?? this.category),
      selectedServices: selectedServices ?? this.selectedServices,
      location: location ?? this.location,
      description: description ?? this.description,
      serviceDetails: serviceDetails ?? this.serviceDetails,
      pricing: pricing ?? this.pricing,
      images: images ?? this.images,
      existingImageUrls: existingImageUrls ?? this.existingImageUrls,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final imagePickerProvider = Provider<ImagePicker>((ref) => ImagePicker());

final serviceOnboardingRepositoryProvider =
    Provider<ServiceOnboardingRepository>((ref) {
      const cloudinaryCloudName = String.fromEnvironment(
        'CLOUDINARY_CLOUD_NAME',
        defaultValue: 'dybruexet',
      );
      const cloudinaryUploadPreset = String.fromEnvironment(
        'CLOUDINARY_UPLOAD_PRESET',
        defaultValue: 'pictures',
      );
      const cloudinaryPid = String.fromEnvironment(
        'CLOUDINARY_PID',
        defaultValue: 'a516c86d-ffe7-4e9f-85a6-bfcbbe21a6e1',
      );

      return ServiceOnboardingRepository(
        FirebaseFirestore.instance,
        cloudinaryCloudName: cloudinaryCloudName,
        cloudinaryUploadPreset: cloudinaryUploadPreset,
        cloudinaryPid: cloudinaryPid,
      );
    });

final vendorOnboardingFormProvider =
    StateNotifierProvider.autoDispose<
      OnboardingFormNotifier,
      OnboardingFormState
    >((ref) => OnboardingFormNotifier(ref));

final plannerOnboardingFormProvider =
    StateNotifierProvider.autoDispose<
      OnboardingFormNotifier,
      OnboardingFormState
    >((ref) => OnboardingFormNotifier(ref));

class OnboardingFormNotifier extends StateNotifier<OnboardingFormState> {
  OnboardingFormNotifier(this._ref) : super(const OnboardingFormState());

  final Ref _ref;

  void setBusinessName(String value) {
    state = state.copyWith(businessName: value, clearError: true);
  }

  void setCategory(String? value) {
    state = state.copyWith(category: value, clearError: true);
  }

  void setPackageName(String value) {
    state = state.copyWith(packageName: value, clearError: true);
  }

  void toggleService(String service) {
    final current = [...state.selectedServices];
    if (current.contains(service)) {
      current.remove(service);
    } else {
      current.add(service);
    }
    state = state.copyWith(selectedServices: current, clearError: true);
  }

  void setLocation(String value) {
    state = state.copyWith(location: value, clearError: true);
  }

  void setDescription(String value) {
    state = state.copyWith(description: value, clearError: true);
  }

  void setServiceDetails(String value) {
    state = state.copyWith(serviceDetails: value, clearError: true);
  }

  void setPricing(String value) {
    state = state.copyWith(pricing: value, clearError: true);
  }

  Future<void> pickImages({required int maxImages}) async {
    final picker = _ref.read(imagePickerProvider);
    List<XFile> selected;
    try {
      selected = await picker.pickMultiImage();
    } on MissingPluginException {
      state = state.copyWith(
        errorMessage:
            'Image picker is not initialized. Stop the app and run flutter clean; flutter pub get; flutter run.',
      );
      return;
    } catch (_) {
      state = state.copyWith(
        errorMessage: 'Unable to open gallery. Please try again.',
      );
      return;
    }

    if (selected.isEmpty) return;

    final merged = [...state.images, ...selected];
    if (merged.length > maxImages) {
      state = state.copyWith(
        images: merged.take(maxImages).toList(),
        errorMessage: 'Maximum $maxImages images allowed.',
      );
      return;
    }

    state = state.copyWith(images: merged, clearError: true);
  }

  void removeImageAt(int index) {
    final updated = [...state.images]..removeAt(index);
    state = state.copyWith(images: updated, clearError: true);
  }

  void removeExistingImageAt(int index) {
    final updated = [...state.existingImageUrls]..removeAt(index);
    state = state.copyWith(existingImageUrls: updated, clearError: true);
  }

  Future<void> loadExistingProfile({
    required String userId,
    required String role,
  }) async {
    final repository = _ref.read(serviceOnboardingRepositoryProvider);
    final data = await repository.getServiceProfile(userId: userId, role: role);
    if (data == null || data.isEmpty) return;

    final existingImagesRaw = data['images'];
    final existingImages = existingImagesRaw is List
        ? existingImagesRaw
              .map((item) => item.toString().trim())
              .where((url) => url.isNotEmpty)
              .toList()
        : <String>[];

    final category =
        ((data['category'] as String?) ?? (data['serviceType'] as String?));

    final servicesRaw = data['services'];
    final services = servicesRaw is List
        ? servicesRaw
              .map((item) => item.toString().trim())
              .where((item) => item.isNotEmpty)
              .toList()
        : <String>[];

    final pricingValue =
        (data['pricing'] as String?) ??
        ((data['priceRange'] as num?)?.toString() ?? '');

    state = state.copyWith(
      businessName:
          ((data['businessName'] as String?) ?? (data['name'] as String?) ?? '')
              .trim(),
      packageName: (data['packageName'] as String? ?? '').trim(),
      category: category?.trim(),
      selectedServices: services,
      location: (data['location'] as String? ?? '').trim(),
      description: (data['description'] as String? ?? '').trim(),
      serviceDetails: (data['serviceDetails'] as String? ?? '').trim(),
      pricing: pricingValue.trim(),
      existingImageUrls: existingImages,
      clearError: true,
    );
  }

  String? validate({
    required String role,
    required int minImages,
    required bool pricingRequired,
  }) {
    final normalizedRole = role.trim().toLowerCase();

    if (state.businessName.trim().isEmpty) {
      return 'Business/Service name is required.';
    }

    if (normalizedRole != 'planner' && (state.category ?? '').isEmpty) {
      return 'Category is required.';
    }

    if (state.location.trim().isEmpty) return 'Location is required.';
    if (state.description.trim().isEmpty) return 'Description is required.';
    if (pricingRequired && state.pricing.trim().isEmpty) {
      return 'Pricing is required.';
    }
    final totalImages = state.images.length + state.existingImageUrls.length;
    if (totalImages < minImages) {
      return 'Please upload at least $minImages images.';
    }
    return null;
  }

  Future<void> submit({
    required String userId,
    required String role,
    required int minImages,
    required bool pricingRequired,
  }) async {
    final validationError = validate(
      role: role,
      minImages: minImages,
      pricingRequired: pricingRequired,
    );
    if (validationError != null) {
      state = state.copyWith(errorMessage: validationError);
      throw Exception(validationError);
    }

    state = state.copyWith(isSubmitting: true, clearError: true);

    try {
      final repository = _ref.read(serviceOnboardingRepositoryProvider);
      final uploadedUrls = await repository.uploadImages(
        userId: userId,
        role: role,
        images: state.images,
      );
      final allImageUrls = [...state.existingImageUrls, ...uploadedUrls];

      await repository.saveServiceProfile(
        userId: userId,
        role: role,
        businessName: state.businessName.trim(),
        category:
            state.category ??
            (state.selectedServices.isNotEmpty
                ? state.selectedServices.first
                : 'More'),
        location: state.location.trim(),
        description: state.description.trim(),
        packageName: state.packageName.trim(),
        serviceDetails: state.serviceDetails.trim(),
        services: state.selectedServices,
        pricing: state.pricing.trim(),
        imageUrls: allImageUrls,
      );

      final normalizedRole = role.trim().toLowerCase();
      if (normalizedRole == 'vendor' || normalizedRole == 'planner') {
        await _ref
            .read(subscriptionRepositoryProvider)
            .ensureDefaultSubscription(
              userId: userId,
              role: normalizedRole == 'vendor'
                  ? SubscriptionRole.vendor
                  : SubscriptionRole.planner,
            );

        await FirebaseFirestore.instance.collection('users').doc(userId).set({
          'role': normalizedRole,
        }, SetOptions(merge: true));
      }

      state = state.copyWith(
        isSubmitting: false,
        images: const <XFile>[],
        existingImageUrls: allImageUrls,
        clearError: true,
      );
    } catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Failed to submit form. Please try again.',
      );
      rethrow;
    }
  }
}
