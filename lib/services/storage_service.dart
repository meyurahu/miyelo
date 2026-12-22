import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class StorageService {
  static const String _cloudName = 'a9fyvplj';
  static const String _uploadPreset = 'miyelo_unsigned';

  Future<String> uploadImage({
    required File file,
    required String folder,
    required String ownerId,
  }) async {
    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/$_cloudName/image/upload',
    );

    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = _uploadPreset
      ..fields['folder'] = '$folder/$ownerId'
      ..files.add(await http.MultipartFile.fromPath('file', file.path));

    final streamedResponse = await request.send();
    final responseBody = await streamedResponse.stream.bytesToString();

    if (streamedResponse.statusCode != 200 &&
        streamedResponse.statusCode != 201) {
      throw Exception(
        'Görsel yüklenemedi (${streamedResponse.statusCode}): $responseBody',
      );
    }

    final data = jsonDecode(responseBody) as Map<String, dynamic>;
    final secureUrl = data['secure_url']?.toString() ?? '';
    if (secureUrl.isEmpty) {
      throw Exception('Cloudinary secure_url döndürmedi.');
    }
    return secureUrl;
  }
}