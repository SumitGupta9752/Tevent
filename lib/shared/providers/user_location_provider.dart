import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

class UserLocationData {
  const UserLocationData({
    required this.selectedAddress,
    required this.savedAddresses,
  });

  final String selectedAddress;
  final List<String> savedAddresses;

  static const empty = UserLocationData(
    selectedAddress: '',
    savedAddresses: <String>[],
  );
}

final userLocationServiceProvider = Provider<UserLocationService>((ref) {
  return UserLocationService(FirebaseFirestore.instance);
});

final userLocationProvider = StreamProvider.family<UserLocationData, String>((
  ref,
  userId,
) {
  return ref.watch(userLocationServiceProvider).watchUserLocation(userId);
});

class UserLocationService {
  UserLocationService(this._firestore);

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _userRef(String userId) {
    return _firestore.collection('users').doc(userId);
  }

  Stream<UserLocationData> watchUserLocation(String userId) {
    return _userRef(userId).snapshots().map((doc) {
      final data = doc.data() ?? <String, dynamic>{};
      final selected = (data['selectedAddress'] as String? ?? '').trim();
      final rawSaved = data['savedAddresses'];

      final saved = <String>[];
      if (rawSaved is List) {
        for (final value in rawSaved) {
          final item = value.toString().trim();
          if (item.isNotEmpty && !saved.contains(item)) {
            saved.add(item);
          }
        }
      }

      if (selected.isNotEmpty && !saved.contains(selected)) {
        saved.insert(0, selected);
      }

      return UserLocationData(
        selectedAddress: selected,
        savedAddresses: saved,
      );
    });
  }

  Future<UserLocationData> readUserLocation(String userId) async {
    final doc = await _userRef(userId).get();
    final data = doc.data() ?? <String, dynamic>{};
    final selected = (data['selectedAddress'] as String? ?? '').trim();
    final rawSaved = data['savedAddresses'];

    final saved = <String>[];
    if (rawSaved is List) {
      for (final value in rawSaved) {
        final item = value.toString().trim();
        if (item.isNotEmpty && !saved.contains(item)) {
          saved.add(item);
        }
      }
    }
    if (selected.isNotEmpty && !saved.contains(selected)) {
      saved.insert(0, selected);
    }

    return UserLocationData(selectedAddress: selected, savedAddresses: saved);
  }

  Future<void> setSelectedAddress(
    String userId,
    String address, {
    bool addToSaved = true,
  }) async {
    final normalized = address.trim();
    if (normalized.isEmpty) return;

    final location = await readUserLocation(userId);
    final saved = [...location.savedAddresses];
    if (addToSaved && !saved.contains(normalized)) {
      saved.insert(0, normalized);
    }

    await _userRef(userId).set({
      'selectedAddress': normalized,
      'savedAddresses': saved,
      'locationUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> addAddress(String userId, String address) async {
    final normalized = address.trim();
    if (normalized.isEmpty) return;

    final location = await readUserLocation(userId);
    final saved = [...location.savedAddresses];
    if (!saved.contains(normalized)) {
      saved.insert(0, normalized);
    }
    final selected = location.selectedAddress.trim().isEmpty
        ? normalized
        : location.selectedAddress;

    await _userRef(userId).set({
      'selectedAddress': selected,
      'savedAddresses': saved,
      'locationUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> updateAddress(
    String userId,
    String oldAddress,
    String newAddress,
  ) async {
    final oldValue = oldAddress.trim();
    final newValue = newAddress.trim();
    if (oldValue.isEmpty || newValue.isEmpty) return;

    final location = await readUserLocation(userId);
    final saved = location.savedAddresses
        .map((value) => value == oldValue ? newValue : value)
        .toSet()
        .where((value) => value.trim().isNotEmpty)
        .toList();

    final selected = location.selectedAddress == oldValue
        ? newValue
        : location.selectedAddress;

    await _userRef(userId).set({
      'savedAddresses': saved,
      'selectedAddress': selected,
      'locationUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> deleteAddress(String userId, String address) async {
    final normalized = address.trim();
    if (normalized.isEmpty) return;

    final location = await readUserLocation(userId);
    final saved =
        location.savedAddresses.where((value) => value != normalized).toList();
    final selected = location.selectedAddress == normalized
        ? (saved.isEmpty ? '' : saved.first)
        : location.selectedAddress;

    await _userRef(userId).set({
      'savedAddresses': saved,
      'selectedAddress': selected,
      'locationUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<String> fetchCurrentAddressText() async {
    final permission = await _ensureLocationPermission();
    if (!permission) {
      throw Exception('Location permission denied.');
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );

    final placemarks = await placemarkFromCoordinates(
      position.latitude,
      position.longitude,
    );
    final place = placemarks.isEmpty ? null : placemarks.first;

    final parts = <String>[
      if ((place?.street ?? '').trim().isNotEmpty) place!.street!.trim(),
      if ((place?.subLocality ?? '').trim().isNotEmpty)
        place!.subLocality!.trim(),
      if ((place?.locality ?? '').trim().isNotEmpty) place!.locality!.trim(),
      if ((place?.administrativeArea ?? '').trim().isNotEmpty)
        place!.administrativeArea!.trim(),
      if ((place?.postalCode ?? '').trim().isNotEmpty)
        place!.postalCode!.trim(),
      if ((place?.country ?? '').trim().isNotEmpty) place!.country!.trim(),
    ];

    final text = parts.where((part) => part.isNotEmpty).join(', ').trim();
    if (text.isEmpty) {
      return '${position.latitude.toStringAsFixed(6)}, ${position.longitude.toStringAsFixed(6)}';
    }

    return text;
  }

  Future<void> fetchAndSaveCurrentAddress(String userId) async {
    final address = await fetchCurrentAddressText();
    await setSelectedAddress(userId, address, addToSaved: true);
  }

  Future<bool> _ensureLocationPermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return false;

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    return permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;
  }
}