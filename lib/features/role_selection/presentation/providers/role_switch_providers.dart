import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String eventHosterRole = 'EventHoster';
const String vendorRole = 'Vendor';
const String eventPlannerRole = 'EventPlanner';

class RoleOption {
  const RoleOption({
    required this.role,
    required this.title,
    required this.description,
    required this.icon,
    required this.isEnabled,
    this.disabledReason,
    this.needsOnboarding = false,
  });

  final String role;
  final String title;
  final String description;
  final IconData icon;
  final bool isEnabled;
  final String? disabledReason;
  final bool needsOnboarding;
}

final roleSelectionStorageProvider = Provider<RoleSelectionStorage>((ref) {
  return RoleSelectionStorage();
});

final selectedRoleProvider = FutureProvider.family<String?, String>((
  ref,
  userId,
) {
  return ref.watch(roleSelectionStorageProvider).readRole(userId);
});

final rolePickRequiredProvider = FutureProvider.family<bool, String>((
  ref,
  userId,
) {
  return ref.watch(roleSelectionStorageProvider).isRolePickRequired(userId);
});

final roleOptionsProvider = FutureProvider.family<List<RoleOption>, String>((
  ref,
  userId,
) async {
  final firestore = FirebaseFirestore.instance;
  final userDoc = await firestore.collection('users').doc(userId).get();
  final userData = userDoc.data() ?? <String, dynamic>{};

  final declaredRoles = _extractRoles(userData);

  final vendorById = await firestore.collection('vendors').doc(userId).get();
  final vendorByUserId = await firestore
      .collection('vendors')
      .where('userId', isEqualTo: userId)
      .limit(10)
      .get();
  final plannerDoc = await firestore.collection('planner').doc(userId).get();

  bool hasVendor = declaredRoles.contains(vendorRole);
  bool hasPlanner = declaredRoles.contains(eventPlannerRole);
  bool hasHost = declaredRoles.contains(eventHosterRole);

  final vendorDocs = <Map<String, dynamic>>[];
  if (vendorById.exists) {
    vendorDocs.add(vendorById.data() ?? <String, dynamic>{});
  }
  for (final doc in vendorByUserId.docs) {
    vendorDocs.add(doc.data());
  }

  for (final data in vendorDocs) {
    if (_isPlannerProfile(data)) {
      hasPlanner = true;
    } else {
      hasVendor = true;
    }
  }

  if (plannerDoc.exists) {
    hasPlanner = true;
  }

  // New signup defaults to host role, keep host accessible unless explicitly removed.
  if (!hasHost && (hasVendor || hasPlanner)) {
    hasHost = true;
  }

  final options = <RoleOption>[];
  if (hasHost) {
    options.add(
      const RoleOption(
        role: eventHosterRole,
        title: 'Event Hoster',
        description: 'Book vendors for your events',
        icon: Icons.home_work_outlined,
        isEnabled: true,
      ),
    );
  }

  if (hasVendor) {
    final vendorStatus = _roleStatus(vendorDocs);
    options.add(
      RoleOption(
        role: vendorRole,
        title: 'Vendor',
        description: 'Manage your business and leads',
        icon: Icons.storefront_outlined,
        isEnabled: vendorStatus.isEnabled,
        disabledReason: vendorStatus.disabledReason,
        needsOnboarding: vendorStatus.needsOnboarding,
      ),
    );
  }

  if (hasPlanner) {
    final plannerData = plannerDoc.exists
        ? <Map<String, dynamic>>[plannerDoc.data() ?? <String, dynamic>{}]
        : vendorDocs.where(_isPlannerProfile).toList();
    final plannerStatus = _roleStatus(plannerData, plannerMode: true);
    options.add(
      RoleOption(
        role: eventPlannerRole,
        title: 'Event Planner',
        description: 'Provide planning services',
        icon: Icons.event_note_outlined,
        isEnabled: plannerStatus.isEnabled,
        disabledReason: plannerStatus.disabledReason,
        needsOnboarding: plannerStatus.needsOnboarding,
      ),
    );
  }

  if (options.isEmpty) {
    options.add(
      const RoleOption(
        role: eventHosterRole,
        title: 'Event Hoster',
        description: 'Book vendors for your events',
        icon: Icons.home_work_outlined,
        isEnabled: true,
      ),
    );
  }

  return options;
});

