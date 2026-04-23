import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/subscription_models.dart';
import '../../data/subscription_repository.dart';

final subscriptionRepositoryProvider = Provider<SubscriptionRepository>((ref) {
  return SubscriptionRepository(FirebaseFirestore.instance);
});

final vendorSubscriptionProvider =
    StreamProvider.family<SubscriptionStatus?, String>((ref, userId) {
      return ref.watch(subscriptionRepositoryProvider).watchSubscription(
            userId,
            role: SubscriptionRole.vendor,
          );
    });

final plannerSubscriptionProvider =
    StreamProvider.family<SubscriptionStatus?, String>((ref, userId) {
      return ref.watch(subscriptionRepositoryProvider).watchSubscription(
            userId,
            role: SubscriptionRole.planner,
          );
    });

final subscriptionActionProvider =
    AutoDisposeAsyncNotifierProvider<SubscriptionActionController, void>(
      SubscriptionActionController.new,
    );

class SubscriptionActionController extends AutoDisposeAsyncNotifier<void> {
  SubscriptionRepository get _repository => ref.read(subscriptionRepositoryProvider);

  @override
  Future<void> build() async {}

  Future<void> buyPlan({
    required String userId,
    required SubscriptionRole role,
    required SubscriptionPlan plan,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() {
      return _repository.buyPlan(userId: userId, role: role, plan: plan);
    });
  }
}
