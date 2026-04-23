import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/request_repository.dart';
import '../../data/vendor_request.dart';

final requestRepositoryProvider = Provider<RequestRepository>((ref) {
  return RequestRepository(FirebaseFirestore.instance);
});

final hostCallLimitProvider = Provider<int>((ref) {
  return ref.watch(requestRepositoryProvider).hostCallLimit;
});

final hostCallUsageProvider = StreamProvider.family<int, String>((
  ref,
  hosterId,
) {
  return ref.watch(requestRepositoryProvider).watchHostCallUsage(hosterId);
});

final vendorRequestsProvider = StreamProvider<List<VendorRequest>>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) {
    return Stream.value(const <VendorRequest>[]);
  }

  return ref.watch(requestRepositoryProvider).watchVendorRequests(user.uid);
});

final userRequestsProvider = StreamProvider<List<VendorRequest>>((ref) {
  final user = ref.watch(authStateProvider).valueOrNull;
  if (user == null) {
    return Stream.value(const <VendorRequest>[]);
  }

  return ref.watch(requestRepositoryProvider).watchUserRequests(user.uid);
});

final requestByIdProvider = StreamProvider.family<VendorRequest?, String>((
  ref,
  requestId,
) {
  return ref.watch(requestRepositoryProvider).watchRequestById(requestId);
});

final requestActionProvider =
    AutoDisposeAsyncNotifierProvider<RequestActionController, void>(
      RequestActionController.new,
    );

class RequestActionController extends AutoDisposeAsyncNotifier<void> {
  RequestRepository get _repository => ref.read(requestRepositoryProvider);

  @override
  Future<void> build() async {}

  Future<void> markExpiredIfNeeded(VendorRequest request) async {
    state = await AsyncValue.guard(
      () => _repository.markExpiredIfNeeded(request),
    );
  }

  Future<void> respondAvailable(VendorRequest request) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _repository.respondAvailable(request));
  }

  Future<void> respondNotAvailable(VendorRequest request) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => _repository.respondNotAvailable(request),
    );
  }

  Future<void> registerHostCall({
    required String hosterId,
    required String requestId,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => _repository.registerHostCall(hosterId: hosterId, requestId: requestId),
    );
  }

  Future<void> submitHostRating({
    required VendorRequest request,
    required double rating,
    required String review,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => _repository.submitHostRating(
        request: request,
        rating: rating,
        review: review,
      ),
    );
  }

  Future<void> submitServiceCompletion({
    required VendorRequest request,
    required bool completed,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => _repository.submitServiceCompletion(
        request: request,
        completed: completed,
      ),
    );
  }
}
