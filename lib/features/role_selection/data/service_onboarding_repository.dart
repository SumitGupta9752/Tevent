import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class ServiceOnboardingRepository {
  ServiceOnboardingRepository(
    this._firestore, {
    required this.cloudinaryCloudName,
    required this.cloudinaryUploadPreset,
    required this.cloudinaryPid,
  });

  final FirebaseFirestore _firestore;
  final String cloudinaryCloudName;
  final String cloudinaryUploadPreset;
  final String cloudinaryPid;

  Future<Map<String, dynamic>?> getServiceProfile({
    required String userId,
    required String role,
  }) async {
    final normalizedRole = _normalizeRole(role);
    final collection = normalizedRole == 'planner' ? 'planner' : normalizedRole;
    final doc = await _firestore.collection(collection).doc(userId).get();
    return doc.data();
  }

  Future<List<String>> uploadImages({
    required String userId,
    required String role,
    required List<XFile> images,
  }) async {
    if (cloudinaryCloudName.isEmpty || cloudinaryUploadPreset.isEmpty) {
      throw Exception(
        'Cloudinary is not configured. Pass CLOUDINARY_CLOUD_NAME and CLOUDINARY_UPLOAD_PRESET using --dart-define.',
      );
    }

    final urls = <String>[];
    final endpoint = Uri.parse(
      'https://api.cloudinary.com/v1_1/$cloudinaryCloudName/image/upload',
    );

    for (var i = 0; i < images.length; i++) {
      final publicIdPrefix = cloudinaryPid.isEmpty ? '' : '$cloudinaryPid/';
      final request = http.MultipartRequest('POST', endpoint)
        ..fields['upload_preset'] = cloudinaryUploadPreset
        ..fields['public_id'] =
            '${publicIdPrefix}service_profiles/${_normalizeRole(role)}/$userId/${DateTime.now().millisecondsSinceEpoch}_$i'
        ..fields['context'] = 'pid=$cloudinaryPid'
        ..files.add(await http.MultipartFile.fromPath('file', images[i].path));

      final streamed = await request.send();
      final response = await http.Response.fromStream(streamed);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Cloudinary upload failed: ${response.body}');
      }

      final decoded = jsonDecode(response.body);
      final url = decoded is Map<String, dynamic>
          ? decoded['secure_url'] as String?
          : null;
      if (url == null || url.isEmpty) {
        throw Exception('Cloudinary upload failed: secure_url missing.');
      }

      urls.add(url);
    }

    return urls;
  }

  Future<void> saveServiceProfile({
    required String userId,
    required String role,
    required String businessName,
    required String category,
    required String location,
    required String description,
    String packageName = '',
    String serviceDetails = '',
    List<String> services = const <String>[],
    required String pricing,
    required List<String> imageUrls,
  }) {
    final normalizedRole = _normalizeRole(role);

    switch (normalizedRole) {
      case 'vendor':
        final price = int.tryParse(pricing.trim()) ?? 0;
        return _firestore.collection('vendors').doc(userId).set({
          'userId': userId,
          'role': 'vendor',
          'name': businessName.trim(),
          'serviceType': category.trim(),
          'priceRange': price,
          'location': location.trim(),
          'rating': 0,
          'image': imageUrls.isNotEmpty ? imageUrls.first : '',
          // Compatibility fields used by current UI.
          'businessName': businessName.trim(),
          'category': category.trim(),
          'description': description.trim(),
          'pricing': pricing.trim(),
          'images': imageUrls,
          'isActive': true,
          'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      case 'planner':
        final plannerPayload = {
          'userId': userId,
          'role': 'planner',
          'name': businessName.trim(),
          'businessName': businessName.trim(),
          'category': category.trim().isEmpty
              ? 'Event Planner'
              : category.trim(),
          'description': description.trim(),
          'location': location.trim(),
          'isActive': true,
          'updatedAt': FieldValue.serverTimestamp(),
          'createdAt': FieldValue.serverTimestamp(),
        };
        return _firestore
            .collection('planner')
            .doc(userId)
            .set(plannerPayload, SetOptions(merge: true));
      case 'host':
        return _firestore.collection('hosts').doc(userId).set({
          'userId': userId,
          'name': businessName.trim(),
          'organization': '',
          'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      default:
        throw Exception('Unsupported role: $role');
    }
  }

  String _normalizeRole(String role) {
    final normalized = role.trim().toLowerCase();
    switch (normalized) {
      case 'vendor':
        return 'vendor';
      case 'planner':
      case 'eventplanner':
      case 'event planner':
        return 'planner';
      case 'host':
      case 'eventhoster':
      case 'event hoster':
      case 'event host':
        return 'host';
      default:
        return normalized;
    }
  }
}
