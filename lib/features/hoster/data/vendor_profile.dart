import 'package:cloud_firestore/cloud_firestore.dart';

class VendorProfile {
  VendorProfile({
    required this.id,
    required this.userId,
    required this.businessName,
    required this.packageName,
    required this.category,
    required this.services,
    required this.location,
    required this.description,
    required this.serviceDetails,
    required this.pricing,
    required this.rating,
    required this.ratingCount,
    required this.images,
    required this.role,
    required this.isActive,
  });

  final String id;
  final String userId;
  final String businessName;
  final String packageName;
  final String category;
  final List<String> services;
  final String location;
  final String description;
  final String serviceDetails;
  final String pricing;
  final double rating;
  final int ratingCount;
  final List<String> images;
  final String role;
  final bool isActive;

  bool isOwnedBy(String currentUserId) {
    final normalized = currentUserId.trim();
    if (normalized.isEmpty) return false;

    final ownerId = userId.trim();
    final docId = id.trim();
    return ownerId == normalized || docId == normalized;
  }

  factory VendorProfile.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return VendorProfile.fromMap(doc.id, doc.data() ?? <String, dynamic>{});
  }

  factory VendorProfile.fromMap(String id, Map<String, dynamic> data) {
    final rawImages = data['images'];
    final images = rawImages is List
        ? rawImages.map((item) => item.toString()).toList()
        : <String>[];

    final rawServices = data['services'];
    final services = rawServices is List
        ? rawServices
              .map((item) => item.toString().trim())
              .where((item) => item.isNotEmpty)
              .toList()
        : <String>[];

    final explicitRole = _asString(data['role']).trim();
    final inferredRole =
        (data['experience'] != null ||
            data['packageName'] != null ||
            data['serviceDetails'] != null)
        ? 'planner'
        : 'vendor';
    final normalizedRole = _normalizeRole(explicitRole, inferredRole);

    return VendorProfile(
      id: id,
      userId: _firstNonEmptyString([data['userId'], data['firebaseUid'], id]),
      businessName: _asString(
        data['businessName'],
        fallback: _asString(data['name'], fallback: 'Unknown Business'),
      ),
      packageName: _asString(data['packageName']),
      category: _asString(
        data['category'],
        fallback: _asString(data['serviceType'], fallback: 'More'),
      ),
      services: services,
      location: _asString(data['location'], fallback: 'Unknown location'),
      description: _asString(data['description']),
      serviceDetails: _asString(data['serviceDetails']),
      pricing: _asString(data['pricing']),
      rating: (data['rating'] as num?)?.toDouble() ?? 0,
      ratingCount: (data['ratingCount'] as num?)?.toInt() ?? 0,
      images: images,
      role: normalizedRole,
      isActive: (data['isActive'] as bool?) ?? true,
    );
  }
}

String _asString(dynamic value, {String fallback = ''}) {
  if (value == null) return fallback;
  final text = value.toString().trim();
  return text.isEmpty ? fallback : text;
}

String _firstNonEmptyString(List<dynamic> values) {
  for (final value in values) {
    final text = value?.toString().trim() ?? '';
    if (text.isNotEmpty) return text;
  }
  return '';
}

String _normalizeRole(String rawRole, String fallback) {
  final normalized = rawRole.trim().toLowerCase();
  if (normalized.isEmpty) return fallback;
  if (normalized == 'planner' ||
      normalized == 'eventplanner' ||
      normalized == 'event planner') {
    return 'planner';
  }
  if (normalized == 'vendor') return 'vendor';
  return fallback;
}
