import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  Future<String> uploadImage({
    required File file,
    required String folder,
    required String ownerId,
  }) async {
    try {
      final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
      final ref = _storage.ref().child('$folder/$ownerId/$fileName');
      final task = await ref.putFile(file);
      return await task.ref.getDownloadURL();
    } catch (_) {
      // Storage kuralı veya bağlantısı hazır değilse yerel yolu korur
      return file.path;
    }
  }
}