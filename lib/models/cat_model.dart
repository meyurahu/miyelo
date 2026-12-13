import 'package:cloud_firestore/cloud_firestore.dart';

class CatModel {
  final String id;
  final String name;
  final int ageMonths;
  final String gender; // 'Erkek' veya 'Dişi'
  final String breed; // Örn: 'Tekir', 'Sarman', 'Van Kedisi'
  final String city;
  final String district;
  final bool isVaccinated;
  final bool isNeutered;
  final List<String> temperament; // Örn: ['Oyuncu', 'Uysal', 'Çocuklarla İyi']
  final String description;
  final List<String> photoUrls;
  final String ownerId;
  final String ownerName;
  final String status; // 'available', 'pending', 'adopted'
  final DateTime createdAt;

  const CatModel({
    required this.id,
    required this.name,
    required this.ageMonths,
    required this.gender,
    required this.breed,
    required this.city,
    required this.district,
    required this.isVaccinated,
    required this.isNeutered,
    required this.temperament,
    required this.description,
    required this.photoUrls,
    required this.ownerId,
    this.ownerName = '',
    this.status = 'available',
    required this.createdAt,
  });

  factory CatModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return CatModel(
      id: doc.id,
      name: data['name'] as String? ?? '',
      ageMonths: (data['ageMonths'] as num?)?.toInt() ?? 0,
      gender: data['gender'] as String? ?? 'Bilinmiyor',
      breed: data['breed'] as String? ?? 'Melez / Tekir',
      city: data['city'] as String? ?? '',
      district: data['district'] as String? ?? '',
      isVaccinated: data['isVaccinated'] as bool? ?? false,
      isNeutered: data['isNeutered'] as bool? ?? false,
      temperament: List<String>.from(data['temperament'] ?? const []),
      description: data['description'] as String? ?? '',
      photoUrls: List<String>.from(data['photoUrls'] ?? const []),
      ownerId: data['ownerId'] as String? ?? '',
      ownerName: (data['ownerName'] as String? ?? '').trim(),
      status: data['status'] as String? ?? 'available',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'ageMonths': ageMonths,
      'gender': gender,
      'breed': breed,
      'city': city,
      'district': district,
      'isVaccinated': isVaccinated,
      'isNeutered': isNeutered,
      'temperament': temperament,
      'description': description,
      'photoUrls': photoUrls,
      'ownerId': ownerId,
      if (ownerName.trim().isNotEmpty) 'ownerName': ownerName.trim(),
      'status': status,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}