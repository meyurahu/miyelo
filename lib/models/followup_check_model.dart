import 'package:cloud_firestore/cloud_firestore.dart';

class FollowupCheckModel {
  final String id;
  final String adoptionRequestId;
  final String catId;
  final String adopterId;
  final String ownerId;
  final int dayMilestone; // 7, 30 veya 90
  final String status; // 'scheduled', 'submitted', 'reviewed'
  final String healthNote;
  final String? photoUrl;
  final DateTime dueDate;
  final DateTime? submittedAt;

  const FollowupCheckModel({
    required this.id,
    required this.adoptionRequestId,
    required this.catId,
    required this.adopterId,
    required this.ownerId,
    required this.dayMilestone,
    this.status = 'scheduled',
    this.healthNote = '',
    this.photoUrl,
    required this.dueDate,
    this.submittedAt,
  });

  factory FollowupCheckModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return FollowupCheckModel(
      id: doc.id,
      adoptionRequestId: data['adoptionRequestId'] as String? ?? '',
      catId: data['catId'] as String? ?? '',
      adopterId: data['adopterId'] as String? ?? '',
      ownerId: data['ownerId'] as String? ?? '',
      dayMilestone: (data['dayMilestone'] as num?)?.toInt() ?? 7,
      status: data['status'] as String? ?? 'scheduled',
      healthNote: data['healthNote'] as String? ?? '',
      photoUrl: data['photoUrl'] as String?,
      dueDate: (data['dueDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      submittedAt: (data['submittedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'adoptionRequestId': adoptionRequestId,
      'catId': catId,
      'adopterId': adopterId,
      'ownerId': ownerId,
      'dayMilestone': dayMilestone,
      'status': status,
      'healthNote': healthNote,
      'photoUrl': photoUrl,
      'dueDate': Timestamp.fromDate(dueDate),
      'submittedAt':
          submittedAt != null ? Timestamp.fromDate(submittedAt!) : null,
    };
  }
}