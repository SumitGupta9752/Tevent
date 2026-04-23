import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'vendor_profile.dart';

class LeadLimitReachedException implements Exception {
  LeadLimitReachedException(this.message);

  final String message;

  @override
  String toString() => message;
}

class HosterRepository {
  HosterRepository(this._firestore);

  final FirebaseFirestore _firestore;

  Stream<List<VendorProfile>> watchVendors({
    String? category,
    String? location,
  }) {
    final normalizedCategory = _normalizeFilterValue(category);
    final normalizedLocation = _normalizeFilterValue(location);

    return Stream.multi((controller) {
      List<QueryDocumentSnapshot<Map<String, dynamic>>> vendorDocs =
          const <QueryDocumentSnapshot<Map<String, dynamic>>>[];
      List<QueryDocumentSnapshot<Map<String, dynamic>>> plannerDocs =
          const <QueryDocumentSnapshot<Map<String, dynamic>>>[];
      var emitVersion = 0;

      Future<void> emitCombinedProfiles() async {
        final currentVersion = ++emitVersion;

        final vendorProfiles = vendorDocs
            .map(VendorProfile.fromDoc)
            .toList(growable: false);

        final plannerProfiles = <VendorProfile>[];
        for (final doc in plannerDocs) {
          final profile = await _buildPlannerProfile(doc);
          if (profile != null) {
            plannerProfiles.add(profile);
          }
        }

        if (currentVersion != emitVersion) return;

        final profiles =
            <VendorProfile>[
                ...vendorProfiles,
                ...plannerProfiles,
              ].where((profile) => profile.isActive).where((profile) {
                if (normalizedCategory.isNotEmpty) {
                  final candidate = _normalizeFilterValue(profile.category);
                  final categoryMatches =
                      candidate == normalizedCategory ||
                      candidate.contains(normalizedCategory) ||
                      normalizedCategory.contains(candidate);
                  if (!categoryMatches) return false;
                }

                if (normalizedLocation.isNotEmpty) {
                  final candidate = _normalizeFilterValue(profile.location);
                  if (!candidate.contains(normalizedLocation)) return false;
                }

                return true;
              }).toList()
              ..sort((a, b) => a.businessName.compareTo(b.businessName));

        controller.add(profiles);
      }

      final vendorSub = _firestore.collection('vendors').snapshots().listen((
        snapshot,
      ) {
        vendorDocs = snapshot.docs;
        unawaited(emitCombinedProfiles());
      }, onError: controller.addError);

      final plannerSub = _firestore.collection('planner').snapshots().listen((
        snapshot,
      ) {
        plannerDocs = snapshot.docs;
        unawaited(emitCombinedProfiles());
      }, onError: controller.addError);

      controller.onCancel = () async {
        await vendorSub.cancel();
        await plannerSub.cancel();
      };
    });
  }

