import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class StorageService {
  static const String _cloudName = 'a9fyvplj';
  static const String _uploadPreset = 'miyelo_unsigned';

  // OWASP: Maksimum 5 MB dosya boyutu sınırı
  static const int _maxFileSizeBytes = 5 * 1024 * 1024;
  static const Duration _uploadTimeout = Duration(seconds: 30);

  static const Set<String> _allowedExtensions = {
    'jpg',
    'jpeg',
    'png',
    'webp',
    'heic',
  };

  static final RegExp _safeSegmentRegex = RegExp(r'[^a-zA-Z0-9_\-]');

  String _sanitizeSegment(String input, {required String fallback}) {
    final cleaned = input.trim().replaceAll(_safeSegmentRegex, '');
    return cleaned.isEmpty ? fallback : cleaned;
  }

  Future<String> uploadImage({
    required File file,
    required String folder,
    required String ownerId,
  }) async {
    if (!await file.exists()) {
      throw Exception('Seçilen görsel bulunamadı.');
    }

    final fileSize = await file.length();
    if (fileSize <= 0) {
      throw Exception('Seçilen görsel geçersiz.');
    }
    if (fileSize > _maxFileSizeBytes) {
      throw Exception('Görsel boyutu en fazla 5 MB olabilir.');
    }

    final extension = file.path.split('.').last.toLowerCase();
    if (!_allowedExtensions.contains(extension)) {
      throw Exception(
        'Sadece JPG, PNG, WEBP veya HEIC formatında görsel yükleyebilirsin.',
      );
    }

    final safeFolder = _sanitizeSegment(folder, fallback: 'uploads');
    final safeOwnerId = _sanitizeSegment(ownerId, fallback: 'anonymous');

    final uri = Uri.parse(
      'https://api.cloudinary.com/v1_1/$_cloudName/image/upload',
    );

    final request = http.MultipartRequest('POST', uri)
      ..fields['upload_preset'] = _uploadPreset
      ..fields['folder'] = '$safeFolder/$safeOwnerId'
      ..files.add(await http.MultipartFile.fromPath('file', file.path));

    try {
      final streamedResponse = await request.send().timeout(_uploadTimeout);
      final responseBody =
          await streamedResponse.stream.bytesToString().timeout(_uploadTimeout);

      if (streamedResponse.statusCode != 200 &&
          streamedResponse.statusCode != 201) {
        // OWASP: Ham sunucu yanıtını (responseBody) kullanıcıya sızdırma.
        throw Exception('Görsel yüklenemedi. Lütfen tekrar dene.');
      }

      final data = jsonDecode(responseBody) as Map<String, dynamic>;
      final secureUrl = (data['secure_url'] ?? '').toString().trim();
      if (secureUrl.isEmpty || !secureUrl.startsWith('https://')) {
        throw Exception('Görsel bağlantısı doğrulanamadı.');
      }

      return secureUrl;
    } on TimeoutException {
      throw Exception('Yükleme zaman aşımına uğradı. Bağlantını kontrol et.');
    } on SocketException {
      throw Exception('İnternet bağlantını kontrol edip tekrar dene.');
    }
  }
}