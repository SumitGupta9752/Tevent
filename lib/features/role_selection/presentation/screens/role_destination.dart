import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'hoster_home_screen.dart';
import 'planner_dashboard_screen.dart';
import 'planner_onboarding_screen.dart';
import 'vendor_dashboard_screen.dart';
import 'vendor_onboarding_screen.dart';

Widget roleDestination(String role, {String? userId}) {
  switch (role.trim().toLowerCase()) {
    case 'eventhoster':
    case 'event hoster':
    case 'event host':
    case 'host':
      return const HosterHomeScreen();
    case 'vendor':
      if (userId == null || userId.isEmpty) {
        return const VendorOnboardingScreen();
      }
      return _ServiceProfileGate(role: 'vendor', userId: userId);
    case 'eventplanner':
    case 'event planner':
    case 'planner':
      if (userId == null || userId.isEmpty) {
        return const PlannerOnboardingScreen();
      }
      return _ServiceProfileGate(role: 'planner', userId: userId);
    default:
      return const HosterHomeScreen();
  }
}

class _ServiceProfileGate extends StatelessWidget {
  const _ServiceProfileGate({required this.role, required this.userId});

  final String role;
  final String userId;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: _docRef().get(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return _onboardingScreen();
        }

        final data = snapshot.data?.data();
        if (_hasCompletedProfile(data)) {
          return _dashboardScreen();
        }

        return _onboardingScreen();
      },
    );
  }

  DocumentReference<Map<String, dynamic>> _docRef() {
    final collection = role == 'vendor' ? 'vendors' : 'planner';
    return FirebaseFirestore.instance.collection(collection).doc(userId);
  }

  bool _hasCompletedProfile(Map<String, dynamic>? data) {
    if (data == null || data.isEmpty) return false;

    final businessName =
        ((data['businessName'] as String?) ?? (data['name'] as String?) ?? '')
            .trim();
    final location = (data['location'] as String? ?? '').trim();
    final description = (data['description'] as String? ?? '').trim();
    final category =
        ((data['category'] as String?) ??
                (data['serviceType'] as String?) ??
                '')
            .trim();
    final image = (data['image'] as String? ?? '').trim();
    final images = data['images'];
    final hasImages = images is List && images.isNotEmpty;

    if (role == 'planner') {
      return businessName.isNotEmpty &&
          location.isNotEmpty &&
          description.isNotEmpty;
    }

    return businessName.isNotEmpty ||
        location.isNotEmpty ||
        category.isNotEmpty ||
        image.isNotEmpty ||
        hasImages;
  }

  Widget _dashboardScreen() {
    if (role == 'vendor') {
      return const VendorDashboardScreen();
    }
    return const PlannerDashboardScreen();
  }

  Widget _onboardingScreen() {
    if (role == 'vendor') {
      return const VendorOnboardingScreen();
    }
    return const PlannerOnboardingScreen();
  }
}
