import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/hoster_repository.dart';
import '../../data/vendor_profile.dart';

const hosterCategories = <String>[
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

final hosterRepositoryProvider = Provider<HosterRepository>((ref) {
  return HosterRepository(FirebaseFirestore.instance);
});

final vendorListProvider =
    StreamProvider.family<List<VendorProfile>, VendorFilter>((ref, filter) {
      return ref
          .watch(hosterRepositoryProvider)
          .watchVendors(category: filter.category, location: filter.location);
    });

final vendorDetailsProvider =
    StreamProvider.family<VendorProfile?, ProviderLookupKey>((ref, key) {
      return ref
          .watch(hosterRepositoryProvider)
          .watchVendorById(vendorId: key.id, providerRole: key.role);
    });

final requestCreationProvider =
    AutoDisposeAsyncNotifierProvider<RequestCreationController, void>(
      RequestCreationController.new,
    );

final packageRatingProvider =
    AutoDisposeAsyncNotifierProvider<PackageRatingController, void>(
      PackageRatingController.new,
    );

class RequestCreationController extends AutoDisposeAsyncNotifier<void> {
  HosterRepository get _repository => ref.read(hosterRepositoryProvider);

  @override
  Future<void> build() async {}

  Future<void> sendRequest({
    required String vendorDocId,
    required String vendorUserId,
    required String vendorRole,
    required String location,
    required DateTime eventDate,
    required String message,
  }) async {
    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) {
      throw Exception('Please login again.');
    }

    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final profile = await ref
          .read(authRepositoryProvider)
          .getUserProfile(user.uid);
      final userName =
          (profile?['email'] as String?) ?? user.email ?? 'Event Hoster';

      await _repository.createRequest(
        userId: user.uid,
        vendorDocId: vendorDocId,
        vendorUserId: vendorUserId,
        vendorRole: vendorRole,
        userName: userName,
        location: location,
        eventDate: eventDate,
        message: message,
      );
    });
  }
}

class PackageRatingController extends AutoDisposeAsyncNotifier<void> {
  HosterRepository get _repository => ref.read(hosterRepositoryProvider);

  @override
  Future<void> build() async {}

  Future<void> ratePlannerPackage({
    required String plannerUserId,
    required double rating,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => _repository.ratePlannerPackage(
        plannerUserId: plannerUserId,
        rating: rating,
      ),
    );
  }
}

class VendorFilter {
  const VendorFilter({this.category, this.location});

  final String? category;
  final String? location;

  @override
  bool operator ==(Object other) {
    return other is VendorFilter &&
        other.category == category &&
        other.location == location;
  }

  @override
  int get hashCode => Object.hash(category, location);
}

class ProviderLookupKey {
  const ProviderLookupKey({required this.id, required this.role});

  final String id;
  final String role;

  @override
  bool operator ==(Object other) {
    return other is ProviderLookupKey && other.id == id && other.role == role;
  }

  @override
  int get hashCode => Object.hash(id, role);
}
