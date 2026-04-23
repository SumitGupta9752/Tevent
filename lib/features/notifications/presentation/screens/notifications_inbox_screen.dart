import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../requests/presentation/screens/request_chat_from_notification_screen.dart';
import '../../data/app_notification.dart';
import '../providers/notification_providers.dart';

class NotificationsInboxScreen extends ConsumerWidget {
  const NotificationsInboxScreen({
    super.key,
    required this.userId,
    this.allowedTypes = const <String>{},
  });

  final String userId;
  final Set<String> allowedTypes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationsState = ref.watch(userNotificationsProvider(userId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          TextButton(
            onPressed: () async {
              final items = notificationsState.valueOrNull ??
                  const <AppNotification>[];
              final unreadVisibleItems = items
                  .where((item) =>
                      _isAllowedType(item.type, allowedTypes) && !item.read)
                  .toList();

              for (final item in unreadVisibleItems) {
                await ref.read(notificationRepositoryProvider).markAsRead(item.id);
              }
            },
            child: const Text('Mark all read'),
          ),
        ],
      ),
      body: notificationsState.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text('Failed to load notifications: $error'),
          ),
        ),
        data: (items) {
          final visibleItems = items
              .where((item) => _isAllowedType(item.type, allowedTypes))
              .toList();

          if (visibleItems.isEmpty) {
            return const Center(child: Text('No notifications yet.'));
          }

          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: visibleItems.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final item = visibleItems[index];
              return _NotificationTile(userId: userId, item: item);
            },
          );
        },
      ),
    );
  }
}

class _NotificationTile extends ConsumerWidget {
  const _NotificationTile({
    required this.userId,
    required this.item,
  });

  final String userId;
  final AppNotification item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final createdAtText = _formatDateTime(item.createdAt);

    return Card(
      color: item.read
          ? null
          : theme.colorScheme.primaryContainer.withValues(alpha: 0.4),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        leading: Stack(
          alignment: Alignment.topRight,
          children: [
            const CircleAvatar(child: Icon(Icons.notifications_outlined)),
            if (!item.read)
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
          ],
        ),
        title: Text(item.title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(item.message),
            const SizedBox(height: 6),
            Text(
              createdAtText,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
        onTap: () async {
          if (!item.read) {
            await ref
                .read(notificationRepositoryProvider)
                .markAsRead(item.id);
          }

          final requestId = item.requestId.trim();
          if (!context.mounted || requestId.isEmpty) return;

          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => RequestChatFromNotificationScreen(
                requestId: requestId,
                vendorDisplayName: null,
              ),
            ),
          );
        },
      ),
    );
  }
}

String _formatDateTime(DateTime? value) {
  if (value == null) return 'Just now';

  final mm = value.month.toString().padLeft(2, '0');
  final dd = value.day.toString().padLeft(2, '0');
  final hh = value.hour.toString().padLeft(2, '0');
  final min = value.minute.toString().padLeft(2, '0');
  return '${value.year}-$mm-$dd $hh:$min';
}

bool _isAllowedType(String type, Set<String> allowedTypes) {
  if (allowedTypes.isEmpty) return true;
  final normalized = type.trim().toLowerCase();
  if (normalized.isEmpty) return false;
  return allowedTypes.contains(normalized);
}
