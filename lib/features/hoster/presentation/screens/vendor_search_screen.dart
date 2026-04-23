import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../shared/providers/user_location_provider.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/vendor_profile.dart';
import '../providers/hoster_providers.dart';
import 'request_creation_screen.dart';
import 'vendor_details_screen.dart';

class VendorSearchScreen extends ConsumerStatefulWidget {
  const VendorSearchScreen({super.key});

  @override
  ConsumerState<VendorSearchScreen> createState() => _VendorSearchScreenState();
}

class _VendorSearchScreenState extends ConsumerState<VendorSearchScreen> {
  String? _selectedCategory;
  String _selectedLocation = '';
  bool _seededLocationFromProfile = false;
  bool _applyLocationFilter = false;
  final TextEditingController _searchController = TextEditingController();
  final List<String> _recentSearches = <String>[];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _saveRecentSearch(String value) {
    final normalized = value.trim();
    if (normalized.isEmpty) return;

    setState(() {
      _recentSearches.removeWhere(
        (item) => item.toLowerCase() == normalized.toLowerCase(),
      );
      _recentSearches.insert(0, normalized);
      if (_recentSearches.length > 6) {
        _recentSearches.removeLast();
      }
    });
  }

  Future<void> _openFilterSheet() async {
    final picked = await showModalBottomSheet<_SearchFilterState>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _SearchFilterSheet(initialLocation: _selectedLocation),
    );

    if (picked == null || !mounted) return;

    setState(() {
      _selectedLocation = _extractDistrict(picked.location.trim());
    });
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
          _selectedLocation = _extractDistrict(selectedAddress);
        });
      });
    }

    final vendorFilter = VendorFilter(
      category: _selectedCategory,
      location: null,
    );
    final vendorsState = ref.watch(vendorListProvider(vendorFilter));
    final userName = authUser?.email ?? 'Event Hoster';
    final query = _searchController.text.trim();
    final selectedDistrict = _extractDistrict(_selectedLocation);

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.t('vendor.searchTitle'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (value) {
                      _saveRecentSearch(value);
                      setState(() {});
                    },
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search by name, service, or business',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.trim().isEmpty
                          ? null
                          : IconButton(
                              tooltip: context.l10n.t('vendor.clearSearch'),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                              icon: const Icon(Icons.close),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: context.l10n.t('vendor.filters'),
                  onPressed: _openFilterSheet,
                  icon: const Icon(Icons.tune),
                ),
              ],
            ),
          ),
          if (_recentSearches.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: SizedBox(
                height: 38,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _recentSearches.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, index) {
                    final value = _recentSearches[index];
                    return ActionChip(
                      label: Text(value),
                      onPressed: () {
                        _searchController.text = value;
                        _searchController.selection =
                            TextSelection.fromPosition(
                              TextPosition(offset: value.length),
                            );
                        setState(() {});
                      },
                    );
                  },
                ),
              ),
            ),
          SizedBox(
            height: 44,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              scrollDirection: Axis.horizontal,
              itemCount: hosterCategories.length + 1,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, index) {
                final isAll = index == 0;
                final label = isAll ? 'All' : hosterCategories[index - 1];
                final isSelected = isAll
                    ? _selectedCategory == null
                    : _selectedCategory == label;

                return ChoiceChip(
                  label: Text(label),
                  selected: isSelected,
                  onSelected: (_) {
                    setState(() {
                      _selectedCategory = isAll ? null : label;
                    });
                  },
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 2),
            child: Row(
              children: [
                Checkbox(
                  value: _applyLocationFilter,
                  onChanged: (value) {
                    setState(() => _applyLocationFilter = value ?? false);
                  },
                ),
                const SizedBox(width: 4),
                const Expanded(
                  child: Text('Filter vendors by selected location'),
                ),
              ],
            ),
          ),
          if (_selectedLocation.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Chip(
                  avatar: const Icon(Icons.location_on_outlined, size: 16),
                  label: Text(
                    '${context.l10n.t('requests.location')}: ${_selectedLocation.trim()}',
                    overflow: TextOverflow.ellipsis,
                  ),
                  onDeleted: () {
                    setState(() => _selectedLocation = '');
                  },
                ),
              ),
            ),
          Expanded(
            child: vendorsState.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(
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
                final filtered = vendors.where((vendor) {
                  final vendorDistrict = _extractDistrict(vendor.location);
                  final locationMatches =
                      !_applyLocationFilter ||
                      selectedDistrict.isEmpty ||
                      vendorDistrict == selectedDistrict ||
                      vendor.location.toLowerCase().contains(
                        selectedDistrict,
                      ) ||
                      selectedDistrict.contains(vendorDistrict);
                  if (!locationMatches) return false;

                  if (query.trim().isEmpty) return true;

                  final searchable = <String>[
                    vendor.businessName,
                    vendor.packageName,
                    vendor.category,
                    vendor.location,
                    vendor.description,
                    vendor.serviceDetails,
                    ...vendor.services,
                  ].join(' ');

                  final searchTokens = _tokenize(query);
                  if (searchTokens.isEmpty) return true;

                  final searchableTokens = _tokenize(searchable);

                  return searchTokens.any(
                    (token) => searchableTokens.any(
                      (candidate) =>
                          candidate.contains(token) ||
                          token.contains(candidate),
                    ),
                  );
                }).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        context.l10n.t('vendor.noActive'),
                        textAlign: TextAlign.center,
                      ),
                    ),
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

