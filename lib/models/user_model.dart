import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String fullName;
  final String email;
  final String photoUrl;
  final String city;
  final String district;
  final String homeType;
  final bool hasBalconyNet;
  final bool hasOtherPets;
  final bool livingQuizCompleted;
  final int livingScore;
  final DateTime createdAt;

  const UserModel({
    required this.uid,
    required this.fullName,
    required this.email,
    this.photoUrl = '',
    this.city = 'İstanbul',
    this.district = 'Ataşehir',
    this.homeType = 'Daire',
    this.hasBalconyNet = false,
    this.hasOtherPets = false,
    this.livingQuizCompleted = false,
    this.livingScore = 0,
    required this.createdAt,
  });

  UserModel copyWith({
    String? fullName,
    String? email,
    String? photoUrl,
    String? city,
    String? district,
    String? homeType,
    bool? hasBalconyNet,
    bool? hasOtherPets,
    bool? livingQuizCompleted,
    int? livingScore,
  }) {
    return UserModel(
      uid: uid,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      photoUrl: photoUrl ?? this.photoUrl,
      city: city ?? this.city,
      district: district ?? this.district,
      homeType: homeType ?? this.homeType,
      hasBalconyNet: hasBalconyNet ?? this.hasBalconyNet,
      hasOtherPets: hasOtherPets ?? this.hasOtherPets,
      livingQuizCompleted: livingQuizCompleted ?? this.livingQuizCompleted,
      livingScore: livingScore ?? this.livingScore,
      createdAt: createdAt,
    );
  }

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final raw = doc.data();
    final data = raw is Map<String, dynamic> ? raw : const <String, dynamic>{};
    final ts = data['createdAt'];

    return UserModel(
      uid: doc.id,
      fullName: (data['fullName'] ?? '').toString(),
      email: (data['email'] ?? '').toString(),
      photoUrl: (data['photoUrl'] ?? '').toString(),
      city: (data['city'] ?? 'İstanbul').toString(),
      district: (data['district'] ?? 'Ataşehir').toString(),
      homeType: (data['homeType'] ?? 'Daire').toString(),
      hasBalconyNet: data['hasBalconyNet'] == true,
      hasOtherPets: data['hasOtherPets'] == true,
      livingQuizCompleted: data['livingQuizCompleted'] == true,
      livingScore: (data['livingScore'] is num)
          ? (data['livingScore'] as num).toInt()
          : 0,
      createdAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'fullName': fullName,
      'email': email,
      'photoUrl': photoUrl,
      'city': city,
      'district': district,
      'homeType': homeType,
      'hasBalconyNet': hasBalconyNet,
      'hasOtherPets': hasOtherPets,
      'livingQuizCompleted': livingQuizCompleted,
      'livingScore': livingScore,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}