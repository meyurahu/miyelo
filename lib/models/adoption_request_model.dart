import 'package:cloud_firestore/cloud_firestore.dart';

class AdoptionRequestModel {
  final String id;
  final String catId;
  final String catName;
  final String catPhotoUrl;
  final String adopterId;
  final String adopterName;
  final String ownerId;
  final String status; // 'pending', 'approved', 'rejected', 'completed'
  final String message;
  final String livingConditionsNote;
  final DateTime createdAt;
  final DateTime updatedAt;

  const AdoptionRequestModel({
    required this.id,
    required this.catId,
    required this.catName,
    required this.catPhotoUrl,
    required this.adopterId,
    required this.adopterName,
    required this.ownerId,
    this.status = 'pending',
    required this.message,
    this.livingConditionsNote = '',
    required this.createdAt,
    required this.updatedAt,
  });

  factory AdoptionRequestModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return AdoptionRequestModel(
      id: doc.id,
      catId: data['catId'] as String? ?? '',
      catName: data['catName'] as String? ?? '',
      catPhotoUrl: data['catPhotoUrl'] as String? ?? '',
      adopterId: data['adopterId'] as String? ?? '',
      adopterName: data['adopterName'] as String? ?? '',
      ownerId: data['ownerId'] as String? ?? '',
      status: data['status'] as String? ?? 'pending',
      message: data['message'] as String? ?? '',
      livingConditionsNote: data['livingConditionsNote'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'catId': catId,
      'catName': catName,
      'catPhotoUrl': catPhotoUrl,
      'adopterId': adopterId,
      'adopterName': adopterName,
      'ownerId': ownerId,
      'status': status,
      'message': message,
      'livingConditionsNote': livingConditionsNote,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }
}