class RoleSelectionStorage {
  static const _keyPrefix = 'selected_role_';
  static const _pickRequiredPrefix = 'role_pick_required_';

  Future<String?> readRole(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString('$_keyPrefix$userId')?.trim();
    if (value == null || value.isEmpty) return null;
    return normalizeRoleLabel(value);
  }

  Future<void> writeRole(String userId, String role) async {
    final prefs = await SharedPreferences.getInstance();
    final normalized = normalizeRoleLabel(role);
    if (normalized == null) return;
    await prefs.setString('$_keyPrefix$userId', normalized);
  }

  Future<void> clearRole(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_keyPrefix$userId');
  }

  Future<void> setRolePickRequired(String userId, bool required) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_pickRequiredPrefix$userId', required);
  }

  Future<bool> isRolePickRequired(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('$_pickRequiredPrefix$userId') ?? false;
  }
}

String? normalizeRoleLabel(String? rawRole) {
  if (rawRole == null) return null;
  final normalized = rawRole.trim().toLowerCase();
  switch (normalized) {
    case 'eventhoster':
    case 'event hoster':
    case 'event host':
    case 'host':
      return eventHosterRole;
    case 'vendor':
      return vendorRole;
    case 'eventplanner':
    case 'event planner':
    case 'planner':
      return eventPlannerRole;
    default:
      return null;
  }
}

List<String> _extractRoles(Map<String, dynamic> userData) {
  final out = <String>{};

  final rawRoles = userData['roles'];
  if (rawRoles is List) {
    for (final value in rawRoles) {
      final role = normalizeRoleLabel(value?.toString());
      if (role != null) {
        out.add(role);
      }
    }
  }

  final rawRole = userData['role']?.toString();
  final normalizedRole = normalizeRoleLabel(rawRole);
  if (normalizedRole != null) {
    out.add(normalizedRole);
  }

  if (out.isEmpty) {
    out.add(eventHosterRole);
  }

  return out.toList();
}

bool _isPlannerProfile(Map<String, dynamic> data) {
  final role = normalizeRoleLabel(data['role']?.toString());
  if (role == eventPlannerRole) {
    return true;
  }

  if (data['experience'] != null) {
    return true;
  }

  final packageName = (data['packageName'] as String?)?.trim() ?? '';
  final serviceDetails = (data['serviceDetails'] as String?)?.trim() ?? '';
  return packageName.isNotEmpty || serviceDetails.isNotEmpty;
}

class _RoleStatus {
  const _RoleStatus({
    required this.isEnabled,
    this.disabledReason,
    required this.needsOnboarding,
  });

  final bool isEnabled;
  final String? disabledReason;
  final bool needsOnboarding;
}

_RoleStatus _roleStatus(
  List<Map<String, dynamic>> profiles, {
  bool plannerMode = false,
}) {
  if (profiles.isEmpty) {
    return const _RoleStatus(isEnabled: true, needsOnboarding: true);
  }

  final hasActive = profiles.any((profile) {
    final isActive = profile['isActive'];
    return isActive is! bool || isActive;
  });
  if (!hasActive) {
    return const _RoleStatus(
      isEnabled: false,
      disabledReason: 'Profile is inactive. Please activate it first.',
      needsOnboarding: false,
    );
  }

  final hasComplete = profiles.any((profile) {
    final businessName =
        (profile['businessName'] as String? ?? profile['name'] as String? ?? '')
            .trim();
    final location = (profile['location'] as String? ?? '').trim();
    final description = (profile['description'] as String? ?? '').trim();
    final category =
        (profile['category'] as String? ??
                profile['serviceType'] as String? ??
                '')
            .trim();
    final images = profile['images'];
    final hasImages = images is List && images.isNotEmpty;
    if (plannerMode) {
      return businessName.isNotEmpty &&
          location.isNotEmpty &&
          description.isNotEmpty;
    }
    return businessName.isNotEmpty ||
        location.isNotEmpty ||
        category.isNotEmpty ||
        hasImages;
  });

  return _RoleStatus(isEnabled: true, needsOnboarding: !hasComplete);
}
