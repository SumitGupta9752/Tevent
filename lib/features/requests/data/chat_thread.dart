import 'package:cloud_firestore/cloud_firestore.dart';

class ChatThread {
  ChatThread({
    required this.id,
    required this.requestId,
    required this.participants,
    required this.lastMessage,
    required this.updatedAt,
  });

  final String id;
  final String requestId;
  final List<String> participants;
  final String lastMessage;
  final DateTime updatedAt;

  factory ChatThread.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final ts = data['updatedAt'] as Timestamp?;

    return ChatThread(
      id: doc.id,
      requestId: (data['requestId'] as String?) ?? '',
      participants:
          (data['participants'] as List<dynamic>? ?? const <dynamic>[])
              .map((e) => e.toString())
              .toList(),
      lastMessage: (data['lastMessage'] as String?) ?? '',
      updatedAt: ts?.toDate() ?? DateTime.now(),
    );
  }
}
