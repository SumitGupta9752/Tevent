import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

class CloudinaryUploadService {
  CloudinaryUploadService({
    required this.cloudName,
    required this.uploadPreset,
    required this.pid,
  });

  final String cloudName;
  final String uploadPreset;
  final String pid;

  Future<String> uploadImage({
    required String userId,
    required XFile image,
    required String folder,
  }) async {
    if (cloudName.trim().isEmpty || uploadPreset.trim().isEmpty) {
      throw Exception(
        'Cloudinary is not configured. Pass CLOUDINARY_CLOUD_NAME and CLOUDINARY_UPLOAD_PRESET using --dart-define.',
      );
    }

    final endpoint = Uri.parse(
      'https://api.cloudinary.com/v1_1/$cloudName/image/upload',
    );

    final publicIdPrefix = pid.trim().isEmpty ? '' : '${pid.trim()}/';
    final request = http.MultipartRequest('POST', endpoint)
      ..fields['upload_preset'] = uploadPreset
      ..fields['public_id'] =
          '$publicIdPrefix$folder/$userId/${DateTime.now().millisecondsSinceEpoch}'
      ..fields['context'] = 'pid=$pid'
      ..files.add(await http.MultipartFile.fromPath('file', image.path));

    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Cloudinary upload failed: ${response.body}');
    }

    final decoded = jsonDecode(response.body);
    final url = decoded is Map<String, dynamic>
        ? decoded['secure_url'] as String?
        : null;

    if (url == null || url.trim().isEmpty) {
      throw Exception('Cloudinary upload failed: secure_url missing.');
    }

    return url.trim();
  }
}