import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/vendor_request.dart';
import '../providers/request_providers.dart';
import 'request_chat_screen.dart';

class IncomingRequestsDashboard extends ConsumerStatefulWidget {
  const IncomingRequestsDashboard({
    super.key,
    required this.vendorDisplayName,
  });

  final String vendorDisplayName;

  @override
  ConsumerState<IncomingRequestsDashboard> createState() =>
      _IncomingRequestsDashboardState();
}

class _IncomingRequestsDashboardState
    extends ConsumerState<IncomingRequestsDashboard> {
  String? _lastTopRequestId;

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<List<VendorRequest>>>(vendorRequestsProvider, (
      previous,
      next,
    ) {
      final newList = next.valueOrNull;
      if (newList == null || newList.isEmpty) return;

      final topId = newList.first.id;
      if (_lastTopRequestId != null && topId != _lastTopRequestId) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('New Event Request Received!')),
        );
      }
      _lastTopRequestId = topId;
    });

    final requestsState = ref.watch(vendorRequestsProvider);

    return requestsState.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stackTrace) => Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text('Failed to load requests: $error'),
        ),
      ),
      data: (requests) {
        if (requests.isEmpty) {
          return const Center(child: Text('No incoming requests yet.'));
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: requests.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final request = requests[index];
            return _RequestCard(
              request: request,
              vendorDisplayName: widget.vendorDisplayName,
            );
          },
        );
      },
    );
  }
}

class _RequestCard extends ConsumerStatefulWidget {
  const _RequestCard({
    required this.request,
    required this.vendorDisplayName,
  });

  final VendorRequest request;
  final String vendorDisplayName;

  @override
  ConsumerState<_RequestCard> createState() => _RequestCardState();
}

class _RequestCardState extends ConsumerState<_RequestCard> {
  bool _expiringUpdateTriggered = false;

  @override
  Widget build(BuildContext context) {
    final shouldTrackTimer = widget.request.status == 'pending';

    return StreamBuilder<int>(
      stream: shouldTrackTimer
          ? Stream<int>.periodic(const Duration(seconds: 1), (x) => x)
          : null,
      initialData: 0,
      builder: (context, _) {
        final now = DateTime.now();
        final remaining = widget.request.expiryTime.difference(now);
        final expired =
            widget.request.status == 'expired' ||
            (shouldTrackTimer && remaining.inSeconds <= 0);

        if (shouldTrackTimer &&
            expired &&
            !_expiringUpdateTriggered &&
            widget.request.status != 'expired') {
          _expiringUpdateTriggered = true;
          unawaited(
            ref.read(requestActionProvider.notifier).markExpiredIfNeeded(widget.request),
          );
        }

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.request.userName,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text('Location: ${widget.request.location}'),
                Text('Event Date: ${_formatDate(widget.request.eventDate)}'),
                const SizedBox(height: 8),
                if (shouldTrackTimer)
                  Row(
                    children: [
                      Icon(
                        Icons.timer_outlined,
                        size: 18,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(_countdownText(remaining, expired)),
                    ],
                  )
                else
                  Text(
                    'Response submitted',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _statusColor(widget.request.status).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _statusLabel(widget.request.status),
                    style: TextStyle(
                      color: _statusColor(widget.request.status),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonal(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => RequestChatScreen(
                            request: widget.request,
                            vendorDisplayName: widget.vendorDisplayName,
                          ),
                        ),
                      );
                    },
                    child: const Text('View'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

String _formatDate(DateTime? value) {
  if (value == null) return 'N/A';
  final mm = value.month.toString().padLeft(2, '0');
  final dd = value.day.toString().padLeft(2, '0');
  final hh = value.hour.toString().padLeft(2, '0');
  final min = value.minute.toString().padLeft(2, '0');
  return '${value.year}-$mm-$dd $hh:$min';
}

String _countdownText(Duration remaining, bool expired) {
  if (expired) return 'Expired';

  final hours = remaining.inHours;
  final minutes = remaining.inMinutes.remainder(60);
  final seconds = remaining.inSeconds.remainder(60);
  return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')} left';
}

String _statusLabel(String status) {
  switch (status) {
    case 'pending':
      return 'Pending';
    case 'available':
      return 'Available';
    case 'not_available':
      return 'Not Available';
    case 'completed':
      return 'Completed';
    case 'expired':
      return 'Expired';
    default:
      return 'Unknown';
  }
}

Color _statusColor(String status) {
  switch (status) {
    case 'pending':
      return const Color(0xFFF59E0B);
    case 'available':
      return const Color(0xFF16A34A);
    case 'not_available':
      return const Color(0xFFDC2626);
    case 'completed':
      return const Color(0xFF0F766E);
    case 'expired':
      return const Color(0xFF6B7280);
    default:
      return const Color(0xFF6B7280);
  }
}
