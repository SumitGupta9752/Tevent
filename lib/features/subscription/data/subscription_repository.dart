import 'package:cloud_firestore/cloud_firestore.dart';

import 'subscription_models.dart';

class SubscriptionRepository {
  SubscriptionRepository(this._firestore);

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _subscriptionRef(String userId) {
    return _firestore.collection('subscriptions').doc(userId);
  }

  Stream<SubscriptionStatus?> watchSubscription(
    String userId, {
    required SubscriptionRole role,
  }) {
    final normalizedUserId = userId.trim();
    if (normalizedUserId.isEmpty) {
      return Stream.value(null);
    }

    return _firestore
        .collection('subscriptions')
        .where('firebase_uid', isEqualTo: normalizedUserId)
        .snapshots()
        .asyncMap((snapshot) async {
      final roleCode = role.name;
      final websiteCandidates = snapshot.docs
          .where((doc) {
            final data = doc.data();
            final planData =
                data['plan'] is Map<String, dynamic> ? data['plan'] as Map<String, dynamic> : <String, dynamic>{};
            final userType = (planData['user_type'] as String?)?.trim().toLowerCase() ??
                (data['role'] as String?)?.trim().toLowerCase() ??
                '';
            return userType == roleCode ||
                (roleCode == 'planner' &&
                    (userType == 'eventplanner' || userType == 'event planner'));
          })
          .toList()
        ..sort((a, b) {
          final aDate = _sortDate(a.data());
          final bDate = _sortDate(b.data());
          return bDate.compareTo(aDate);
        });

      if (websiteCandidates.isNotEmpty) {
        return SubscriptionStatus.fromWebsiteDoc(websiteCandidates.first);
      }

      final legacyDoc = await _subscriptionRef(normalizedUserId).get();
      if (!legacyDoc.exists) return null;
      return SubscriptionStatus.fromDoc(legacyDoc);
    });
  }

  Future<void> ensureDefaultSubscription({
    required String userId,
    required SubscriptionRole role,
  }) async {
    final ref = _subscriptionRef(userId);
    final snapshot = await ref.get();
    if (snapshot.exists) return;

    await ref.set({
      'role': roleLabel(role),
      'totalRequestsAllowed': 3,
      'requestsUsed': 0,
      'isActive': true,
      'planName': 'FREE',
      'startDate': FieldValue.serverTimestamp(),
      'endDate': null,
    });
  }

  Future<void> buyPlan({
    required String userId,
    required SubscriptionRole role,
    required SubscriptionPlan plan,
  }) async {
    final subRef = _subscriptionRef(userId);
    final roleRef = _firestore
        .collection(role == SubscriptionRole.vendor ? 'vendors' : 'planner')
        .doc(userId);

    await _firestore.runTransaction((tx) async {
      final subSnap = await tx.get(subRef);
      final data = subSnap.data() ?? <String, dynamic>{};
      final currentAllowed = (data['totalRequestsAllowed'] as num?)?.toInt() ?? 3;
      final currentUsed = (data['requestsUsed'] as num?)?.toInt() ?? 0;

      tx.set(subRef, {
        'role': roleLabel(role),
        'totalRequestsAllowed': currentAllowed + plan.requestCount,
        'requestsUsed': currentUsed,
        'leadsRemaining': (currentAllowed + plan.requestCount - currentUsed)
            .clamp(0, currentAllowed + plan.requestCount),
        'isActive': true,
        'planName': plan.name,
        'amountPaid': plan.price,
        'startDate': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      tx.set(roleRef, {'isActive': true}, SetOptions(merge: true));
    });
  }

  DateTime _sortDate(Map<String, dynamic> data) {
    final endDate = _asDateTime(data['end_date']);
    if (endDate != null) return endDate;
    final createdAt = _asDateTime(data['created_at']);
    if (createdAt != null) return createdAt;
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  DateTime? _asDateTime(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
