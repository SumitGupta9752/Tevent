import 'package:cloud_firestore/cloud_firestore.dart';

class AppNotification {
  AppNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.message,
    required this.type,
    required this.requestId,
    required this.fromUserId,
    required this.read,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String title;
  final String message;
  final String type;
  final String requestId;
  final String fromUserId;
  final bool read;
  final DateTime? createdAt;

  factory AppNotification.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();

    return AppNotification(
      id: doc.id,
      userId: _asString(data['userId']),
      title: _asString(data['title'], fallback: 'Tevent'),
      message: _asString(data['message']),
      type: _asString(data['type']),
      requestId: _asString(data['requestId']),
      fromUserId: _asString(data['fromUserId']),
      read: (data['read'] as bool?) ?? false,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

String _asString(dynamic value, {String fallback = ''}) {
  if (value == null) return fallback;
  final text = value.toString().trim();
  return text.isEmpty ? fallback : text;
}
