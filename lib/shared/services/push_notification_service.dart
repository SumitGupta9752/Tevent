import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../features/requests/presentation/screens/request_chat_from_notification_screen.dart';

const AndroidNotificationChannel _androidChannel = AndroidNotificationChannel(
  'tevent_alerts',
  'Tevent Alerts',
  description: 'Request and response alerts from Tevent',
  importance: Importance.high,
  playSound: true,
);

final FlutterLocalNotificationsPlugin _localNotifications =
    FlutterLocalNotificationsPlugin();

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
}

@pragma('vm:entry-point')
void onNotificationTapBackground(NotificationResponse response) {
  PushNotificationService.handleNotificationTapPayload(response.payload);
}

class PushNotificationService {
  PushNotificationService._();

  static bool _initialized = false;
  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _notificationSubscription;
  static final Set<String> _seenNotificationIds = <String>{};
  static final Set<String> _shownNotificationIds = <String>{};
  static String _activeNotificationUserId = '';
  static bool _notificationStreamPrimed = false;
  static GlobalKey<NavigatorState>? _navigatorKey;
  static Map<String, String>? _pendingTapPayload;

  static void attachNavigatorKey(GlobalKey<NavigatorState> navigatorKey) {
    _navigatorKey = navigatorKey;
    _schedulePendingTapNavigationRetry();
  }

