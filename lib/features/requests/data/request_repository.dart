import 'package:cloud_firestore/cloud_firestore.dart';

import 'vendor_request.dart';

class RequestRepository {
  RequestRepository(this._firestore);

  final FirebaseFirestore _firestore;
  static const int _hostCallLimit = 3;

  int get hostCallLimit => _hostCallLimit;

  Stream<List<VendorRequest>> watchVendorRequests(String vendorId) {
    return _firestore
        .collection('requests')
        .where('vendorId', isEqualTo: vendorId)
        .snapshots()
        .map((snapshot) {
          final requests = snapshot.docs.map(VendorRequest.fromDoc).toList();
          requests.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return requests;
        });
  }

  Stream<List<VendorRequest>> watchUserRequests(String userId) {
    return _firestore
        .collection('requests')
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
          final requests = snapshot.docs.map(VendorRequest.fromDoc).toList();
          requests.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return requests;
        });
  }

  Stream<VendorRequest?> watchRequestById(String requestId) {
    return _firestore.collection('requests').doc(requestId).snapshots().map((
      doc,
    ) {
      if (!doc.exists) return null;
      return VendorRequest.fromDoc(doc);
    });
  }

  Stream<int> watchHostCallUsage(String hosterId) {
    if (hosterId.trim().isEmpty) {
      return Stream.value(0);
    }

    return _firestore
        .collection('host_call_usage')
        .doc(hosterId)
        .snapshots()
        .map((doc) {
          final data = doc.data() ?? <String, dynamic>{};
          return (data['usedCalls'] as num?)?.toInt() ?? 0;
        });
  }

  Future<void> markExpiredIfNeeded(VendorRequest request) async {
    if (request.status == 'expired') return;
    if (DateTime.now().isBefore(request.expiryTime)) return;

    await _firestore.collection('requests').doc(request.id).update({
      'status': 'expired',
    });
  }

  Future<void> respondAvailable(VendorRequest request) async {
    final responseMessage =
        'Thanks for your request! Our team will contact you within 24-48 hours.';

    await _firestore.collection('requests').doc(request.id).set({
      'status': 'available',
      'responseMessage': responseMessage,
      'respondedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await _firestore.collection('notifications').add({
      'userId': request.userId,
      'title': 'Vendor is available',
      'message': '${request.vendorName} marked your request as available.',
      'type': 'request_available',
      'requestId': request.id,
      'fromUserId': request.vendorId,
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> respondNotAvailable(VendorRequest request) async {
    await _firestore.collection('requests').doc(request.id).set({
      'status': 'not_available',
      'responseMessage': 'Sorry, this request is not available right now.',
      'respondedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await _firestore.collection('notifications').add({
      'userId': request.userId,
      'title': 'Vendor is not available',
      'message': '${request.vendorName} marked your request as not available.',
      'type': 'request_not_available',
      'requestId': request.id,
      'fromUserId': request.vendorId,
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> registerHostCall({
    required String hosterId,
    required String requestId,
  }) async {
    if (hosterId.trim().isEmpty) {
      throw Exception('Please login again.');
    }

    final requestRef = _firestore.collection('requests').doc(requestId);

    await _firestore.runTransaction((tx) async {
      final requestSnap = await tx.get(requestRef);
      if (!requestSnap.exists) {
        throw Exception('Request not found.');
      }

      final requestData = requestSnap.data() ?? <String, dynamic>{};
      final used = (requestData['hostCallCount'] as num?)?.toInt() ?? 0;

      if (used >= _hostCallLimit) {
        throw Exception(
          'Call limit reached for this request cycle (3/3). After 3 days, update service completion to reset calls.',
        );
      }

      tx.set(requestRef, {
        'hostCallCount': used + 1,
        'hostLastCallAt': FieldValue.serverTimestamp(),
        'serviceFollowupAt': Timestamp.fromDate(
          DateTime.now().add(const Duration(days: 3)),
        ),
        'serviceCompletionStatus': 'pending_followup',
        'serviceCompletionMarkedAt': null,
      }, SetOptions(merge: true));
    });
  }

  Future<void> submitServiceCompletion({
    required VendorRequest request,
    required bool completed,
  }) async {
    final requestRef = _firestore.collection('requests').doc(request.id);
    final completionStatus = completed ? 'completed' : 'not_completed';
    final responseMessage = completed
        ? 'Service completed. You can request this vendor again.'
        : 'Service not completed yet. You can request similar service again.';

    await requestRef.set({
      'status': completed ? 'completed' : request.status,
      'responseMessage': responseMessage,
      'serviceCompletionStatus': completionStatus,
      'serviceCompletionMarkedAt': FieldValue.serverTimestamp(),
      'hostCallCount': 0,
      'hostLastCallAt': null,
      'serviceFollowupAt': null,
      'hostRated': false,
      'hostRating': null,
      'hostReview': null,
      'hostRatedAt': null,
    }, SetOptions(merge: true));
  }

  Future<void> submitHostRating({
    required VendorRequest request,
    required double rating,
    required String review,
  }) async {
    final clampedRating = rating.clamp(1, 5).toDouble();
    final requestRef = _firestore.collection('requests').doc(request.id);
    final vendorRef = _firestore.collection('vendors').doc(request.vendorId);
    final ratingRef = _firestore
        .collection('request_ratings')
        .doc('${request.id}_${request.userId}');

    await _firestore.runTransaction((tx) async {
      final requestSnap = await tx.get(requestRef);
      final requestData = requestSnap.data() ?? <String, dynamic>{};
      final alreadyRated = (requestData['hostRated'] as bool?) ?? false;
      if (alreadyRated) {
        throw Exception('You already rated this request.');
      }

      final vendorSnap = await tx.get(vendorRef);
      final vendorData = vendorSnap.data() ?? <String, dynamic>{};
      final previousCount = (vendorData['ratingCount'] as num?)?.toInt() ?? 0;
      final previousTotal = (vendorData['ratingTotal'] as num?)?.toDouble() ?? 0;
      final nextCount = previousCount + 1;
      final nextTotal = previousTotal + clampedRating;
      final nextAverage = nextTotal / nextCount;

      tx.set(vendorRef, {
        'rating': nextAverage,
        'ratingCount': nextCount,
        'ratingTotal': nextTotal,
      }, SetOptions(merge: true));

      tx.set(requestRef, {
        'hostRated': true,
        'hostRating': clampedRating,
        'hostReview': review.trim(),
        'hostRatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      tx.set(ratingRef, {
        'requestId': request.id,
        'hosterId': request.userId,
        'hosterName': request.userName,
        'vendorId': request.vendorId,
        'vendorName': request.vendorName,
        'rating': clampedRating,
        'review': review.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    });
  }
}
