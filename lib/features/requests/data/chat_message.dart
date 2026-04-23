import 'package:cloud_firestore/cloud_firestore.dart';

class ChatMessage {
  ChatMessage({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.message,
    required this.type,
    required this.createdAt,
  });

  final String id;
  final String chatId;
  final String senderId;
  final String message;
  final String type;
  final DateTime createdAt;

  bool get isSystem => type == 'system';

  factory ChatMessage.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final ts = data['createdAt'] as Timestamp?;

    return ChatMessage(
      id: doc.id,
      chatId: (data['chatId'] as String?) ?? '',
      senderId: (data['senderId'] as String?) ?? '',
      message: (data['message'] as String?) ?? '',
      type: (data['type'] as String?) ?? 'text',
      createdAt: ts?.toDate() ?? DateTime.now(),
    );
  }
}
