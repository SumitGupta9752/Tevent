import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../shared/providers/user_location_provider.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/vendor_profile.dart';
import '../providers/hoster_providers.dart';
import 'request_creation_screen.dart';
import 'vendor_details_screen.dart';

enum ProviderRoleFilter { all, vendor, planner }

class VendorListScreen extends ConsumerStatefulWidget {
  const VendorListScreen({
    super.key,
    this.initialCategory,
    this.customTitle,
    this.roleFilter = ProviderRoleFilter.all,
  });

  final String? initialCategory;
  final String? customTitle;
  final ProviderRoleFilter roleFilter;

  @override
  ConsumerState<VendorListScreen> createState() => _VendorListScreenState();
}

class _VendorListScreenState extends ConsumerState<VendorListScreen> {
  String? _selectedCategory;
  final TextEditingController _locationController = TextEditingController();
  bool _seededLocationFromProfile = false;
  bool _applyLocationFilter = false;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
  }

  @override
  void dispose() {
    _locationController.dispose();
    super.dispose();
  }

  bool _matchesRole(VendorProfile vendor) {
    final isPlanner = vendor.role.trim().toLowerCase() == 'planner';

    switch (widget.roleFilter) {
      case ProviderRoleFilter.vendor:
        return !isPlanner;
      case ProviderRoleFilter.planner:
        return isPlanner;
      case ProviderRoleFilter.all:
        return true;
    }
  }

  String _screenTitle(BuildContext context) {
    final custom = widget.customTitle?.trim() ?? '';
    if (custom.isNotEmpty) return custom;

    switch (widget.roleFilter) {
      case ProviderRoleFilter.vendor:
        return context.l10n.t('vendor.vendors');
      case ProviderRoleFilter.planner:
        return 'Planners';
      case ProviderRoleFilter.all:
        return context.l10n.t('vendor.vendors');
    }
  }

  String _providerLabelLower() {
    switch (widget.roleFilter) {
      case ProviderRoleFilter.vendor:
        return 'vendors';
      case ProviderRoleFilter.planner:
        return 'planners';
      case ProviderRoleFilter.all:
        return 'providers';
    }
  }

  @override
  Widget build(BuildContext context) {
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
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _locationController.text = _extractDistrict(selectedAddress);
        });
      });
    }

    final filter = VendorFilter(category: _selectedCategory, location: null);

    final vendorsState = ref.watch(vendorListProvider(filter));
    final userName = authUser?.email ?? 'Event Hoster';

    return Scaffold(
      appBar: AppBar(title: Text(_screenTitle(context))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedCategory,
                        decoration: InputDecoration(
                          labelText: context.l10n.t('vendor.category'),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          DropdownMenuItem<String>(
                            value: null,
                            child: Text(context.l10n.t('vendor.allCategories')),
                          ),
                          ...hosterCategories.map(
                            (cat) => DropdownMenuItem<String>(
                              value: cat,
                              child: Text(cat),
                            ),
                          ),
                        ],
                        onChanged: (value) {
                          setState(() => _selectedCategory = value);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _locationController,
                        decoration: InputDecoration(
                          labelText: context.l10n.t('requests.location'),
                          border: const OutlineInputBorder(),
                          isDense: true,
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.search),
                            onPressed: () => setState(() {}),
                          ),
                        ),
                        onSubmitted: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Checkbox(
                      value: _applyLocationFilter,
                      onChanged: (value) {
                        setState(() => _applyLocationFilter = value ?? false);
                      },
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Filter ${_providerLabelLower()} by selected location',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: vendorsState.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stackTrace) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    context.l10n.t(
                      'vendor.failedLoad',
                      params: {'error': '$error'},
                    ),
                  ),
                ),
              ),
              data: (vendors) {
                final roleFiltered = vendors.where(_matchesRole).toList();
                final selectedDistrict = _extractDistrict(
                  _locationController.text,
                );
                final filtered = roleFiltered.where((vendor) {
                  if (!_applyLocationFilter) return true;
                  if (selectedDistrict.isEmpty) return true;
                  final vendorDistrict = _extractDistrict(vendor.location);
                  return vendorDistrict == selectedDistrict ||
                      vendor.location.toLowerCase().contains(
                        selectedDistrict,
                      ) ||
                      selectedDistrict.contains(vendorDistrict);
                }).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Text('No active ${_providerLabelLower()} found'),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, index) {
                    return _VendorCard(
                      vendor: filtered[index],
                      userName: userName,
                      currentUserId: authUser?.uid ?? '',
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _VendorCard extends ConsumerWidget {
  const _VendorCard({
    required this.vendor,
    required this.userName,
    required this.currentUserId,
  });

  final VendorProfile vendor;
  final String userName;
  final String currentUserId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final images = [...vendor.images];
    while (images.length < 5) {
      images.add('');
    }

    final isPlanner = vendor.role.trim().toLowerCase() == 'planner';
    final isOwnVendorProfile = vendor.isOwnedBy(currentUserId);
    final displayTitle = vendor.packageName.isNotEmpty
        ? vendor.packageName
        : vendor.businessName;
    final ratingLabel =
        '${vendor.rating.toStringAsFixed(1)} (${vendor.ratingCount})';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  VendorDetailsScreen(vendor: vendor, userName: userName),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 180,
              child: PageView.builder(
                itemCount: 5,
                itemBuilder: (context, index) {
                  final image = images[index];
                  if (image.isNotEmpty) {
                    return Image.network(
                      image,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => _placeholderImage(index),
                    );
                  }
                  return _placeholderImage(index);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (isPlanner && vendor.businessName != displayTitle) ...[
                    const SizedBox(height: 4),
                    Text(
                      context.l10n.t(
                        'vendor.by',
                        params: {'name': vendor.businessName},
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(vendor.location),
                  if (vendor.description.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(vendor.description.trim()),
                  ],
                  if (isPlanner && vendor.services.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: vendor.services
                          .map((service) => Chip(label: Text(service)))
                          .toList(),
                    ),
                  ],
                  if (isPlanner && vendor.serviceDetails.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(vendor.serviceDetails.trim()),
                  ],
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.star, color: Colors.amber, size: 18),
                      SizedBox(width: 4),
                      Text(ratingLabel),
                    ],
                  ),
                  if (!isOwnVendorProfile) ...[
                    const SizedBox(height: 10),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(170, 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => RequestCreationScreen(
                              vendor: vendor,
                              userName: userName,
                            ),
                          ),
                        );
                      },
                      child: Text(context.l10n.t('requests.checkAvailability')),
                    ),
                  ] else ...[
                    const SizedBox(height: 10),
                    Chip(
                      avatar: const Icon(Icons.person_outline, size: 16),
                      label: const Text('This is your profile'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _extractDistrict(String location) {
  final parts = location
      .split(',')
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .toList();

  if (parts.isEmpty) return '';
  if (parts.length >= 3) return parts[parts.length - 3].toLowerCase();
  if (parts.length >= 2) return parts[parts.length - 2].toLowerCase();
  return parts.first.toLowerCase();
}

Widget _placeholderImage(int index) {
  return Container(
    color: Colors.grey.shade300,
    alignment: Alignment.center,
    child: Consumer(
      builder: (context, ref, child) {
        return Text('${context.l10n.t('common.image')} ${index + 1}');
      },
    ),
  );
}
