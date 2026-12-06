import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String fullName;
  final String email;
  final String countryCode;
  final String phone;
  final String city;
  final String district;
  final String role; // 'both', 'adopter', 'owner_or_shelter'
  final String homeType;
  final bool hasBalconyNet; // Kedi filesi var mı
  final bool hasOtherPets;
  final bool livingQuizCompleted;
  final int livingScore; // Ev koşulları puanlama skoru (0 - 100)
  final String? photoUrl;
  final DateTime createdAt;

  const UserModel({
    required this.uid,
    required this.fullName,
    required this.email,
    this.countryCode = '+90',
    required this.phone,
    required this.city,
    required this.district,
    this.role = 'both',
    this.homeType = 'Daire',
    this.hasBalconyNet = false,
    this.hasOtherPets = false,
    this.livingQuizCompleted = false,
    this.livingScore = 0,
    this.photoUrl,
    required this.createdAt,
  });

  String get fullPhone => '$countryCode ${phone.trim()}'.trim();

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return UserModel(
      uid: doc.id,
      fullName: data['fullName'] as String? ?? '',
      email: data['email'] as String? ?? '',
      countryCode: data['countryCode'] as String? ?? '+90',
      phone: data['phone'] as String? ?? '',
      city: data['city'] as String? ?? '',
      district: data['district'] as String? ?? '',
      role: data['role'] as String? ?? 'both',
      homeType: data['homeType'] as String? ?? 'Daire',
      hasBalconyNet: data['hasBalconyNet'] as bool? ?? false,
      hasOtherPets: data['hasOtherPets'] as bool? ?? false,
      livingQuizCompleted: data['livingQuizCompleted'] as bool? ?? false,
      livingScore: (data['livingScore'] as num?)?.toInt() ?? 0,
      photoUrl: data['photoUrl'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'fullName': fullName,
      'email': email,
      'countryCode': countryCode,
      'phone': phone,
      'city': city,
      'district': district,
      'role': role,
      'homeType': homeType,
      'hasBalconyNet': hasBalconyNet,
      'hasOtherPets': hasOtherPets,
      'livingQuizCompleted': livingQuizCompleted,
      'livingScore': livingScore,
      'photoUrl': photoUrl,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}