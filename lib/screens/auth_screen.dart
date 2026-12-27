import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
  );
  static const int _maxEmailLength = 120;
  static const int _maxNameLength = 60;
  static const int _maxUsernameLength = 30;
  static const Duration _resetCooldown = Duration(seconds: 30);

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = AuthService();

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
  String? _infoMessage;
  DateTime? _lastResetRequestAt;

  @override
  void dispose() {
    _loginIdentifierController.dispose();
    _usernameController.dispose();
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String _formatAuthError(FirebaseAuthException e) {
    // OWASP: Ham Firebase hata mesajlarını dışarı sızdırma, genel mesaj döndür.
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
      case 'user-disabled':
        return 'Kullanıcı adı/e-posta veya şifre hatalı.';
      case 'invalid-email':
        return 'Geçerli bir e-posta adresi gir.';
      case 'email-already-in-use':
        return 'Bu bilgilerle kayıt tamamlanamadı. Zaten hesabın varsa giriş yapmayı dene.';
      case 'weak-password':
        return 'Şifre en az 8 karakter olmalı ve harf ile rakam içermeli.';
      case 'too-many-requests':
        return 'Çok fazla deneme yapıldı. Lütfen biraz bekleyip tekrar dene.';
      case 'network-request-failed':
        return 'İnternet bağlantını kontrol edip tekrar dene.';
      default:
        return 'İşlem şu anda tamamlanamadı. Lütfen daha sonra tekrar dene.';
    }
  }

  bool _isValidPassword(String password) {
    if (password.length < 8) return false;
    final hasLetter = RegExp(r'[A-Za-z]').hasMatch(password);
    final hasDigit = RegExp(r'\d').hasMatch(password);
    return hasLetter && hasDigit;
  }

  Future<String?> _resolveEmailForLogin(String identifier) async {
    final clean = identifier.trim();
    if (clean.isEmpty || clean.length > _maxEmailLength) return null;

    if (clean.contains('@')) {
      return _emailRegex.hasMatch(clean) ? clean.toLowerCase() : null;
    }

    final normalizedUsername = UserModel.normalizeUsername(clean);
    if (normalizedUsername.isEmpty ||
        normalizedUsername.length > _maxUsernameLength) {
      return null;
    }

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

  Future<void> _showForgotPasswordDialog() async {
    final resetController = TextEditingController(
      text: _loginIdentifierController.text.trim(),
    );
    bool isSending = false;
    String? dialogError;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: AppTheme.creamBackground,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Text(
                'Şifremi Unuttum',
                style: TextStyle(
                  color: AppTheme.deepPlum,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Kayıtlı e-posta adresini veya kullanıcı adını gir; uygunsa şifre sıfırlama bağlantısı gönderelim.',
                    style: TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: resetController,
                    maxLength: _maxEmailLength,
                    keyboardType: TextInputType.emailAddress,
                    enabled: !isSending,
                    decoration: const InputDecoration(
                      labelText: 'Kullanıcı adı veya e-posta',
                      counterText: '',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                  ),
                  if (dialogError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      dialogError!,
                      style: const TextStyle(
                        color: Colors.redAccent,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isSending
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: const Text('İptal'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(110, 42),
                  ),
                  onPressed: isSending
                      ? null
                      : () async {
                          final now = DateTime.now();
                          if (_lastResetRequestAt != null) {
                            final elapsed = now.difference(_lastResetRequestAt!);
                            if (elapsed < _resetCooldown) {
                              final waitSec =
                                  (_resetCooldown - elapsed).inSeconds + 1;
                              setDialogState(() {
                                dialogError =
                                    'Çok sık deneme yaptın. Lütfen $waitSec saniye bekle.';
                              });
                              return;
                            }
                          }

                          final rawInput = resetController.text.trim();
                          if (rawInput.isEmpty) {
                            setDialogState(() {
                              dialogError =
                                  'Lütfen kullanıcı adı veya e-posta gir.';
                            });
                            return;
                          }

                          setDialogState(() {
                            isSending = true;
                            dialogError = null;
                          });

                          _lastResetRequestAt = now;

                          try {
                            final email = await _resolveEmailForLogin(rawInput);
                            if (email != null && email.isNotEmpty) {
                              await _authService.sendPasswordResetEmail(email);
                            }
                            // OWASP User Enumeration Koruması:
                            // Hesap olsun veya olmasın aynı nötr mesajı göster.
                            if (!dialogContext.mounted) return;
                            Navigator.of(dialogContext).pop();

                            if (!mounted) return;
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Eğer bu bilgiyle kayıtlı bir hesap varsa şifre sıfırlama bağlantısı gönderildi.',
                                ),
                              ),
                            );
                          } on FirebaseAuthException catch (e) {
                            if (e.code == 'too-many-requests' ||
                                e.code == 'network-request-failed') {
                              setDialogState(() {
                                dialogError = _formatAuthError(e);
                                isSending = false;
                              });
                              return;
                            }
                            // Diğer durumlarda da enumeration sızıntısını önle.
                            if (!dialogContext.mounted) return;
                            Navigator.of(dialogContext).pop();
                            if (!mounted) return;
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Eğer bu bilgiyle kayıtlı bir hesap varsa şifre sıfırlama bağlantısı gönderildi.',
                                ),
                              ),
                            );
                          } catch (_) {
                            setDialogState(() {
                              dialogError =
                                  'İşlem şu anda tamamlanamadı. Lütfen tekrar dene.';
                              isSending = false;
                            });
                          }
                        },
                  child: isSending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Gönder'),
                ),
              ],
            );
          },
        );
      },
    );

    resetController.dispose();
  }

  Future<void> _showVerificationRequiredDialog(User user) async {
    bool isResending = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: AppTheme.creamBackground,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Text(
                'E-posta Doğrulaması Gerekli',
                style: TextStyle(
                  color: AppTheme.deepPlum,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: Text(
                'Devam etmek için ${user.email ?? 'e-posta'} adresine gönderdiğimiz doğrulama bağlantısına tıkla. Spam/Gereksiz klasörünü de kontrol etmeyi unutma.',
                style: const TextStyle(fontSize: 14),
              ),
              actions: [
                TextButton(
                  onPressed: isResending
                      ? null
                      : () async {
                          setDialogState(() => isResending = true);
                          try {
                            await _authService.sendEmailVerification(user);
                            if (mounted) {
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Doğrulama bağlantısı tekrar gönderildi.',
                                  ),
                                ),
                              );
                            }
                          } catch (_) {
                            if (mounted) {
                              ScaffoldMessenger.of(this.context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Bağlantı şu an gönderilemedi. Biraz bekleyip tekrar dene.',
                                  ),
                                ),
                              );
                            }
                          } finally {
                            if (dialogContext.mounted) {
                              setDialogState(() => isResending = false);
                            }
                          }
                        },
                  child: isResending
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Tekrar Gönder'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(96, 40),
                  ),
                  onPressed: isResending
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: const Text('Tamam'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _submitLogin() async {
    final identifier = _loginIdentifierController.text.trim();
    final password = _passwordController.text;

    if (identifier.isEmpty || password.isEmpty) {
      setState(() {
        _errorMessage = 'Kullanıcı adı/e-posta ve şifre gerekli.';
        _infoMessage = null;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    try {
      final email = await _resolveEmailForLogin(identifier);
      if (email == null || email.isEmpty) {
        throw FirebaseAuthException(code: 'invalid-credential');
      }

      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = credential.user;
      if (user != null) {
        await user.reload();
        final refreshedUser = _auth.currentUser;
        if (refreshedUser != null && !refreshedUser.emailVerified) {
          if (mounted) {
            await _showVerificationRequiredDialog(refreshedUser);
          }
          await _auth.signOut();
          return;
        }
        await _authService.ensureUserDocument(user);
      }

      if (!mounted) return;
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = _formatAuthError(e);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Giriş sırasında bir hata oluştu. Lütfen tekrar dene.';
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
    final email = _emailController.text.trim().toLowerCase();
    final password = _passwordController.text;

    if (username.length < 3 || username.length > _maxUsernameLength) {
      setState(() {
        _errorMessage =
            'Kullanıcı adı 3–$_maxUsernameLength karakter olmalı (harf, rakam, . veya _).';
        _infoMessage = null;
      });
      return;
    }
    if (fullName.isEmpty || fullName.length > _maxNameLength) {
      setState(() {
        _errorMessage = 'Lütfen geçerli bir ad soyad gir.';
        _infoMessage = null;
      });
      return;
    }
    if (email.isEmpty ||
        email.length > _maxEmailLength ||
        !_emailRegex.hasMatch(email)) {
      setState(() {
        _errorMessage = 'Geçerli bir e-posta adresi gir.';
        _infoMessage = null;
      });
      return;
    }
    if (!_isValidPassword(password)) {
      setState(() {
        _errorMessage =
            'Şifre en az 8 karakter olmalı ve en az bir harf ile bir rakam içermeli.';
        _infoMessage = null;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    try {
      final existingUsername =
          await _firestore.collection('usernames').doc(username).get();
      if (existingUsername.exists) {
        if (!mounted) return;
        setState(() {
          _errorMessage = 'Bu kullanıcı adı şu an kullanılamıyor.';
          _isLoading = false;
        });
        return;
      }

      final cred = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = cred.user!;
      final uid = user.uid;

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

      await user.updateDisplayName(username);
      await _authService.sendEmailVerification(user);
      await _auth.signOut();

      if (!mounted) return;
      setState(() {
        _isRegisterMode = false;
        _passwordController.clear();
        _loginIdentifierController.text = email;
        _infoMessage =
            'Hesabın oluşturuldu! Giriş yapmadan önce e-posta adresine gönderdiğimiz doğrulama bağlantısına tıkla.';
      });
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = _formatAuthError(e);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Kayıt sırasında bir hata oluştu. Lütfen tekrar dene.';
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
      appBar: Navigator.of(context).canPop()
          ? AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
            )
          : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 260),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: Image.asset(
                          'assets/images/miyelo_hero.png',
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => Container(
                            decoration: BoxDecoration(
                              color: AppTheme.pastelPink.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(24),
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.pets,
                              size: 56,
                              color: AppTheme.deepPlum,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                if (_infoMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.softLavender.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _infoMessage!,
                      style: const TextStyle(color: AppTheme.deepPlum),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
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
                    maxLength: _maxEmailLength,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Kullanıcı adı veya e-posta',
                      counterText: '',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                ] else ...[
                  TextField(
                    controller: _usernameController,
                    maxLength: _maxUsernameLength,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Kullanıcı adı',
                      hintText: 'ornek_kullanici',
                      counterText: '',
                      prefixIcon: Icon(Icons.alternate_email),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _fullNameController,
                    maxLength: _maxNameLength,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Ad Soyad',
                      counterText: '',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _emailController,
                    maxLength: _maxEmailLength,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'E-posta',
                      counterText: '',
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
                    labelText: _isRegisterMode
                        ? 'Şifre (en az 8 karakter, harf ve rakam)'
                        : 'Şifre',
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
                if (!_isRegisterMode)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _isLoading ? null : _showForgotPasswordDialog,
                      child: const Text(
                        'Şifremi Unuttum',
                        style: TextStyle(color: AppTheme.deepPlum),
                      ),
                    ),
                  )
                else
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
                            _infoMessage = null;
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