  Stream<VendorProfile?> watchVendorById({
    required String vendorId,
    String? providerRole,
  }) {
    final id = vendorId.trim();
    if (id.isEmpty) return Stream.value(null);

    final refs = _candidateProviderRefs(id, preferredRole: providerRole);

    return Stream.multi((controller) {
      final latestDocs = List<DocumentSnapshot<Map<String, dynamic>>?>.filled(
        refs.length,
        null,
      );
      var emitVersion = 0;

      Future<void> emitResolvedProfile() async {
        final currentVersion = ++emitVersion;

        for (var i = 0; i < latestDocs.length; i++) {
          final doc = latestDocs[i];
          if (doc != null && doc.exists) {
            final profile = await _profileFromProviderDoc(doc);
            if (currentVersion != emitVersion) return;
            controller.add(profile);
            return;
          }
        }

        if (currentVersion != emitVersion) return;
        controller.add(null);
      }

      final subscriptions =
          <StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>[];
      for (var i = 0; i < refs.length; i++) {
        final index = i;
        subscriptions.add(
          refs[i].snapshots().listen((doc) {
            latestDocs[index] = doc;
            unawaited(emitResolvedProfile());
          }, onError: controller.addError),
        );
      }

      controller.onCancel = () async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
      };
    });
  }

  Future<int> countUserRequests(String userId) async {
    final snapshot = await _firestore
        .collection('requests')
        .where('userId', isEqualTo: userId)
        .get();

    final openStatuses = <String>{'pending', 'available'};
    return snapshot.docs.where((doc) {
      final data = doc.data();
      final status = (data['status'] as String?)?.trim().toLowerCase() ?? '';
      return openStatuses.contains(status);
    }).length;
  }

  Future<void> createRequest({
    required String userId,
    required String vendorDocId,
    required String vendorUserId,
    required String vendorRole,
    required String userName,
    required String location,
    required DateTime eventDate,
    required String message,
  }) async {
    final refs = _candidateProviderRefs(vendorDocId, preferredRole: vendorRole);

    DocumentSnapshot<Map<String, dynamic>>? providerDoc;
    DocumentReference<Map<String, dynamic>>? roleDocRef;
    for (final ref in refs) {
      final snapshot = await ref.get();
      if (!snapshot.exists) continue;
      providerDoc = snapshot;
      roleDocRef = ref;
      break;
    }

    if (providerDoc == null || roleDocRef == null || !providerDoc.exists) {
      throw Exception('Provider not found. Please try another provider.');
    }

    final providerData = providerDoc.data() ?? <String, dynamic>{};
    final providerRole = _normalizeProviderRole(providerData);
    final effectiveProviderData = providerRole == 'planner'
        ? await _plannerDataWithLatestPackage(roleDocRef, providerData)
        : providerData;
    final vendorRoleLabel = _roleLabel(providerRole);

    final targetVendorUserId =
        (effectiveProviderData['userId'] as String?) ??
        (effectiveProviderData['firebaseUid'] as String?) ??
        vendorUserId.trim();
    if (targetVendorUserId.isEmpty) {
      throw Exception('Invalid provider profile. Please try another provider.');
    }

    if (targetVendorUserId.trim() == userId.trim()) {
      throw Exception('You cannot send request to your own profile.');
    }

    final vendorName =
        (effectiveProviderData['packageName'] as String?) ??
        (effectiveProviderData['businessName'] as String?) ??
        (effectiveProviderData['name'] as String?) ??
        'Vendor';
    final vendorUserDoc = await _firestore
        .collection('users')
        .doc(targetVendorUserId)
        .get();
    final vendorUserData = vendorUserDoc.data() ?? <String, dynamic>{};
    final vendorPhone = _pickPhoneNumber([
      effectiveProviderData['phone'],
      effectiveProviderData['mobile'],
      effectiveProviderData['contactNumber'],
      vendorUserData['mobile'],
      vendorUserData['phone'],
    ]);
    final hostUserDoc = await _firestore.collection('users').doc(userId).get();
    final hostUserData = hostUserDoc.data() ?? <String, dynamic>{};
    final hostDisplayName = _pickDisplayName([
      hostUserData['name'],
      hostUserData['email'],
      userName,
    ]);
    final hostPhone = _pickPhoneNumber([
      hostUserData['mobile'],
      hostUserData['phone'],
      hostUserData['contactNumber'],
    ]);

    final subscriptionRole = vendorRoleLabel;

    final subscriptionRef = _firestore
        .collection('subscriptions')
        .doc(targetVendorUserId);
    final resolvedRoleDocRef = roleDocRef;

    final webSubscriptionsSnapshot = await _firestore
        .collection('subscriptions')
        .where('firebase_uid', isEqualTo: targetVendorUserId)
        .get();
    final websiteSubscriptionDoc = _pickWebsiteSubscription(
      webSubscriptionsSnapshot.docs,
      providerRole,
    );

    await _firestore.runTransaction((tx) async {
      if (websiteSubscriptionDoc != null) {
        final webRef = websiteSubscriptionDoc.reference;
        final webSnapshot = await tx.get(webRef);
        final webData = webSnapshot.data() ?? <String, dynamic>{};
        final planData = webData['plan'] is Map<String, dynamic>
            ? webData['plan'] as Map<String, dynamic>
            : <String, dynamic>{};

        final leadsFromPlan = (planData['leads'] as num?)?.toInt() ?? 0;
        final leadsUsed = (webData['leads_used'] as num?)?.toInt() ?? 0;
        final remainingRaw = (webData['leads_remaining'] as num?)?.toInt();
        final leadsRemaining =
            remainingRaw ??
            (leadsFromPlan > 0
                ? (leadsFromPlan - leadsUsed).clamp(0, leadsFromPlan).toInt()
                : 0);
        final isActive = (webData['is_active'] as bool?) ?? true;
        final endDate = _asDateTime(webData['end_date']);
        final expired = endDate != null && DateTime.now().isAfter(endDate);

        if (!isActive || expired || leadsRemaining <= 0) {
          tx.set(webRef, {
            'is_active': false,
            'leads_remaining': leadsRemaining < 0 ? 0 : leadsRemaining,
            'updated_at': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
          tx.set(resolvedRoleDocRef, {
            'isActive': false,
          }, SetOptions(merge: true));
          throw LeadLimitReachedException(
            'This provider reached the lead limit and is temporarily unavailable.',
          );
        }

        final nextUsed = leadsUsed + 1;
        final nextRemaining = leadsRemaining - 1;

        tx.set(webRef, {
          'leads_used': nextUsed,
          'leads_remaining': nextRemaining < 0 ? 0 : nextRemaining,
          'is_active': nextRemaining > 0 && !expired,
          'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        tx.set(resolvedRoleDocRef, {'isActive': true}, SetOptions(merge: true));
        return;
      }

      final subSnapshot = await tx.get(subscriptionRef);
      final subData = subSnapshot.data() ?? <String, dynamic>{};

      final totalAllowed =
          (subData['totalRequestsAllowed'] as num?)?.toInt() ?? 3;
      final requestsUsed = (subData['requestsUsed'] as num?)?.toInt() ?? 0;
      final isActive = (subData['isActive'] as bool?) ?? true;
      final planName = (subData['planName'] as String?) ?? 'FREE';

      if (!isActive || requestsUsed >= totalAllowed) {
        tx.set(subscriptionRef, {
          'role': subscriptionRole,
          'totalRequestsAllowed': totalAllowed,
          'requestsUsed': requestsUsed,
          'leadsRemaining': (totalAllowed - requestsUsed).clamp(
            0,
            totalAllowed,
          ),
          'isActive': false,
          'planName': planName,
        }, SetOptions(merge: true));
        tx.set(resolvedRoleDocRef, {
          'isActive': false,
        }, SetOptions(merge: true));
        throw LeadLimitReachedException(
          'This provider reached the lead limit and is temporarily unavailable.',
        );
      }

      final nextUsed = requestsUsed + 1;
      tx.set(subscriptionRef, {
        'role': subscriptionRole,
        'totalRequestsAllowed': totalAllowed,
        'requestsUsed': nextUsed,
        'leadsRemaining': (totalAllowed - nextUsed).clamp(0, totalAllowed),
        'isActive': true,
        'planName': planName,
        'startDate': subData['startDate'] ?? FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      tx.set(resolvedRoleDocRef, {'isActive': true}, SetOptions(merge: true));
    });

    final now = FieldValue.serverTimestamp();
    final requestRef = _firestore.collection('requests').doc();

    await requestRef.set({
      'userId': userId,
      'vendorId': targetVendorUserId,
      'vendorDocId': vendorDocId,
      'vendorRole': vendorRoleLabel,
      'vendorName': vendorName,
      'vendorPhone': vendorPhone,
      'hostPhone': hostPhone,
      'hostCallCount': 0,
      'hostLastCallAt': null,
      'hostRated': false,
      'hostRating': null,
      'hostReview': null,
      'serviceFollowupAt': null,
      'serviceCompletionStatus': 'none',
      'serviceCompletionMarkedAt': null,
      'userName': userName,
      'location': location,
      'eventDate': Timestamp.fromDate(eventDate),
      'message': message,
      'status': 'pending',
      'createdAt': now,
      'expiryTime': Timestamp.fromDate(
        DateTime.now().add(const Duration(hours: 4)),
      ),
    });

    await _firestore.collection('notifications').add({
      'userId': targetVendorUserId,
      'title': 'New request received',
      'message': '$hostDisplayName sent a new event request.',
      'type': 'request_created',
      'requestId': requestRef.id,
      'fromUserId': userId,
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  String _pickPhoneNumber(List<dynamic> values) {
    for (final value in values) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty) {
        return text;
      }
    }
    return '';
  }

  String _pickDisplayName(List<dynamic> values) {
    for (final value in values) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty) {
        return text;
      }
    }
    return 'Hoster';
  }

  String _normalizeProviderRole(Map<String, dynamic> providerData) {
    final rawRole = (providerData['role'] as String?)?.trim() ?? '';
    final normalized = rawRole.toLowerCase();
    if (normalized.isEmpty) {
      final inferredPlanner =
          providerData['experience'] != null ||
          providerData['packageName'] != null ||
          providerData['serviceDetails'] != null;
      return inferredPlanner ? 'planner' : 'vendor';
    }

    if (normalized == 'planner' ||
        normalized == 'eventplanner' ||
        normalized == 'event planner') {
      return 'planner';
    }

    return 'vendor';
  }

  String _roleLabel(String normalizedRole) {
    return normalizedRole == 'planner' ? 'EventPlanner' : 'Vendor';
  }

  String _normalizeFilterValue(String? raw) {
    if (raw == null) return '';
    return raw.trim().toLowerCase();
  }

  QueryDocumentSnapshot<Map<String, dynamic>>? _pickWebsiteSubscription(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    String providerRole,
  ) {
    final normalizedProviderRole = providerRole.trim().toLowerCase();
    final candidates =
        docs.where((doc) {
          final data = doc.data();
          final planData = data['plan'] is Map<String, dynamic>
              ? data['plan'] as Map<String, dynamic>
              : <String, dynamic>{};
          final userType =
              (planData['user_type'] as String?)?.trim().toLowerCase() ??
              (data['role'] as String?)?.trim().toLowerCase() ??
              '';

          if (normalizedProviderRole == 'planner') {
            return userType == 'planner' ||
                userType == 'eventplanner' ||
                userType == 'event planner';
          }

          return userType == 'vendor' || userType.isEmpty;
        }).toList()..sort((a, b) {
          final aDate = _sortDate(a.data());
          final bDate = _sortDate(b.data());
          return bDate.compareTo(aDate);
        });

    if (candidates.isEmpty) return null;
    return candidates.first;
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

  Future<void> ratePlannerPackage({
    required String plannerUserId,
    required double rating,
  }) async {
    final clampedRating = rating.clamp(1, 5).toDouble();
    final plannerRef = _firestore.collection('planner').doc(plannerUserId);
    final legacyPlannerRef = _firestore
        .collection('vendors')
        .doc(plannerUserId);

    await _firestore.runTransaction((tx) async {
      final plannerSnapshot = await tx.get(plannerRef);
      final targetRef = plannerSnapshot.exists ? plannerRef : legacyPlannerRef;
      final targetSnapshot = plannerSnapshot.exists
          ? plannerSnapshot
          : await tx.get(legacyPlannerRef);
      final plannerData = targetSnapshot.data() ?? <String, dynamic>{};

      final previousCount = (plannerData['ratingCount'] as num?)?.toInt() ?? 0;
      final previousTotal =
          (plannerData['ratingTotal'] as num?)?.toDouble() ?? 0;

      final nextCount = previousCount + 1;
      final nextTotal = previousTotal + clampedRating;
      final nextAverage = nextTotal / nextCount;

      final payload = {
        'rating': nextAverage,
        'ratingCount': nextCount,
        'ratingTotal': nextTotal,
      };

      tx.set(targetRef, payload, SetOptions(merge: true));
    });
  }

  Future<VendorProfile> _profileFromProviderDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    if (doc.reference.parent.id == 'planner') {
      final plannerProfile = await _buildPlannerProfile(doc);
      if (plannerProfile != null) return plannerProfile;
    }
    return VendorProfile.fromDoc(doc);
  }

  Future<VendorProfile?> _buildPlannerProfile(
    DocumentSnapshot<Map<String, dynamic>> plannerDoc,
  ) async {
    final rootData = plannerDoc.data();
    if (rootData == null) return null;

    final mergedData = await _plannerDataWithLatestPackage(
      plannerDoc.reference,
      rootData,
    );
    return VendorProfile.fromMap(plannerDoc.id, mergedData);
  }

  Future<Map<String, dynamic>> _plannerDataWithLatestPackage(
    DocumentReference<Map<String, dynamic>> plannerRef,
    Map<String, dynamic> plannerData,
  ) async {
    final packageData = await _latestActivePackageData(plannerRef);
    final rootUserId = (plannerData['userId'] as String?)?.trim() ?? '';
    final rootFirebaseUid =
        (plannerData['firebaseUid'] as String?)?.trim() ?? '';
    final merged = <String, dynamic>{
      ...plannerData,
      'role': 'planner',
      'userId': rootUserId.isNotEmpty
          ? rootUserId
          : rootFirebaseUid.isNotEmpty
          ? rootFirebaseUid
          : plannerRef.id,
    };

    if (packageData == null) {
      merged['images'] = <String>[];
      return merged;
    }

    merged['packageName'] =
        (packageData['packageName'] as String?)?.trim() ??
        (merged['packageName'] as String? ?? '');
    merged['serviceDetails'] =
        (packageData['serviceDetails'] as String?)?.trim() ??
        (merged['serviceDetails'] as String? ?? '');

    final packageServices = packageData['services'];
    if (packageServices is List) {
      merged['services'] = packageServices;
    }

    final pricing = packageData['pricing'];
    if (pricing is Map<String, dynamic>) {
      final base = pricing['base'];
      final currency = (pricing['currency'] as String?)?.trim().toUpperCase();
      if (base != null) {
        final baseText = base is num
            ? base.toStringAsFixed(0)
            : base.toString();
        merged['pricing'] = currency == null || currency.isEmpty
            ? baseText
            : '$currency $baseText';
      }
    } else if (pricing != null) {
      merged['pricing'] = pricing.toString();
    }

    final packageImages = packageData['images'];
    if (packageImages is List) {
      merged['images'] = packageImages;
      merged['image'] = packageImages.isNotEmpty
          ? packageImages.first.toString()
          : '';
    }

    return merged;
  }

  Future<Map<String, dynamic>?> _latestActivePackageData(
    DocumentReference<Map<String, dynamic>> plannerRef,
  ) async {
    try {
      final snapshot = await plannerRef.collection('packages').get();
      final activePackages = snapshot.docs.where((doc) {
        final data = doc.data();
        return (data['isActive'] as bool?) ?? true;
      }).toList();

      if (activePackages.isEmpty) return null;

      activePackages.sort((a, b) {
        final aDate = _packageSortDate(a.data());
        final bDate = _packageSortDate(b.data());
        return bDate.compareTo(aDate);
      });

      return activePackages.first.data();
    } catch (_) {
      return null;
    }
  }

  DateTime _packageSortDate(Map<String, dynamic> data) {
    final updatedAt = _asDateTime(data['updatedAt']);
    if (updatedAt != null) return updatedAt;
    final createdAt = _asDateTime(data['createdAt']);
    if (createdAt != null) return createdAt;
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  List<DocumentReference<Map<String, dynamic>>> _candidateProviderRefs(
    String docId, {
    String? preferredRole,
  }) {
    final id = docId.trim();
    final normalizedRole = preferredRole?.trim().toLowerCase() ?? '';

    if (normalizedRole == 'planner' ||
        normalizedRole == 'eventplanner' ||
        normalizedRole == 'event planner') {
      return <DocumentReference<Map<String, dynamic>>>[
        _firestore.collection('planner').doc(id),
        _firestore.collection('vendors').doc(id),
      ];
    }

    return <DocumentReference<Map<String, dynamic>>>[
      _firestore.collection('vendors').doc(id),
      _firestore.collection('planner').doc(id),
    ];
  }
}
