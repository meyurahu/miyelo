import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  Future<UserModel?> getCurrentUserProfile() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    final doc = await _firestore.collection('users').doc(user.uid).get();
    if (!doc.exists) return null;
    return UserModel.fromFirestore(doc);
  }

  Stream<UserModel?> streamCurrentUserProfile() {
    final user = _auth.currentUser;
    if (user == null) return const Stream.empty();

    return _firestore
        .collection('users')
        .doc(user.uid)
        .snapshots()
        .map((doc) => doc.exists ? UserModel.fromFirestore(doc) : null);
  }

  Future<UserModel> signUp({
    required String fullName,
    required String email,
    required String password,
    String countryCode = '+90',
    required String phone,
    required String city,
    required String district,
    String role = 'both',
    String homeType = 'Daire',
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final uid = credential.user!.uid;
    final newUser = UserModel(
      uid: uid,
      fullName: fullName.trim(),
      email: email.trim(),
      countryCode: countryCode.trim(),
      phone: phone.trim(),
      city: city.trim(),
      district: district.trim(),
      role: role,
      homeType: homeType,
      createdAt: DateTime.now(),
    );

    await _firestore.collection('users').doc(uid).set(newUser.toMap());
    return newUser;
  }

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) {
    return _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> sendPasswordResetEmail(String email) {
    return _auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<int> saveLivingConditionsQuiz({
    required bool hasBalconyNet,
    required bool hasOtherPets,
    required bool hasDedicatedBudget,
    required bool staysAloneLongHours,
  }) async {
    final user = _auth.currentUser;
    if (user == null) return 0;

    int score = 40; // Temel profil puanı
    if (hasBalconyNet) score += 25;
    if (hasDedicatedBudget) score += 20;
    if (!staysAloneLongHours) score += 10;
    if (!hasOtherPets) score += 5;

    await _firestore.collection('users').doc(user.uid).update({
      'hasBalconyNet': hasBalconyNet,
      'hasOtherPets': hasOtherPets,
      'livingQuizCompleted': true,
      'livingScore': score,
    });

    return score;
  }

  Future<void> signOut() {
    return _auth.signOut();
  }
}