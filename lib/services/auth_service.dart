import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  CollectionReference get _usersRef => _firestore.collection('users');

  Future<void> _ensureTurkishLanguage() async {
    try {
      await _auth.setLanguageCode('tr');
    } catch (_) {
      // Dil ayarı kritik değil; sessizce devam et.
    }
  }

  Future<void> ensureUserDocument(
    User user, {
    String? fullName,
    String? countryCode,
  }) async {
    final docRef = _usersRef.doc(user.uid);
    final snap = await docRef.get();
    if (!snap.exists) {
      final newUser = UserModel(
        uid: user.uid,
        fullName: (fullName ?? user.displayName ?? '').trim(),
        email: user.email ?? '',
        photoUrl: user.photoURL ?? '',
        createdAt: DateTime.now(),
      );
      final map = newUser.toMap();
      if (countryCode != null && countryCode.trim().isNotEmpty) {
        map['countryCode'] = countryCode.trim();
      }
      await docRef.set(map);
    } else if (countryCode != null && countryCode.trim().isNotEmpty) {
      await docRef.set(
        {'countryCode': countryCode.trim()},
        SetOptions(merge: true),
      );
    }
  }

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    if (credential.user != null) {
      await ensureUserDocument(credential.user!);
    }
    return credential;
  }

  Future<UserCredential> signUp({
    required String fullName,
    required String email,
    required String password,
    String? countryCode,
  }) async {
    await _ensureTurkishLanguage();
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user;
    if (user != null) {
      final trimmedName = fullName.trim();
      if (trimmedName.isNotEmpty) {
        await user.updateDisplayName(trimmedName);
      }
      await ensureUserDocument(
        user,
        fullName: trimmedName,
        countryCode: countryCode,
      );
    }
    return credential;
  }

  Future<void> sendPasswordResetEmail(String email) async {
    await _ensureTurkishLanguage();
    return _auth.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> sendEmailVerification([User? targetUser]) async {
    final user = targetUser ?? _auth.currentUser;
    if (user == null || user.emailVerified) return;
    await _ensureTurkishLanguage();
    await user.sendEmailVerification();
  }

  Future<bool> reloadAndCheckEmailVerified() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    await user.reload();
    return _auth.currentUser?.emailVerified ?? false;
  }

  Stream<UserModel?> streamCurrentUserProfile() {
    final user = _auth.currentUser;
    if (user == null) return Stream.value(null);
    return _usersRef.doc(user.uid).snapshots().map((doc) {
      if (!doc.exists) return null;
      return UserModel.fromFirestore(doc);
    });
  }

  Future<UserModel?> getCurrentUserProfile() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    final doc = await _usersRef.doc(user.uid).get();
    if (!doc.exists) return null;
    return UserModel.fromFirestore(doc);
  }

  Future<UserModel?> getUserProfileById(String uid) async {
    if (uid.trim().isEmpty) return null;
    final doc = await _usersRef.doc(uid).get();
    if (!doc.exists) return null;
    return UserModel.fromFirestore(doc);
  }

  Future<void> updateProfilePhoto(String photoPath) async {
    final user = _auth.currentUser;
    if (user == null) return;
    final cleanUrl = photoPath.trim();
    await _usersRef.doc(user.uid).set(
      {'photoUrl': cleanUrl},
      SetOptions(merge: true),
    );
    await user.updatePhotoURL(cleanUrl);
  }

  Future<int> saveLivingConditionsQuiz({
    required bool hasBalconyNet,
    required bool hasOtherPets,
    required bool hasDedicatedBudget,
    required bool staysAloneLongHours,
    String homeType = 'Daire',
  }) async {
    final user = _auth.currentUser;
    if (user == null) return 0;

    int score = 45;
    if (hasBalconyNet) score += 25;
    if (hasDedicatedBudget) score += 20;
    if (!staysAloneLongHours) score += 10;
    if (score > 100) score = 100;

    await _usersRef.doc(user.uid).set(
      {
        'homeType': homeType,
        'hasBalconyNet': hasBalconyNet,
        'hasOtherPets': hasOtherPets,
        'livingQuizCompleted': true,
        'livingScore': score,
      },
      SetOptions(merge: true),
    );

    return score;
  }

  Future<void> signOut() => _auth.signOut();
}