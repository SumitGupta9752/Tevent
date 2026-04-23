import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/app_notification.dart';
import '../providers/notification_providers.dart';
import '../screens/notifications_inbox_screen.dart';

class NotificationBellButton extends ConsumerWidget {
  const NotificationBellButton({
    super.key,
    required this.userId,
    this.allowedTypes = const <String>{},
  });

  final String userId;
  final Set<String> allowedTypes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsState = ref.watch(userNotificationsProvider(userId));
    final allItems = notificationsState.valueOrNull ?? const <AppNotification>[];
    final unreadCount = allItems
        .where((item) => _isAllowedType(item.type, allowedTypes) && !item.read)
        .length;

    return IconButton(
      tooltip: 'Notifications',
      onPressed: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => NotificationsInboxScreen(
              userId: userId,
              allowedTypes: allowedTypes,
            ),
          ),
        );
      },
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Icons.notifications_none),
          if (unreadCount > 0)
            Positioned(
              right: -8,
              top: -6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(999),
                ),
                constraints: const BoxConstraints(minWidth: 16, minHeight: 14),
                child: Text(
                  unreadCount > 99 ? '99+' : '$unreadCount',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

bool _isAllowedType(String type, Set<String> allowedTypes) {
  if (allowedTypes.isEmpty) return true;
  final normalized = type.trim().toLowerCase();
  if (normalized.isEmpty) return false;
  return allowedTypes.contains(normalized);
}
