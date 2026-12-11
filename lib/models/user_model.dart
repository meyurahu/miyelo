import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String fullName;
  final String username;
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
    this.username = '',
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

  static String normalizeUsername(
    String? rawUsername, {
    String? fallbackFullName,
    String? fallbackEmail,
    String? fallbackUid,
  }) {
    String cleanHandle(String input) {
      final lower = input
          .toLowerCase()
          .replaceAll('@', '')
          .replaceAll('ç', 'c')
          .replaceAll('ğ', 'g')
          .replaceAll('ı', 'i')
          .replaceAll('ö', 'o')
          .replaceAll('ş', 's')
          .replaceAll('ü', 'u');
      return lower.replaceAll(RegExp(r'[^a-z0-9._]'), '');
    }

    final fromUsername = cleanHandle(rawUsername ?? '');
    if (fromUsername.isNotEmpty) return fromUsername;

    final fromName = cleanHandle(fallbackFullName ?? '');
    if (fromName.isNotEmpty) return fromName;

    final emailPart = (fallbackEmail ?? '').split('@').first;
    final fromEmail = cleanHandle(emailPart);
    if (fromEmail.isNotEmpty) return fromEmail;

    final uidPart = cleanHandle((fallbackUid ?? '').takePrefix(6));
    return uidPart.isNotEmpty ? 'miyelo_$uidPart' : 'miyelo_uye';
  }

  String get effectiveUsername => normalizeUsername(
        username,
        fallbackFullName: fullName,
        fallbackEmail: email,
        fallbackUid: uid,
      );

  String get formattedHandle => '@$effectiveUsername';

  UserModel copyWith({
    String? fullName,
    String? username,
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
      username: username ?? this.username,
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
    final fullName = (data['fullName'] ?? '').toString();
    final email = (data['email'] ?? '').toString();
    final rawUsername = (data['username'] ?? '').toString();

    return UserModel(
      uid: doc.id,
      fullName: fullName,
      username: normalizeUsername(
        rawUsername,
        fallbackFullName: fullName,
        fallbackEmail: email,
        fallbackUid: doc.id,
      ),
      email: email,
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
      'username': effectiveUsername,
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

extension on String {
  String takePrefix(int length) {
    if (length <= 0 || isEmpty) return '';
    return this.length <= length ? this : substring(0, length);
  }
}