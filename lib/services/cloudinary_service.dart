import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class CloudinaryService {
  static const _cloudName = 'xhvivyig';
  static const _uploadPreset = 'stylenest_products';

  /// Uploads an image to Cloudinary.
  /// Returns the secure image URL, or null if the upload fails.
  static Future<String?> uploadImage(File file) async {
    final uri = Uri.parse(
        'https://api.cloudinary.com/v1_1/$_cloudName/image/upload');

    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = _uploadPreset
      ..files.add(await http.MultipartFile.fromPath('file', file.path));

    final response = await request.send();
    final body = await response.stream.bytesToString();

    if (response.statusCode == 200) {
      return jsonDecode(body)['secure_url'] as String?;
    }

    // Shows the reason in the Debug Console if the upload fails.
    debugPrint('Cloudinary upload failed (${response.statusCode}): $body');
    return null;
  }
}