class _SearchFilterState {
  const _SearchFilterState({required this.location});

  final String location;
}

class _SearchFilterSheet extends StatefulWidget {
  const _SearchFilterSheet({required this.initialLocation});

  final String initialLocation;

  @override
  State<_SearchFilterSheet> createState() => _SearchFilterSheetState();
}

class _SearchFilterSheetState extends State<_SearchFilterSheet> {
  late final TextEditingController _locationController;

  @override
  void initState() {
    super.initState();
    _locationController = TextEditingController(text: widget.initialLocation);
  }

  @override
  void dispose() {
    _locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.t('vendor.filters'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _locationController,
            decoration: InputDecoration(
              labelText: context.l10n.t('requests.location'),
              hintText: 'Ex: Delhi',
              prefixIcon: const Icon(Icons.location_on_outlined),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              ActionChip(
                label: const Text('Delhi'),
                onPressed: () {
                  _locationController.text = 'Delhi';
                },
              ),
              ActionChip(
                label: const Text('Mumbai'),
                onPressed: () {
                  _locationController.text = 'Mumbai';
                },
              ),
              ActionChip(
                label: const Text('Bangalore'),
                onPressed: () {
                  _locationController.text = 'Bangalore';
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              TextButton(
                onPressed: () {
                  _locationController.clear();
                },
                child: Text(context.l10n.t('common.clear')),
              ),
              const Spacer(),
              FilledButton(
                onPressed: () {
                  Navigator.of(context).pop(
                    _SearchFilterState(
                      location: _locationController.text.trim(),
                    ),
                  );
                },
                child: Text(context.l10n.t('common.apply')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VendorCard extends StatelessWidget {
  const _VendorCard({
    required this.vendor,
    required this.userName,
    required this.currentUserId,
  });

  final VendorProfile vendor;
  final String userName;
  final String currentUserId;

  @override
  Widget build(BuildContext context) {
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
                      const Icon(Icons.star, color: Colors.amber, size: 18),
                      const SizedBox(width: 4),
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

Set<String> _tokenize(String text) {
  return text
      .toLowerCase()
      .split(RegExp(r'[^a-z0-9]+'))
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .toSet();
}

Widget _placeholderImage(int index) {
  return Container(
    color: Colors.grey.shade300,
    alignment: Alignment.center,
    child: Builder(
      builder: (context) =>
          Text('${context.l10n.t('common.image')} ${index + 1}'),
    ),
  );
}
