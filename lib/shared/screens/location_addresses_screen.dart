import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/user_location_provider.dart';

class LocationAddressesScreen extends ConsumerStatefulWidget {
  const LocationAddressesScreen({
    super.key,
    required this.userId,
  });

  final String userId;

  @override
  ConsumerState<LocationAddressesScreen> createState() =>
      _LocationAddressesScreenState();
}

class _LocationAddressesScreenState
    extends ConsumerState<LocationAddressesScreen> {
  bool _isSaving = false;

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
    );
  }

  void _showSuccess(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _runAction(
    Future<void> Function() action, {
    String? successMessage,
  }) async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      await action();
      if (successMessage != null) {
        _showSuccess(successMessage);
      }
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final locationState = ref.watch(userLocationProvider(widget.userId));
    final service = ref.read(userLocationServiceProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Manage Locations')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isSaving
            ? null
            : () async {
                final value = await _showAddressFormDialog(
                  context,
                  title: 'Add address',
                );
                if (value == null) return;

                await _runAction(
                  () => service.addAddress(widget.userId, value.formatted),
                  successMessage: 'Address saved.',
                );
              },
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Add'),
      ),
      body: locationState.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('Failed to load addresses: $error')),
        data: (location) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              FilledButton.icon(
                onPressed: _isSaving
                    ? null
                    : () async {
                        await _runAction(
                          () => service.fetchAndSaveCurrentAddress(widget.userId),
                          successMessage: 'Current location updated.',
                        );
                      },
                icon: const Icon(Icons.my_location),
                label: const Text('Use current location'),
              ),
              const SizedBox(height: 14),
              if (location.savedAddresses.isEmpty)
                const Text('No saved addresses yet. Add one or use current location.'),
              for (final address in location.savedAddresses) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      children: [
                        Checkbox(
                          value: location.selectedAddress == address,
                          onChanged: _isSaving
                              ? null
                              : (checked) async {
                                  if (checked != true) return;
                                  await _runAction(
                                    () => service.setSelectedAddress(
                                      widget.userId,
                                      address,
                                    ),
                                    successMessage: 'Selected location updated.',
                                  );
                                },
                        ),
                        Expanded(
                          child: Text(
                            address,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Edit',
                          onPressed: _isSaving
                              ? null
                              : () async {
                                  final value = await _showAddressFormDialog(
                                    context,
                                    title: 'Edit address',
                                    initialValue: _AddressFormValue.fromAddressText(
                                      address,
                                    ),
                                  );
                                  if (value == null) return;

                                  await _runAction(
                                    () => service.updateAddress(
                                      widget.userId,
                                      address,
                                      value.formatted,
                                    ),
                                    successMessage: 'Address updated.',
                                  );
                                },
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          tooltip: 'Delete',
                          onPressed: _isSaving
                              ? null
                              : () async {
                                  await _runAction(
                                    () => service.deleteAddress(widget.userId, address),
                                    successMessage: 'Address deleted.',
                                  );
                                },
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<_AddressFormValue?> _showAddressFormDialog(
    BuildContext context, {
    required String title,
    _AddressFormValue? initialValue,
  }) async {
    final result = await showDialog<_AddressFormValue>(
      context: context,
      builder: (dialogContext) {
        return _AddressFormDialog(
          title: Text(title),
          initialValue: initialValue ?? const _AddressFormValue(),
        );
      },
    );
    return result;
  }
}

class _AddressFormDialog extends StatefulWidget {
  const _AddressFormDialog({
    required this.title,
    required this.initialValue,
  });

  final Widget title;
  final _AddressFormValue initialValue;

  @override
  State<_AddressFormDialog> createState() => _AddressFormDialogState();
}

class _AddressFormDialogState extends State<_AddressFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _streetController;
  late final TextEditingController _areaController;
  late final TextEditingController _cityController;
  late final TextEditingController _stateController;
  late final TextEditingController _pincodeController;
  late final TextEditingController _countryController;

  @override
  void initState() {
    super.initState();
    _streetController = TextEditingController(text: widget.initialValue.street);
    _areaController = TextEditingController(text: widget.initialValue.area);
    _cityController = TextEditingController(text: widget.initialValue.city);
    _stateController = TextEditingController(text: widget.initialValue.state);
    _pincodeController = TextEditingController(text: widget.initialValue.pincode);
    _countryController = TextEditingController(text: widget.initialValue.country);
  }

  @override
  void dispose() {
    _streetController.dispose();
    _areaController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _pincodeController.dispose();
    _countryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: widget.title,
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _streetController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Street / House'),
                  validator: (value) {
                    final text = (value ?? '').trim();
                    if (text.isEmpty) return 'Street is required';
                    if (text.length < 3) return 'Enter a valid street';
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _areaController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Area / Landmark (optional)',
                  ),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _cityController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'City'),
                  validator: (value) {
                    if ((value ?? '').trim().isEmpty) return 'City is required';
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _stateController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'State'),
                  validator: (value) {
                    if ((value ?? '').trim().isEmpty) return 'State is required';
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _pincodeController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Pincode'),
                  validator: (value) {
                    final text = (value ?? '').trim();
                    if (text.isEmpty) return 'Pincode is required';
                    if (!RegExp(r'^\d{6}$').hasMatch(text)) {
                      return 'Pincode must be 6 digits';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _countryController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Country'),
                  validator: (value) {
                    if ((value ?? '').trim().isEmpty) {
                      return 'Country is required';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) return;

            Navigator.of(context).pop(
              _AddressFormValue(
                street: _streetController.text.trim(),
                area: _areaController.text.trim(),
                city: _cityController.text.trim(),
                state: _stateController.text.trim(),
                pincode: _pincodeController.text.trim(),
                country: _countryController.text.trim(),
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _AddressFormValue {
  const _AddressFormValue({
    this.street = '',
    this.area = '',
    this.city = '',
    this.state = '',
    this.pincode = '',
    this.country = 'India',
  });

  final String street;
  final String area;
  final String city;
  final String state;
  final String pincode;
  final String country;

  String get formatted {
    final parts = <String>[
      street.trim(),
      if (area.trim().isNotEmpty) area.trim(),
      city.trim(),
      state.trim(),
      pincode.trim(),
      country.trim(),
    ];
    return parts.where((part) => part.isNotEmpty).join(', ');
  }

  static _AddressFormValue fromAddressText(String addressText) {
    final parts = addressText
        .split(',')
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) return const _AddressFormValue();

    if (parts.length >= 6) {
      return _AddressFormValue(
        street: parts[0],
        area: parts[1],
        city: parts[2],
        state: parts[3],
        pincode: parts[4],
        country: parts[5],
      );
    }

    if (parts.length == 5) {
      return _AddressFormValue(
        street: parts[0],
        city: parts[1],
        state: parts[2],
        pincode: parts[3],
        country: parts[4],
      );
    }

    if (parts.length == 4) {
      return _AddressFormValue(
        street: parts[0],
        city: parts[1],
        state: parts[2],
        pincode: parts[3],
      );
    }

    return _AddressFormValue(street: addressText.trim());
  }
}