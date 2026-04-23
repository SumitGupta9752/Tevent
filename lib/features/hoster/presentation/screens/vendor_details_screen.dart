import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../data/vendor_profile.dart';
import '../providers/hoster_providers.dart';
import 'request_creation_screen.dart';

class VendorDetailsScreen extends ConsumerWidget {
  const VendorDetailsScreen({
    super.key,
    required this.vendor,
    required this.userName,
  });

  final VendorProfile vendor;
  final String userName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vendorState = ref.watch(
      vendorDetailsProvider(
        ProviderLookupKey(id: vendor.id, role: vendor.role),
      ),
    );
    final currentUserId = ref.watch(authStateProvider).valueOrNull?.uid ?? '';
    final displayVendor = vendorState.valueOrNull ?? vendor;
    final reviewVendorId = displayVendor.userId.trim().isNotEmpty
        ? displayVendor.userId.trim()
        : displayVendor.id;
    final isPlanner = displayVendor.role.trim().toLowerCase() == 'planner';
    final isOwnVendorProfile = displayVendor.isOwnedBy(currentUserId);
    final displayTitle = displayVendor.packageName.isNotEmpty
        ? displayVendor.packageName
        : displayVendor.businessName;
    final ratingLabel = displayVendor.ratingCount > 0
        ? '${displayVendor.rating.toStringAsFixed(1)} (${displayVendor.ratingCount})'
        : 'No ratings yet';

    return Scaffold(
      appBar: AppBar(title: Text(displayTitle)),
      body: Column(
        children: [
          if (vendorState.isLoading) const LinearProgressIndicator(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _ImageCarousel(images: displayVendor.images),
                const SizedBox(height: 12),
                Text(
                  displayTitle,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                if (isPlanner &&
                    displayVendor.businessName != displayTitle) ...[
                  const SizedBox(height: 4),
                  Text(
                    context.l10n.t(
                      'vendor.by',
                      params: {'name': displayVendor.businessName},
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Chip(label: Text(isPlanner ? 'Event Planner' : 'Vendor')),
                    if (displayVendor.category.trim().isNotEmpty)
                      Chip(label: Text(displayVendor.category)),
                    if (displayVendor.location.trim().isNotEmpty)
                      Chip(label: Text(displayVendor.location)),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.star, color: Colors.amber, size: 18),
                    const SizedBox(width: 6),
                    Text(ratingLabel),
                  ],
                ),
                if (displayVendor.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    displayVendor.description.trim(),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
                if (isPlanner && displayVendor.services.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Services',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: displayVendor.services
                        .map((service) => Chip(label: Text(service)))
                        .toList(),
                  ),
                ],
                if (isPlanner &&
                    displayVendor.serviceDetails.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    displayVendor.serviceDetails.trim(),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
                if (displayVendor.pricing.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Pricing',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(displayVendor.pricing.trim()),
                ],
                const SizedBox(height: 14),
                Text('Reviews', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: FirebaseFirestore.instance
                      .collection('request_ratings')
                      .where('vendorId', isEqualTo: reviewVendorId)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }

                    if (snapshot.hasError) {
                      return Text(
                        'Unable to load reviews right now.',
                        style: Theme.of(context).textTheme.bodySmall,
                      );
                    }

                    final docs = [...(snapshot.data?.docs ?? const [])];
                    docs.sort((a, b) {
                      final aTs = a.data()['createdAt'] as Timestamp?;
                      final bTs = b.data()['createdAt'] as Timestamp?;
                      final aMs = aTs?.millisecondsSinceEpoch ?? 0;
                      final bMs = bTs?.millisecondsSinceEpoch ?? 0;
                      return bMs.compareTo(aMs);
                    });

                    if (docs.isEmpty) {
                      return Text(
                        'No reviews yet.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      );
                    }

                    return Column(
                      children: docs
                          .map(
                            (doc) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _ReviewCard(data: doc.data()),
                            ),
                          )
                          .toList(),
                    );
                  },
                ),
                if (vendorState.hasError) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Live updates are unavailable right now. Showing last known details.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: isOwnVendorProfile
                ? const Align(
                    alignment: Alignment.centerLeft,
                    child: Chip(
                      avatar: Icon(Icons.person_outline, size: 16),
                      label: Text('This is your profile'),
                    ),
                  )
                : FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(double.infinity, 50),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => RequestCreationScreen(
                            vendor: displayVendor,
                            userName: userName,
                          ),
                        ),
                      );
                    },
                    child: Text(context.l10n.t('requests.checkAvailability')),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ImageCarousel extends StatelessWidget {
  const _ImageCarousel({required this.images});

  final List<String> images;

  @override
  Widget build(BuildContext context) {
    final displayImages = [...images];
    while (displayImages.length < 5) {
      displayImages.add('');
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 220,
        child: PageView.builder(
          itemCount: 5,
          itemBuilder: (context, index) {
            final image = displayImages[index];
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
    );
  }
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

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.data});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final rating = (data['rating'] as num?)?.toDouble() ?? 0;
    final reviewText = (data['review'] as String?)?.trim() ?? '';
    final createdAt = (data['createdAt'] as Timestamp?)?.toDate();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FutureBuilder<String>(
              future: _resolveReviewerName(data),
              builder: (context, snapshot) {
                final reviewerName = snapshot.data ?? 'User';
                return Text(
                  reviewerName,
                  style: Theme.of(context).textTheme.titleSmall,
                );
              },
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.star, size: 16, color: Colors.amber),
                const SizedBox(width: 4),
                Text(rating.toStringAsFixed(1)),
                const SizedBox(width: 10),
                Text(
                  _formatReviewDate(createdAt),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
            if (reviewText.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(reviewText),
            ],
          ],
        ),
      ),
    );
  }
}

final Map<String, String> _reviewerNameCache = <String, String>{};

Future<String> _resolveReviewerName(Map<String, dynamic> data) async {
  final directNameCandidates = <String>[
    (data['hosterName'] as String?)?.trim() ?? '',
    (data['userName'] as String?)?.trim() ?? '',
    (data['name'] as String?)?.trim() ?? '',
  ];

  for (final candidate in directNameCandidates) {
    if (candidate.isNotEmpty && !_looksLikeEmail(candidate)) {
      return candidate;
    }
  }

  final hosterId = (data['hosterId'] as String?)?.trim() ?? '';
  if (hosterId.isEmpty) return 'User';

  final cached = _reviewerNameCache[hosterId];
  if (cached != null && cached.isNotEmpty) return cached;

  try {
    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(hosterId)
        .get();
    final userData = userDoc.data() ?? <String, dynamic>{};
    final name = (userData['name'] as String?)?.trim() ?? '';
    if (name.isNotEmpty) {
      _reviewerNameCache[hosterId] = name;
      return name;
    }
  } catch (_) {
    // Ignore lookup errors and fall back to a generic label.
  }

  return 'User';
}

bool _looksLikeEmail(String value) {
  final text = value.trim();
  if (text.isEmpty) return false;
  return text.contains('@') && text.contains('.');
}

String _formatReviewDate(DateTime? value) {
  if (value == null) return 'Date unavailable';
  final mm = value.month.toString().padLeft(2, '0');
  final dd = value.day.toString().padLeft(2, '0');
  return '${value.year}-$mm-$dd';
}
