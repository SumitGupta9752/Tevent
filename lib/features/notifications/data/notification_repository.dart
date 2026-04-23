import 'package:cloud_firestore/cloud_firestore.dart';

import 'app_notification.dart';

class NotificationRepository {
  NotificationRepository(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _notificationsRef =>
      _firestore.collection('notifications');

  Stream<List<AppNotification>> watchUserNotifications(String userId) {
    final normalizedUserId = userId.trim();
    if (normalizedUserId.isEmpty) {
      return Stream.value(const <AppNotification>[]);
    }

    return _notificationsRef
        .where('userId', isEqualTo: normalizedUserId)
        .snapshots()
        .map((snapshot) {
      final items = snapshot.docs.map(AppNotification.fromDoc).toList();
      items.sort((a, b) {
        final aMs = a.createdAt?.millisecondsSinceEpoch ?? 0;
        final bMs = b.createdAt?.millisecondsSinceEpoch ?? 0;
        return bMs.compareTo(aMs);
      });
      return items;
    });
  }

  Stream<int> watchUnreadCount(String userId) {
    return watchUserNotifications(userId)
        .map((items) => items.where((item) => !item.read).length);
  }

  Future<void> markAsRead(String notificationId) async {
    final id = notificationId.trim();
    if (id.isEmpty) return;

    await _notificationsRef.doc(id).set({
      'read': true,
      'readAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> markAllAsRead(String userId) async {
    final normalizedUserId = userId.trim();
    if (normalizedUserId.isEmpty) return;

    final unreadSnapshot = await _notificationsRef
        .where('userId', isEqualTo: normalizedUserId)
        .where('read', isEqualTo: false)
        .get();

    if (unreadSnapshot.docs.isEmpty) return;

    final batch = _firestore.batch();
    for (final doc in unreadSnapshot.docs) {
      batch.set(doc.reference, {
        'read': true,
        'readAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
    await batch.commit();
  }
}