  static Future<void> initialize() async {
    if (_initialized) return;

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_androidChannel);

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);
    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (response) {
        handleNotificationTapPayload(response.payload);
      },
      onDidReceiveBackgroundNotificationResponse: onNotificationTapBackground,
    );

    final messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    await messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    FirebaseMessaging.onMessage.listen((message) {
      _showForegroundNotification(message);
    });

    FirebaseMessaging.onMessageOpenedApp.listen(_handleRemoteMessageTap);

    final initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) {
      _handleRemoteMessageTap(initialMessage);
    }

    _initialized = true;
  }

  static void handleNotificationTapPayload(String? payload) {
    final parsed = _parsePayloadString(payload);
    if (parsed == null || parsed.isEmpty) return;

    if (!_tryOpenRequestChat(parsed)) {
      _pendingTapPayload = parsed;
      _schedulePendingTapNavigationRetry();
    }
  }

  static Future<void> registerCurrentUserToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final messaging = FirebaseMessaging.instance;
    final token = await messaging.getToken();
    if (token != null && token.trim().isNotEmpty) {
      await _saveToken(user.uid, token.trim());
    }

    FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
      if (newToken.trim().isEmpty) return;
      await _saveToken(user.uid, newToken.trim());
    });
  }

  static void startInAppNotificationListener(String userId) {
    final normalizedUserId = userId.trim();
    if (normalizedUserId.isEmpty) return;

    if (_activeNotificationUserId == normalizedUserId &&
        _notificationSubscription != null) {
      return;
    }

    unawaited(stopInAppNotificationListener());

    _activeNotificationUserId = normalizedUserId;
    _notificationStreamPrimed = false;
    _seenNotificationIds.clear();

    _notificationSubscription = FirebaseFirestore.instance
        .collection('notifications')
        .where('userId', isEqualTo: normalizedUserId)
        .snapshots()
        .listen((snapshot) async {
          if (!_notificationStreamPrimed) {
            for (final doc in snapshot.docs) {
              _seenNotificationIds.add(doc.id);
            }
            _notificationStreamPrimed = true;
            return;
          }

          for (final change in snapshot.docChanges) {
            if (change.type != DocumentChangeType.added) continue;

            final doc = change.doc;
            if (_seenNotificationIds.contains(doc.id)) continue;
            _seenNotificationIds.add(doc.id);

            final data = doc.data() ?? <String, dynamic>{};
            final title = (data['title'] as String?)?.trim() ?? 'Tevent';
            final body = (data['message'] as String?)?.trim() ??
                'You have a new notification.';
            final payloadMap = <String, String>{
              'notificationId': doc.id,
              'requestId': (data['requestId'] as String?)?.trim() ?? '',
              'type': (data['type'] as String?)?.trim() ?? '',
              'title': title,
              'vendorDisplayName':
                  (data['vendorName'] as String?)?.trim() ?? title,
            };

            await _showLocalNotification(
              notificationId: doc.id.hashCode,
              title: title,
              body: body,
              payload: payloadMap,
            );

            _shownNotificationIds.add(doc.id);

            unawaited(
              doc.reference.set({
                'deliveredAt': FieldValue.serverTimestamp(),
              }, SetOptions(merge: true)),
            );
          }
        });
  }

  static Future<void> stopInAppNotificationListener() async {
    await _notificationSubscription?.cancel();
    _notificationSubscription = null;
    _activeNotificationUserId = '';
    _notificationStreamPrimed = false;
    _seenNotificationIds.clear();
  }

  static void _handleRemoteMessageTap(RemoteMessage message) {
    final payload = _payloadFromRemoteMessage(message);
    if (payload.isEmpty) return;

    if (!_tryOpenRequestChat(payload)) {
      _pendingTapPayload = payload;
      _schedulePendingTapNavigationRetry();
    }
  }

  static Future<void> _saveToken(String userId, String token) async {
    await FirebaseFirestore.instance.collection('users').doc(userId).set({
      'fcmTokens': FieldValue.arrayUnion(<String>[token]),
      'lastTokenAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> _showForegroundNotification(RemoteMessage message) async {
    final notification = message.notification;
    final title = notification?.title ?? 'Tevent';
    final body = notification?.body ?? 'You have a new notification.';
    final payload = _payloadFromRemoteMessage(message);
    final notificationId = payload['notificationId']?.trim() ?? '';

    if (notificationId.isNotEmpty && _shownNotificationIds.contains(notificationId)) {
      return;
    }

    if (notificationId.isNotEmpty) {
      _shownNotificationIds.add(notificationId);
    }

    await _showLocalNotification(
      notificationId: message.hashCode,
      title: title,
      body: body,
      payload: payload,
    );
  }

  static Future<void> _showLocalNotification({
    required int notificationId,
    required String title,
    required String body,
    Map<String, String> payload = const <String, String>{},
  }) async {
    await _localNotifications.show(
      notificationId,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _androidChannel.id,
          _androidChannel.name,
          channelDescription: _androidChannel.description,
          importance: Importance.high,
          priority: Priority.high,
          playSound: true,
        ),
      ),
      payload: payload.isEmpty ? null : jsonEncode(payload),
    );
  }

  static Map<String, String>? _parsePayloadString(String? payload) {
    final text = payload?.trim() ?? '';
    if (text.isEmpty) return null;

    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map) return null;
      return decoded.map((key, value) {
        return MapEntry(key.toString(), value?.toString() ?? '');
      });
    } catch (_) {
      return null;
    }
  }

  static Map<String, String> _payloadFromRemoteMessage(RemoteMessage message) {
    final data = message.data;
    return <String, String>{
      'notificationId': (data['notificationId'] ?? '').toString().trim(),
      'requestId': (data['requestId'] ?? '').toString().trim(),
      'type': (data['type'] ?? '').toString().trim(),
      'title': (data['title'] ?? message.notification?.title ?? 'Tevent')
          .toString()
          .trim(),
      'vendorDisplayName':
          (data['vendorDisplayName'] ?? data['title'] ?? 'Tevent')
              .toString()
              .trim(),
    };
  }

  static bool _tryOpenRequestChat(Map<String, String> payload) {
    final navigator = _navigatorKey?.currentState;
    if (navigator == null) return false;

    final requestId = (payload['requestId'] ?? '').trim();
    if (requestId.isEmpty) return false;

    final vendorDisplayName =
        (payload['vendorDisplayName'] ?? payload['title'] ?? 'Tevent')
            .trim();

    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => RequestChatFromNotificationScreen(
          requestId: requestId,
          vendorDisplayName: vendorDisplayName.isEmpty
              ? 'Tevent'
              : vendorDisplayName,
        ),
      ),
    );

    return true;
  }

  static void _flushPendingTapNavigation() {
    final pending = _pendingTapPayload;
    if (pending == null) return;

    if (_tryOpenRequestChat(pending)) {
      _pendingTapPayload = null;
    }
  }

  static void _schedulePendingTapNavigationRetry() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _flushPendingTapNavigation();
    });
  }
}
