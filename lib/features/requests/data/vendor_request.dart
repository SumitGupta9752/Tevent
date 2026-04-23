import 'package:cloud_firestore/cloud_firestore.dart';

class VendorRequest {
  VendorRequest({
    required this.id,
    required this.userId,
    required this.vendorId,
    required this.vendorDocId,
    required this.userName,
    required this.location,
    required this.eventDate,
    required this.message,
    required this.status,
    required this.createdAt,
    required this.expiryTime,
    this.responseMessage,
    this.hostCallCount = 0,
    this.hostRated = false,
    this.hostRating,
    this.hostReview,
    this.hostLastCallAt,
    this.serviceFollowupAt,
    this.serviceCompletionStatus = 'none',
    required this.vendorName,
    this.vendorPhone = '',
    this.hostPhone = '',
    required this.vendorRole,
  });

  final String id;
  final String userId;
  final String vendorId;
  final String vendorDocId;
  final String vendorName;
  final String vendorPhone;
  final String hostPhone;
  final String vendorRole;
  final String userName;
  final String location;
  final DateTime? eventDate;
  final String message;
  final String status;
  final DateTime createdAt;
  final DateTime expiryTime;
  final String? responseMessage;
  final int hostCallCount;
  final bool hostRated;
  final double? hostRating;
  final String? hostReview;
  final DateTime? hostLastCallAt;
  final DateTime? serviceFollowupAt;
  final String serviceCompletionStatus;

  bool get isExpired =>
      DateTime.now().isAfter(expiryTime) || status == 'expired';

  bool get isServiceFollowupDue {
    if (serviceCompletionStatus != 'pending_followup') return false;
    final followupAt = serviceFollowupAt;
    if (followupAt == null) return false;
    return !DateTime.now().isBefore(followupAt);
  }

  factory VendorRequest.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final createdAtTs = data['createdAt'] as Timestamp?;
    final expiryTs = data['expiryTime'] as Timestamp?;
    final eventDateTs = data['eventDate'] as Timestamp?;
    final hostLastCallTs = data['hostLastCallAt'] as Timestamp?;
    final followupTs = data['serviceFollowupAt'] as Timestamp?;

    final createdAt = createdAtTs?.toDate() ?? DateTime.now();
    final expiryTime =
        expiryTs?.toDate() ?? createdAt.add(const Duration(hours: 4));

    return VendorRequest(
      id: doc.id,
      userId: _asString(data['userId']),
      vendorId: _asString(data['vendorId']),
      vendorDocId: _asString(
        data['vendorDocId'],
        fallback: _asString(data['vendorId']),
      ),
      vendorName: _asString(data['vendorName'], fallback: 'Vendor'),
      vendorPhone: _asString(data['vendorPhone']),
      hostPhone: _asString(data['hostPhone']),
      vendorRole: _asString(data['vendorRole'], fallback: 'Vendor'),
      userName: _asString(data['userName'], fallback: 'Customer'),
      location: _asString(data['location'], fallback: 'Unknown location'),
      eventDate: eventDateTs?.toDate(),
      message: _asString(data['message']),
      status: _asString(data['status'], fallback: 'pending'),
      createdAt: createdAt,
      expiryTime: expiryTime,
      responseMessage: _asNullableString(data['responseMessage']),
      hostCallCount: (data['hostCallCount'] as num?)?.toInt() ?? 0,
      hostRated: (data['hostRated'] as bool?) ?? false,
      hostRating: (data['hostRating'] as num?)?.toDouble(),
      hostReview: _asNullableString(data['hostReview']),
      hostLastCallAt: hostLastCallTs?.toDate(),
      serviceFollowupAt: followupTs?.toDate(),
      serviceCompletionStatus: _asString(
        data['serviceCompletionStatus'],
        fallback: 'none',
      ),
    );
  }
}

String _asString(dynamic value, {String fallback = ''}) {
  if (value == null) return fallback;
  final text = value.toString().trim();
  return text.isEmpty ? fallback : text;
}

String? _asNullableString(dynamic value) {
  if (value == null) return null;
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}
