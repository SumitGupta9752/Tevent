import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../shared/providers/user_location_provider.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/vendor_profile.dart';
import '../providers/hoster_providers.dart';
import 'my_requests_screen.dart';

class RequestCreationScreen extends ConsumerStatefulWidget {
  const RequestCreationScreen({
    super.key,
    required this.vendor,
    required this.userName,
  });

  final VendorProfile vendor;
  final String userName;

  @override
  ConsumerState<RequestCreationScreen> createState() =>
      _RequestCreationScreenState();
}

class _RequestCreationScreenState extends ConsumerState<RequestCreationScreen> {
  DateTime? _selectedDate;
  late final TextEditingController _locationController;
  bool _seededLocationFromProfile = false;

  @override
  void initState() {
    super.initState();
    _locationController = TextEditingController(text: widget.vendor.location);
  }

  @override
  void dispose() {
    _locationController.dispose();
    super.dispose();
  }

  String _buildMessage() {
    final eventDate = _selectedDate == null
        ? '[Selected Date]'
        : _formatDate(_selectedDate!);
    final location = _locationController.text.trim().isEmpty
        ? '[Location]'
        : _locationController.text.trim();

    return 'Hi ${widget.vendor.businessName}, I am ${widget.userName}.\n'
        'For my event on $eventDate in $location,\n'
        'could you confirm availability and share quotation?';
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: DateTime(now.year + 2),
    );
    if (picked == null) return;

    setState(() => _selectedDate = picked);
  }

  Future<void> _submit() async {
    if (_selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.t('requests.selectDate'))),
      );
      return;
    }

    final location = _locationController.text.trim();
    if (location.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.t('requests.enterLocation'))),
      );
      return;
    }

    final message = _buildMessage();

    try {
      final authUser = ref.read(authStateProvider).valueOrNull;
      if (authUser != null && widget.vendor.isOwnedBy(authUser.uid)) {
        throw Exception('You cannot send request to your own profile.');
      }

      if (authUser != null) {
        await ref
            .read(userLocationServiceProvider)
            .setSelectedAddress(authUser.uid, location);
      }

      await ref
          .read(requestCreationProvider.notifier)
          .sendRequest(
            vendorDocId: widget.vendor.id,
            vendorUserId: widget.vendor.userId,
            vendorRole: widget.vendor.role,
            location: location,
            eventDate: _selectedDate!,
            message: message,
          );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.t('requests.sentSuccess'))),
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const MyRequestsScreen()),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = ref.watch(requestCreationProvider).isLoading;
    final authUser = ref.watch(authStateProvider).valueOrNull;
    final userLocation = authUser == null
        ? const AsyncData(UserLocationData.empty)
        : ref.watch(userLocationProvider(authUser.uid));
    final selectedAddress = userLocation.maybeWhen(
      data: (data) => data.selectedAddress.trim(),
      orElse: () => '',
    );

    if (!_seededLocationFromProfile && selectedAddress.isNotEmpty) {
      _seededLocationFromProfile = true;
      _locationController.text = selectedAddress;
    }

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.t('requests.checkAvailability'))),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(_buildMessage()),
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: isLoading ? null : _pickDate,
              icon: const Icon(Icons.calendar_today),
              label: Text(
                _selectedDate == null
                    ? 'Select Event Date'
                    : 'Date: ${_formatDate(_selectedDate!)}',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _locationController,
              enabled: !isLoading,
              decoration: InputDecoration(
                labelText: context.l10n.t('requests.location'),
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const Spacer(),
            FilledButton(
              onPressed: isLoading ? null : _submit,
              child: Text(context.l10n.t('requests.sendRequest')),
            ),
            if (isLoading)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }
}

String _formatDate(DateTime value) {
  final mm = value.month.toString().padLeft(2, '0');
  final dd = value.day.toString().padLeft(2, '0');
  return '${value.year}-$mm-$dd';
}
