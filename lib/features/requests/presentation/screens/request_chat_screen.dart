import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../hoster/data/vendor_profile.dart';
import '../../../hoster/presentation/screens/request_creation_screen.dart';
import '../../data/vendor_request.dart';
import '../providers/request_providers.dart';

class RequestChatScreen extends ConsumerStatefulWidget {
  const RequestChatScreen({
    super.key,
    required this.request,
    required this.vendorDisplayName,
  });

  final VendorRequest request;
  final String vendorDisplayName;

  @override
  ConsumerState<RequestChatScreen> createState() => _RequestChatScreenState();
}

class _RequestChatScreenState extends ConsumerState<RequestChatScreen> {
  Future<bool> _openRatingDialog(VendorRequest request) async {
    double selectedRating = 5;
    String reviewText = '';
    final messenger = ScaffoldMessenger.maybeOf(context);

    final value = await showDialog<(double, String)>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(context.l10n.t('requests.rateVendor')),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(widget.vendorDisplayName),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    children: List.generate(5, (index) {
                      final starValue = index + 1;
                      return IconButton(
                        onPressed: () {
                          setDialogState(() {
                            selectedRating = starValue.toDouble();
                          });
                        },
                        icon: Icon(
                          selectedRating >= starValue
                              ? Icons.star
                              : Icons.star_border,
                          color: Colors.amber,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    minLines: 2,
                    maxLines: 4,
                    onChanged: (value) => reviewText = value.trim(),
                    decoration: InputDecoration(
                      labelText: context.l10n.t('requests.reviewOptional'),
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(context.l10n.t('common.cancel')),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(
                    dialogContext,
                  ).pop((selectedRating, reviewText)),
                  child: Text(context.l10n.t('requests.submit')),
                ),
              ],
            );
          },
        );
      },
    );

    if (value == null) return false;

    await ref
        .read(requestActionProvider.notifier)
        .submitHostRating(request: request, rating: value.$1, review: value.$2);

    if (!mounted) return false;
    messenger?.showSnackBar(
      SnackBar(content: Text(context.l10n.t('requests.ratingThanks'))),
    );
    return true;
  }

  Future<void> _callNow({
    required String phone,
    required bool isHoster,
    required String currentUserId,
    required VendorRequest request,
    required bool promptAfterCall,
  }) async {
    final messenger = ScaffoldMessenger.maybeOf(context);

    if (phone.trim().isEmpty) {
      if (!mounted) return;
      messenger?.showSnackBar(
        SnackBar(content: Text(context.l10n.t('requests.phoneUnavailable'))),
      );
      return;
    }

    if (isHoster) {
      try {
        await ref
            .read(requestActionProvider.notifier)
            .registerHostCall(hosterId: currentUserId, requestId: request.id);
      } catch (error) {
        if (!mounted) return;
        messenger?.showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
        return;
      }
    }

    final uri = Uri(scheme: 'tel', path: phone);
    await launchUrl(uri, mode: LaunchMode.externalApplication);

    if (!mounted) return;
    if (promptAfterCall) {
      await _openRatingDialog(request);
    }
  }

  Future<void> _respondAvailable(VendorRequest request) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await ref.read(requestActionProvider.notifier).respondAvailable(request);
      if (!mounted) return;
      messenger?.showSnackBar(
        const SnackBar(content: Text('Request marked as available.')),
      );
    } catch (error) {
      if (!mounted) return;
      messenger?.showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  Future<void> _respondNotAvailable(VendorRequest request) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await ref
          .read(requestActionProvider.notifier)
          .respondNotAvailable(request);
      if (!mounted) return;
      messenger?.showSnackBar(
        const SnackBar(content: Text('Request marked as not available.')),
      );
    } catch (error) {
      if (!mounted) return;
      messenger?.showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  Future<void> _submitServiceCompletion(
    VendorRequest request, {
    required bool completed,
  }) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await ref
          .read(requestActionProvider.notifier)
          .submitServiceCompletion(request: request, completed: completed);
      if (!mounted) return;
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            completed
                ? 'Service marked as completed. You can request again now.'
                : 'Service marked as not completed. Call logs are reset.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      messenger?.showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  Future<void> _openSimilarRequestForm(VendorRequest request) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final vendorDocId = request.vendorDocId.trim();
      DocumentSnapshot<Map<String, dynamic>>? vendorDoc;

      if (vendorDocId.isNotEmpty) {
        final byDocId = await FirebaseFirestore.instance
            .collection('vendors')
            .doc(vendorDocId)
            .get();
        if (byDocId.exists) {
          vendorDoc = byDocId;
        }
      }

      if (vendorDoc == null) {
        final byUserId = await FirebaseFirestore.instance
            .collection('vendors')
            .where('userId', isEqualTo: request.vendorId)
            .limit(1)
            .get();
        if (byUserId.docs.isNotEmpty) {
          vendorDoc = byUserId.docs.first;
        }
      }

      if (vendorDoc == null || !vendorDoc.exists) {
        throw Exception(
          'Vendor profile not found. Open vendor list and try again.',
        );
      }

      final vendor = VendorProfile.fromDoc(vendorDoc);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              RequestCreationScreen(vendor: vendor, userName: request.userName),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      messenger?.showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final user = ref.watch(authStateProvider).valueOrNull;
    final currentUserId = user?.uid ?? '';

    final liveRequestState = ref.watch(requestByIdProvider(widget.request.id));
    final requestDeleted =
        liveRequestState.hasValue && liveRequestState.valueOrNull == null;
    final hasLiveRequest = liveRequestState.valueOrNull != null;
    final liveRequest = liveRequestState.valueOrNull ?? widget.request;

    if (requestDeleted) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.vendorDisplayName)),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 40,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'This request was marked Not Available and removed.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: Text(context.l10n.t('requests.back')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final isActionLoading = ref.watch(requestActionProvider).isLoading;

    final isExpired = liveRequest.isExpired;
    final isVendor = currentUserId == liveRequest.vendorId;
    final isHoster = currentUserId == liveRequest.userId;
    final isAvailable = liveRequest.status == 'available';
    final isNotAvailable = liveRequest.status == 'not_available';
    final isRateEligibleStatus = isAvailable || isNotAvailable;
    final hostCallLimit = ref.watch(hostCallLimitProvider);
    final usedCalls = liveRequest.hostCallCount.clamp(0, hostCallLimit);
    final hasCallsLeft = usedCalls < hostCallLimit;
    final remainingCalls = (hostCallLimit - usedCalls).clamp(0, hostCallLimit);
    final serviceFollowupAt = liveRequest.serviceFollowupAt;
    final isPendingFollowup =
        liveRequest.serviceCompletionStatus == 'pending_followup';
    final isFollowupDue =
        isHoster &&
        isPendingFollowup &&
        serviceFollowupAt != null &&
        !DateTime.now().isBefore(serviceFollowupAt);
    final isFollowupWaiting =
        isHoster &&
        isPendingFollowup &&
        serviceFollowupAt != null &&
        DateTime.now().isBefore(serviceFollowupAt);
    final hasCompletionResult =
        isHoster &&
        (liveRequest.serviceCompletionStatus == 'completed' ||
            liveRequest.serviceCompletionStatus == 'not_completed');
    final canRate =
        hasLiveRequest &&
        isHoster &&
        isRateEligibleStatus &&
        !liveRequest.hostRated;
    final canRespond =
        isVendor && liveRequest.status == 'pending' && !isExpired;
    final callNumber = isHoster
        ? liveRequest.vendorPhone
        : liveRequest.hostPhone;
    final callLabel = isHoster ? 'Call Vendor' : 'Call Hoster';
    final phoneHiddenLabel = isHoster
        ? 'Vendor phone is hidden until availability.'
        : 'Hoster phone is hidden until you mark request as available.';
    final isActionBusy = ref.watch(requestActionProvider).isLoading;
    final statusText = _statusLabel(liveRequest.status);
    final statusColor = _statusColor(liveRequest.status);
    final senderRole = _requestSenderRoleLabel(liveRequest);
    final senderName = _requestSenderName(liveRequest);
    final roleBadge = 'From $senderRole';

    return Scaffold(
      appBar: AppBar(title: Text(widget.vendorDisplayName)),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colorScheme.surface,
              colorScheme.surface.withValues(alpha: 0.92),
            ],
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: colorScheme.primary.withValues(
                                  alpha: 0.12,
                                ),
                                child: Icon(
                                  Icons.request_quote_outlined,
                                  color: colorScheme.primary,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      widget.vendorDisplayName,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      roleBadge,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: statusColor.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  statusText,
                                  style: TextStyle(
                                    color: statusColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _detailRow(
                            context,
                            icon: Icons.person_outline,
                            label: 'Sender',
                            value: '$senderName ($senderRole)',
                          ),
                          _detailRow(
                            context,
                            icon: Icons.event_outlined,
                            label: context.l10n.t('requests.eventDate'),
                            value: _formatDate(liveRequest.eventDate),
                          ),
                          _detailRow(
                            context,
                            icon: Icons.location_on_outlined,
                            label: context.l10n.t('requests.location'),
                            value: liveRequest.location,
                          ),
                          _detailRow(
                            context,
                            icon: Icons.schedule_outlined,
                            label: 'Created',
                            value: _formatDate(liveRequest.createdAt),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Request Message',
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Sent by Hoster',
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHighest.withValues(
                                alpha: 0.5,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              liveRequest.message,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (liveRequest.responseMessage != null &&
                      liveRequest.responseMessage!.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Response Message',
                              style: theme.textTheme.titleSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Sent by ${_providerRoleLabel(liveRequest.vendorRole)}',
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: colorScheme.primary.withValues(
                                  alpha: 0.08,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(liveRequest.responseMessage!),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              decoration: BoxDecoration(
                color: colorScheme.surface,
                border: Border(
                  top: BorderSide(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if ((isHoster || isVendor) && isAvailable)
                    FilledButton.icon(
                      onPressed:
                          isActionBusy ||
                              (isHoster && (!hasCallsLeft || isFollowupDue))
                          ? null
                          : () => _callNow(
                              phone: callNumber,
                              isHoster: isHoster,
                              currentUserId: currentUserId,
                              request: liveRequest,
                              promptAfterCall:
                                  isHoster &&
                                  !liveRequest.hostRated &&
                                  liveRequest.hostCallCount == 0,
                            ),
                      icon: const Icon(Icons.call_outlined),
                      label: Text(callLabel),
                    )
                  else if (isHoster || isVendor)
                    Text(phoneHiddenLabel, style: theme.textTheme.bodySmall),
                  if (isHoster) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest.withValues(
                          alpha: 0.55,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        isFollowupDue
                            ? '3 days are completed. Please confirm service completion below to reset call logs.'
                            : isFollowupWaiting
                            ? 'Call logs reset unlocks on ${_formatDateTime(serviceFollowupAt)} after completion check.'
                            : hasCallsLeft
                            ? 'Call cycle usage: $usedCalls/$hostCallLimit. Remaining: $remainingCalls'
                            : 'Call cycle usage: $usedCalls/$hostCallLimit. Limit reached.',
                      ),
                    ),
                  ],
                  if (isFollowupDue) ...[
                    const SizedBox(height: 8),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Is your service completed?',
                              style: theme.textTheme.titleSmall,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Choose one option to clear call logs and continue with the next step.',
                              style: theme.textTheme.bodySmall,
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton(
                                    onPressed: isActionBusy
                                        ? null
                                        : () => _submitServiceCompletion(
                                            liveRequest,
                                            completed: true,
                                          ),
                                    child: const Text('Completed'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: isActionBusy
                                        ? null
                                        : () => _submitServiceCompletion(
                                            liveRequest,
                                            completed: false,
                                          ),
                                    child: const Text('Not Completed'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (hasCompletionResult) ...[
                    const SizedBox(height: 8),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              liveRequest.serviceCompletionStatus == 'completed'
                                  ? 'Service completed. You can request this vendor again.'
                                  : 'Service not completed. You can request a similar service again.',
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 10),
                            FilledButton.icon(
                              onPressed: isActionBusy
                                  ? null
                                  : () => _openSimilarRequestForm(liveRequest),
                              icon: const Icon(Icons.refresh_outlined),
                              label: const Text(
                                'Request Similar Service Again',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (isHoster && canRate) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: isActionBusy
                          ? null
                          : () => _openRatingDialog(liveRequest),
                      icon: const Icon(Icons.star_outline),
                      label: Text(context.l10n.t('requests.rateVendor')),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'You can submit rating only one time for this request.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  if (canRespond) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: isActionLoading
                                ? null
                                : () => _respondAvailable(liveRequest),
                            child: Text(context.l10n.t('requests.available')),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: isActionLoading
                                ? null
                                : () => _respondNotAvailable(liveRequest),
                            child: Text(
                              context.l10n.t('requests.notAvailable'),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    'Chat is disabled. Only predefined request updates are shown.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          SizedBox(
            width: 88,
            child: Text(
              '$label:',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

String _formatDate(DateTime? value) {
  if (value == null) return 'N/A';
  final mm = value.month.toString().padLeft(2, '0');
  final dd = value.day.toString().padLeft(2, '0');
  return '${value.year}-$mm-$dd';
}

String _formatDateTime(DateTime value) {
  final mm = value.month.toString().padLeft(2, '0');
  final dd = value.day.toString().padLeft(2, '0');
  final hh = value.hour.toString().padLeft(2, '0');
  final min = value.minute.toString().padLeft(2, '0');
  return '${value.year}-$mm-$dd $hh:$min';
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

String _requestSenderRoleLabel(VendorRequest request) {
  final status = request.status.trim().toLowerCase();
  final isProviderResponse = status == 'available' || status == 'not_available';
  if (isProviderResponse) {
    return _providerRoleLabel(request.vendorRole);
  }
  return 'Hoster';
}

String _requestSenderName(VendorRequest request) {
  final senderRole = _requestSenderRoleLabel(request);
  if (senderRole == 'Hoster') {
    final hosterName = request.userName.trim();
    return hosterName.isNotEmpty ? hosterName : 'Hoster';
  }

  final providerName = request.vendorName.trim();
  return providerName.isNotEmpty ? providerName : senderRole;
}

String _providerRoleLabel(String rawRole) {
  final normalized = rawRole.trim().toLowerCase();
  if (normalized == 'planner' ||
      normalized == 'eventplanner' ||
      normalized == 'event planner') {
    return 'Planner';
  }
  if (normalized == 'vendor') return 'Vendor';
  if (normalized == 'hoster' ||
      normalized == 'host' ||
      normalized == 'eventhoster' ||
      normalized == 'event hoster' ||
      normalized == 'event host') {
    return 'Hoster';
  }
  return 'Vendor';
}

Color _statusColor(String status) {
  switch (status) {
    case 'pending':
      return Colors.orange;
    case 'available':
      return Colors.green;
    case 'not_available':
      return Colors.red;
    case 'completed':
      return Colors.teal;
    case 'expired':
      return Colors.grey;
    default:
      return Colors.blueGrey;
  }
}
