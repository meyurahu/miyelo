import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/user_model.dart';
import '../theme/app_theme.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final TextEditingController _loginIdentifierController =
      TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isRegisterMode = false;
  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    _loginIdentifierController.dispose();
    _usernameController.dispose();
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<String?> _resolveEmailForLogin(String identifier) async {
    final clean = identifier.trim();
    if (clean.contains('@')) {
      return clean;
    }

    final normalizedUsername = UserModel.normalizeUsername(clean);
    if (normalizedUsername.isEmpty) return null;

    final usernameSnap = await _firestore
        .collection('usernames')
        .doc(normalizedUsername)
        .get();
    final mapEmail = (usernameSnap.data()?['email'] ?? '').toString().trim();
    if (mapEmail.isNotEmpty) {
      return mapEmail;
    }

    final usersQuery = await _firestore
        .collection('users')
        .where('username', isEqualTo: normalizedUsername)
        .limit(1)
        .get();
    if (usersQuery.docs.isNotEmpty) {
      final userEmail =
          (usersQuery.docs.first.data()['email'] ?? '').toString().trim();
      if (userEmail.isNotEmpty) {
        return userEmail;
      }
    }

    return null;
  }

  Future<void> _submitLogin() async {
    final identifier = _loginIdentifierController.text.trim();
    final password = _passwordController.text;

    if (identifier.isEmpty || password.isEmpty) {
      setState(() => _errorMessage = 'Kullanıcı adı/e-posta ve şifre gerekli.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final email = await _resolveEmailForLogin(identifier);
      if (email == null || email.isEmpty) {
        throw FirebaseAuthException(
          code: 'user-not-found',
          message: 'Bu kullanıcı adına kayıtlı hesap bulunamadı.',
        );
      }

      await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      setState(() {
        _errorMessage = e.message ?? 'Giriş yapılamadı.';
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Giriş sırasında hata oluştu: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _submitRegister() async {
    final rawUsername = _usernameController.text.trim();
    final username = UserModel.normalizeUsername(rawUsername);
    final fullName = _fullNameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (username.length < 3) {
      setState(() {
        _errorMessage = 'Kullanıcı adı en az 3 karakter olmalı (harf, rakam, . veya _).';
      });
      return;
    }
    if (fullName.isEmpty) {
      setState(() => _errorMessage = 'Lütfen ad soyad gir.');
      return;
    }
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _errorMessage = 'Geçerli bir e-posta adresi gir.');
      return;
    }
    if (password.length < 6) {
      setState(() => _errorMessage = 'Şifre en az 6 karakter olmalı.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final existingUsername =
          await _firestore.collection('usernames').doc(username).get();
      if (existingUsername.exists) {
        setState(() {
          _errorMessage = '@$username kullanıcı adı zaten alınmış.';
          _isLoading = false;
        });
        return;
      }

      final cred = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final uid = cred.user!.uid;

      final profile = UserModel(
        uid: uid,
        fullName: fullName,
        username: username,
        email: email,
        createdAt: DateTime.now(),
      );

      final batch = _firestore.batch();
      batch.set(_firestore.collection('users').doc(uid), profile.toMap());
      batch.set(_firestore.collection('usernames').doc(username), {
        'uid': uid,
        'username': username,
        'email': email,
        'createdAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();

      await cred.user?.updateDisplayName(username);
    } on FirebaseAuthException catch (e) {
      setState(() {
        _errorMessage = e.message ?? 'Kayıt oluşturulamadı.';
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'Kayıt sırasında hata oluştu: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'miyelo',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.deepPlum,
                  ),
                ),
                const SizedBox(height: 28),
                if (_errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (!_isRegisterMode) ...[
                  TextField(
                    controller: _loginIdentifierController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Kullanıcı adı veya e-posta',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                ] else ...[
                  TextField(
                    controller: _usernameController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Kullanıcı adı',
                      hintText: 'ornek_kullanici',
                      prefixIcon: Icon(Icons.alternate_email),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _fullNameController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Ad Soyad',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'E-posta',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) =>
                      _isRegisterMode ? _submitRegister() : _submitLogin(),
                  decoration: InputDecoration(
                    labelText: 'Şifre',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off
                            : Icons.visibility,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _isLoading
                      ? null
                      : (_isRegisterMode ? _submitRegister : _submitLogin),
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(_isRegisterMode ? 'Kayıt Ol' : 'Giriş Yap'),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _isLoading
                      ? null
                      : () {
                          setState(() {
                            _isRegisterMode = !_isRegisterMode;
                            _errorMessage = null;
                          });
                        },
                  child: Text(
                    _isRegisterMode
                        ? 'Zaten hesabın var mı? Giriş yap'
                        : 'Hesabın yok mu? Kayıt ol',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}