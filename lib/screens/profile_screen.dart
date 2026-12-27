import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/cat_model.dart';
import '../models/post_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../utils/user_profile_navigation.dart';
import '../widgets/guest_gate_card.dart';
import '../widgets/living_score_badge.dart';
import 'adoption_requests_screen.dart';
import 'cat_detail_screen.dart';
import 'direct_chat_screen.dart';
import 'followup_checks_screen.dart';

class ProfileScreen extends StatefulWidget {
  final UserModel? profile;
  final VoidCallback onOpenQuiz;

  const ProfileScreen({
    super.key,
    required this.profile,
    required this.onOpenQuiz,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();
  final StorageService _storageService = StorageService();
  final ImagePicker _picker = ImagePicker();

  bool _isUpdatingPhoto = false;
  String? _overrideUsername;
  int _selectedTabIndex = 0; // 0: Gönderilerim, 1: İlanlarım

  String get _currentUserId => _authService.currentUser?.uid ?? '';

  String get _currentUsername {
    final overridden = (_overrideUsername ?? '').trim();
    if (overridden.isNotEmpty) {
      return UserModel.normalizeUsername(
        overridden,
        fallbackUid: _currentUserId,
      );
    }
    final fromProfile = widget.profile?.effectiveUsername.trim() ?? '';
    if (fromProfile.isNotEmpty) return fromProfile;
    return UserModel.normalizeUsername(
      _authService.currentUser?.displayName,
      fallbackEmail: _authService.currentUser?.email,
      fallbackUid: _currentUserId,
    );
  }

  String get _currentAuthorName => _currentUsername;

  DateTime _parseDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) {
      return DateTime.tryParse(value) ?? DateTime.now();
    }
    return DateTime.now();
  }

  List<String> _extractPhotoUrls(Map<String, dynamic> data) {
    final urls = <String>[];

    void addFromDynamic(dynamic raw) {
      if (raw is List) {
        for (final item in raw) {
          if (item == null) continue;
          final s = item.toString().trim();
          if (s.isNotEmpty && !urls.contains(s)) {
            urls.add(s);
          }
        }
      } else if (raw != null) {
        final s = raw.toString().trim();
        if (s.isNotEmpty && !urls.contains(s)) {
          urls.add(s);
        }
      }
    }

    addFromDynamic(data['photoUrls']);
    addFromDynamic(data['photos']);
    addFromDynamic(data['images']);
    addFromDynamic(data['photoUrl']);
    addFromDynamic(data['imageUrl']);
    addFromDynamic(data['coverUrl']);

    return urls;
  }

  Uint8List? _tryDecodeBase64Image(String value) {
    try {
      final clean =
          value.contains(',') ? value.split(',').last.trim() : value.trim();
      if (clean.length < 40) return null;
      return base64Decode(clean);
    } catch (_) {
      return null;
    }
  }

  Widget _buildCatCoverImage(
    String photoSource,
    String catName, {
    BoxFit fit = BoxFit.cover,
  }) {
    final trimmed = photoSource.trim();
    if (trimmed.isEmpty) {
      return _catPlaceholder(catName);
    }

    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return Image.network(
        trimmed,
        fit: fit,
        errorBuilder: (_, _, _) => _catPlaceholder(catName),
      );
    }

    if (trimmed.startsWith('assets/')) {
      return Image.asset(
        trimmed,
        fit: fit,
        errorBuilder: (_, _, _) => _catPlaceholder(catName),
      );
    }

    final file = File(trimmed);
    if (file.existsSync()) {
      return Image.file(
        file,
        fit: fit,
        errorBuilder: (_, _, _) => _catPlaceholder(catName),
      );
    }

    final bytes = _tryDecodeBase64Image(trimmed);
    if (bytes != null) {
      return Image.memory(
        bytes,
        fit: fit,
        errorBuilder: (_, _, _) => _catPlaceholder(catName),
      );
    }

    return _catPlaceholder(catName);
  }

  void _openDirectInbox() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const DirectInboxScreen()),
    );
  }

  void _openAdoptionRequests() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const AdoptionRequestsScreen()),
    );
  }

  void _openFollowupChecks() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const FollowupChecksScreen()),
    );
  }

  Future<void> _openFollowListSheet({
    required String title,
    required List<String> userIds,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SizedBox(
            height: 420,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.deepPlum,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(sheetContext),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: userIds.isEmpty
                      ? Center(
                          child: Text(
                            'Bu listede henüz kimse yok.',
                            style: TextStyle(
                              color: AppTheme.deepPlum.withValues(alpha: 0.7),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: userIds.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final uid = userIds[index];
                            return FutureBuilder<UserModel?>(
                              future: _authService.getUserProfileById(uid),
                              builder: (context, snap) {
                                final u = snap.data;
                                final username =
                                    u?.effectiveUsername.trim() ?? 'miyelo_uye';
                                final fullName =
                                    (u?.fullName.trim().isNotEmpty ?? false)
                                        ? u!.fullName.trim()
                                        : '@$username';

                                return ListTile(
                                  leading: _buildAvatarWidget(
                                    u?.photoUrl,
                                    radius: 20,
                                  ),
                                  title: Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          fullName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            color: AppTheme.deepPlum,
                                          ),
                                        ),
                                      ),
                                      if (u != null &&
                                          u.livingQuizCompleted) ...[
                                        const SizedBox(width: 6),
                                        LivingScoreBadge(
                                          score: u.livingScore,
                                          isCompleted: true,
                                          compact: true,
                                        ),
                                      ],
                                    ],
                                  ),
                                  subtitle: Text(
                                    '@$username',
                                    style: TextStyle(
                                      color: AppTheme.deepPlum
                                          .withValues(alpha: 0.65),
                                    ),
                                  ),
                                  trailing: const Icon(
                                    Icons.chevron_right,
                                    color: AppTheme.deepPlum,
                                  ),
                                  onTap: () {
                                    Navigator.pop(sheetContext);
                                    openUserProfileScreen(
                                      this.context,
                                      targetUserId: uid,
                                      targetUserName: username,
                                    );
                                  },
                                );
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _editBioDialog(String currentBio) async {
    if (_currentUserId.isEmpty) return;
    final bioController = TextEditingController(text: currentBio);

    final newBio = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Biyografiyi Düzenle'),
          content: TextField(
            controller: bioController,
            maxLines: 3,
            maxLength: 140,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: 'Kendinden ve patili dostlarından kısaca bahset...',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Vazgeç'),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, bioController.text.trim()),
              child: const Text('Kaydet'),
            ),
          ],
        );
      },
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 300), bioController.dispose);
    });

    if (newBio == null || newBio == currentBio) return;

    await FirebaseFirestore.instance
        .collection('users')
        .doc(_currentUserId)
        .set({'bio': newBio}, SetOptions(merge: true));

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Biyografin güncellendi.')),
    );
  }

  Future<bool> _reauthenticateCurrentUser(String currentPassword) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;

    final email = (user.email ?? '').trim();
    if (email.isEmpty) return true;

    final hasPasswordProvider = user.providerData.any(
      (info) => info.providerId == 'password',
    );
    if (!hasPasswordProvider) return true;

    if (currentPassword.isEmpty) {
      throw FirebaseAuthException(code: 'missing-password');
    }

    final credential = EmailAuthProvider.credential(
      email: email,
      password: currentPassword,
    );
    await user.reauthenticateWithCredential(credential);
    return true;
  }

  String _mapAuthError(FirebaseAuthException e, String fallback) {
    // OWASP: Ham hata mesajlarını doğrudan kullanıcıya gösterme.
    switch (e.code) {
      case 'wrong-password':
      case 'invalid-credential':
        return 'Mevcut şifre hatalı.';
      case 'missing-password':
        return 'Lütfen mevcut şifreni gir.';
      case 'email-already-in-use':
        return 'Bu e-posta adresi başka bir hesapta kullanılıyor.';
      case 'invalid-email':
        return 'Geçerli bir e-posta adresi gir.';
      case 'too-many-requests':
        return 'Çok fazla deneme yapıldı. Lütfen biraz bekle.';
      case 'requires-recent-login':
        return 'Güvenlik için çıkış yapıp tekrar giriş yaptıktan sonra dene.';
      case 'network-request-failed':
        return 'İnternet bağlantını kontrol edip tekrar dene.';
      default:
        return fallback;
    }
  }

  void _openEmailVerificationDialog() {
    final user = _authService.currentUser;
    if (user == null) return;

    bool isVerified = user.emailVerified;
    bool isSending = false;
    bool isChecking = false;
    String? statusMessage;

    showDialog<void>(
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
                'E-posta Doğrulama',
                style: TextStyle(
                  color: AppTheme.deepPlum,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        isVerified
                            ? Icons.verified_outlined
                            : Icons.mark_email_unread_outlined,
                        color: isVerified ? Colors.green : AppTheme.peachCoral,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isVerified
                              ? 'E-posta adresin doğrulanmış.'
                              : 'E-posta adresin henüz doğrulanmamış.',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppTheme.deepPlum,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    user.email ?? '',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppTheme.deepPlum.withValues(alpha: 0.75),
                    ),
                  ),
                  if (!isVerified) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'Hesabını doğrulamak için bağlantı gönder, e-postandaki linke tıkla ve ardından "Durumu Yenile" butonuna bas.',
                      style: TextStyle(fontSize: 13.5),
                    ),
                  ],
                  if (statusMessage != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      statusMessage!,
                      style: TextStyle(
                        fontSize: 13,
                        color: isVerified ? Colors.green : AppTheme.deepPlum,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: (isSending || isChecking)
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Kapat'),
                ),
                if (!isVerified) ...[
                  TextButton(
                    onPressed: (isSending || isChecking)
                        ? null
                        : () async {
                            setDialogState(() {
                              isChecking = true;
                              statusMessage = null;
                            });
                            try {
                              final verified = await _authService
                                  .reloadAndCheckEmailVerified();
                              setDialogState(() {
                                isVerified = verified;
                                isChecking = false;
                                statusMessage = verified
                                    ? 'Tebrikler! E-posta adresin doğrulandı.'
                                    : 'Henüz doğrulanmamış görünüyor. E-postandaki bağlantıya tıkladıktan sonra tekrar dene.';
                              });
                              if (mounted && verified) {
                                setState(() {});
                              }
                            } catch (_) {
                              setDialogState(() {
                                isChecking = false;
                                statusMessage =
                                    'Durum kontrol edilemedi. Lütfen tekrar dene.';
                              });
                            }
                          },
                    child: isChecking
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Durumu Yenile'),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(120, 40),
                    ),
                    onPressed: (isSending || isChecking)
                        ? null
                        : () async {
                            setDialogState(() {
                              isSending = true;
                              statusMessage = null;
                            });
                            try {
                              await _authService.sendEmailVerification();
                              setDialogState(() {
                                isSending = false;
                                statusMessage =
                                    'Doğrulama bağlantısı gönderildi. Spam klasörünü de kontrol et.';
                              });
                            } on FirebaseAuthException catch (e) {
                              setDialogState(() {
                                isSending = false;
                                statusMessage = _mapAuthError(
                                  e,
                                  'Bağlantı şu an gönderilemedi. Biraz bekleyip tekrar dene.',
                                );
                              });
                            } catch (_) {
                              setDialogState(() {
                                isSending = false;
                                statusMessage =
                                    'Bağlantı şu an gönderilemedi. Lütfen tekrar dene.';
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
                        : const Text('Bağlantı Gönder'),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }

  void _openAccountSettingsSheet(String currentBio) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 12,
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Ayarlar ve Hesap',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.deepPlum,
                  ),
                ),
                const SizedBox(height: 6),
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.pets_outlined,
                    color: AppTheme.deepPlum,
                  ),
                  title: const Text('Sahiplenme Başvurularım'),
                  subtitle: const Text(
                    'Gelen talepleri yönet ve başvurularının durumunu gör',
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openAdoptionRequests();
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.fact_check_outlined,
                    color: AppTheme.deepPlum,
                  ),
                  title: const Text('7 / 30 / 90. Gün Takip Kontrollerim'),
                  subtitle: const Text(
                    'Sahiplendiğin dostlarının durum raporlarını paylaş',
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openFollowupChecks();
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.send_outlined,
                    color: AppTheme.deepPlum,
                  ),
                  title: const Text('Mesaj Kutusu (DM)'),
                  subtitle: const Text('Özel sohbetlerini görüntüle'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openDirectInbox();
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.edit_note_outlined,
                    color: AppTheme.deepPlum,
                  ),
                  title: const Text('Biyografiyi Düzenle'),
                  subtitle: Text(
                    currentBio.isNotEmpty
                        ? currentBio
                        : 'Profilinde görünecek kısa bir yazı ekle',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _editBioDialog(currentBio);
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.manage_accounts_outlined,
                    color: AppTheme.deepPlum,
                  ),
                  title: const Text('Hesap Ayarları'),
                  subtitle: const Text(
                    'E-posta doğrulama, kullanıcı adı, e-posta ve şifre işlemleri',
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openCredentialsHubSheet();
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.add_a_photo_outlined,
                    color: AppTheme.deepPlum,
                  ),
                  title: const Text('Profil Fotoğrafını Değiştir'),
                  subtitle: const Text('Galeriden yeni bir fotoğraf seç'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _pickAndSaveAvatar();
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.quiz_outlined,
                    color: AppTheme.deepPlum,
                  ),
                  title: const Text('Yuva Uyum Testi'),
                  subtitle: Text(
                    (widget.profile?.livingQuizCompleted ?? false)
                        ? 'Mevcut puan: ${widget.profile!.livingScore}/100'
                        : 'Henüz çözülmedi',
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    widget.onOpenQuiz();
                  },
                ),
                const Divider(height: 12),
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.logout, color: Colors.redAccent),
                  title: const Text(
                    'Çıkış Yap',
                    style: TextStyle(
                      color: Colors.redAccent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    await _authService.signOut();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openCredentialsHubSheet() {
    final user = _authService.currentUser;
    final isVerified = user?.emailVerified ?? false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 12,
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Hesap Ayarları',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.deepPlum,
                  ),
                ),
                const SizedBox(height: 6),
                ListTile(
                  dense: true,
                  leading: Icon(
                    isVerified
                        ? Icons.verified_outlined
                        : Icons.mark_email_unread_outlined,
                    color: isVerified ? Colors.green : AppTheme.peachCoral,
                  ),
                  title: const Text('E-posta Doğrulama'),
                  subtitle: Text(
                    isVerified
                        ? 'Hesabın doğrulanmış'
                        : 'Doğrulanmamış • Doğrulamak için dokun',
                  ),
                  trailing: isVerified
                      ? const Icon(Icons.check_circle, color: Colors.green)
                      : const Icon(
                          Icons.chevron_right,
                          color: AppTheme.deepPlum,
                        ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openEmailVerificationDialog();
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.alternate_email,
                    color: AppTheme.deepPlum,
                  ),
                  title: const Text('Kullanıcı Adını Değiştir'),
                  subtitle: Text('@$_currentUsername (şifre onayı gerekir)'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _changeUsernameDialog();
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.email_outlined,
                    color: AppTheme.deepPlum,
                  ),
                  title: const Text('E-posta Adresini Değiştir'),
                  subtitle: Text(user?.email ?? 'Bilinmiyor'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _changeEmailDialog();
                  },
                ),
                ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.lock_reset,
                    color: AppTheme.deepPlum,
                  ),
                  title: const Text('Şifreyi Değiştir'),
                  subtitle: const Text(
                    'Mevcut şifreni doğrulayıp yeni şifre belirle',
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _changePasswordDialog();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _changeUsernameDialog() async {
    if (_currentUserId.isEmpty) return;

    final usernameController = TextEditingController(text: _currentUsername);
    final passwordController = TextEditingController();
    String? localError;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogInnerContext, setDialogState) {
            return AlertDialog(
              title: const Text('Kullanıcı Adını Değiştir'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: usernameController,
                      maxLength: 30,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Yeni kullanıcı adı',
                        prefixText: '@',
                        counterText: '',
                        hintText: 'ornek_kullanici',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Mevcut şifren (güvenlik onayı)',
                      ),
                    ),
                    if (localError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        localError!,
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(dialogContext),
                  child: const Text('Vazgeç'),
                ),
                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final normalized = UserModel.normalizeUsername(
                            usernameController.text,
                          );
                          if (normalized.length < 3) {
                            setDialogState(() {
                              localError =
                                  'Kullanıcı adı en az 3 karakter olmalı.';
                            });
                            return;
                          }

                          setDialogState(() {
                            saving = true;
                            localError = null;
                          });

                          try {
                            await _reauthenticateCurrentUser(
                              passwordController.text,
                            );

                            final firestore = FirebaseFirestore.instance;
                            final oldUsername = _currentUsername;
                            final newUsernameDoc = await firestore
                                .collection('usernames')
                                .doc(normalized)
                                .get();

                            if (newUsernameDoc.exists) {
                              final ownerUid =
                                  (newUsernameDoc.data()?['uid'] ?? '')
                                      .toString();
                              if (ownerUid.isNotEmpty &&
                                  ownerUid != _currentUserId) {
                                setDialogState(() {
                                  saving = false;
                                  localError =
                                      'Bu kullanıcı adı şu an kullanılamıyor.';
                                });
                                return;
                              }
                            }

                            final user = FirebaseAuth.instance.currentUser;
                            final batch = firestore.batch();

                            batch.set(
                              firestore.collection('users').doc(_currentUserId),
                              {'username': normalized},
                              SetOptions(merge: true),
                            );

                            batch.set(
                              firestore.collection('usernames').doc(normalized),
                              {
                                'uid': _currentUserId,
                                'username': normalized,
                                'email': user?.email ?? '',
                                'updatedAt': FieldValue.serverTimestamp(),
                              },
                              SetOptions(merge: true),
                            );

                            if (oldUsername.isNotEmpty &&
                                oldUsername != normalized) {
                              final oldDoc = await firestore
                                  .collection('usernames')
                                  .doc(oldUsername)
                                  .get();
                              if (oldDoc.exists &&
                                  (oldDoc.data()?['uid'] ?? '').toString() ==
                                      _currentUserId) {
                                batch.delete(
                                  firestore
                                      .collection('usernames')
                                      .doc(oldUsername),
                                );
                              }
                            }

                            await batch.commit();
                            await user?.updateDisplayName(normalized);

                            invalidateResolvedUsername(_currentUserId);
                            setResolvedUsernameCache(
                              _currentUserId,
                              normalized,
                            );

                            if (!dialogContext.mounted) return;
                            Navigator.pop(dialogContext);

                            if (mounted) {
                              setState(() => _overrideUsername = normalized);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Kullanıcı adın @$normalized olarak güncellendi.',
                                  ),
                                ),
                              );
                            }
                          } on FirebaseAuthException catch (e) {
                            if (dialogInnerContext.mounted) {
                              setDialogState(() {
                                saving = false;
                                localError = _mapAuthError(
                                  e,
                                  'Kullanıcı adı güncellenemedi.',
                                );
                              });
                            }
                          } catch (_) {
                            if (dialogInnerContext.mounted) {
                              setDialogState(() {
                                saving = false;
                                localError =
                                    'Kullanıcı adı şu an güncellenemedi. Lütfen tekrar dene.';
                              });
                            }
                          }
                        },
                  child: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Kaydet'),
                ),
              ],
            );
          },
        );
      },
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 300), () {
        usernameController.dispose();
        passwordController.dispose();
      });
    });
  }

  Future<void> _changeEmailDialog() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _currentUserId.isEmpty) return;

    final emailController = TextEditingController(text: user.email ?? '');
    final passwordController = TextEditingController();
    String? localError;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogInnerContext, setDialogState) {
            return AlertDialog(
              title: const Text('E-posta Adresini Değiştir'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: emailController,
                      maxLength: 120,
                      keyboardType: TextInputType.emailAddress,
                      autofocus: true,
                      decoration: const InputDecoration(
                        labelText: 'Yeni e-posta adresi',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Mevcut şifren',
                      ),
                    ),
                    if (localError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        localError!,
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(dialogContext),
                  child: const Text('Vazgeç'),
                ),
                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final newEmail =
                              emailController.text.trim().toLowerCase();
                          final emailRegex = RegExp(
                            r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
                          );
                          if (newEmail.isEmpty ||
                              !emailRegex.hasMatch(newEmail)) {
                            setDialogState(() {
                              localError = 'Geçerli bir e-posta adresi gir.';
                            });
                            return;
                          }

                          setDialogState(() {
                            saving = true;
                            localError = null;
                          });

                          try {
                            await _reauthenticateCurrentUser(
                              passwordController.text,
                            );
                            await user.verifyBeforeUpdateEmail(newEmail);

                            if (!dialogContext.mounted) return;
                            Navigator.pop(dialogContext);

                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '$newEmail adresine doğrulama bağlantısı gönderildi.',
                                  ),
                                ),
                              );
                            }
                          } on FirebaseAuthException catch (e) {
                            if (dialogInnerContext.mounted) {
                              setDialogState(() {
                                saving = false;
                                localError = _mapAuthError(
                                  e,
                                  'E-posta güncellenemedi.',
                                );
                              });
                            }
                          } catch (_) {
                            if (dialogInnerContext.mounted) {
                              setDialogState(() {
                                saving = false;
                                localError =
                                    'E-posta şu an güncellenemedi. Lütfen tekrar dene.';
                              });
                            }
                          }
                        },
                  child: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Doğrulama Gönder'),
                ),
              ],
            );
          },
        );
      },
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 300), () {
        emailController.dispose();
        passwordController.dispose();
      });
    });
  }

  Future<void> _changePasswordDialog() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final currentPassController = TextEditingController();
    final newPassController = TextEditingController();
    String? localError;
    bool saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogInnerContext, setDialogState) {
            return AlertDialog(
              title: const Text('Şifreyi Değiştir'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: currentPassController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Mevcut şifre',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: newPassController,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Yeni şifre (en az 8 karakter, harf ve rakam)',
                      ),
                    ),
                    if (localError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        localError!,
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(dialogContext),
                  child: const Text('Vazgeç'),
                ),
                ElevatedButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final currentPass = currentPassController.text;
                          final newPass = newPassController.text;
                          final hasLetter = RegExp(r'[A-Za-z]').hasMatch(newPass);
                          final hasDigit = RegExp(r'\d').hasMatch(newPass);

                          if (newPass.length < 8 || !hasLetter || !hasDigit) {
                            setDialogState(() {
                              localError =
                                  'Yeni şifre en az 8 karakter olmalı ve harf ile rakam içermeli.';
                            });
                            return;
                          }

                          setDialogState(() {
                            saving = true;
                            localError = null;
                          });

                          try {
                            await _reauthenticateCurrentUser(currentPass);
                            await user.updatePassword(newPass);

                            if (!dialogContext.mounted) return;
                            Navigator.pop(dialogContext);

                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Şifren başarıyla güncellendi.'),
                                ),
                              );
                            }
                          } on FirebaseAuthException catch (e) {
                            if (dialogInnerContext.mounted) {
                              setDialogState(() {
                                saving = false;
                                localError = _mapAuthError(
                                  e,
                                  'Şifre güncellenemedi.',
                                );
                              });
                            }
                          } catch (_) {
                            if (dialogInnerContext.mounted) {
                              setDialogState(() {
                                saving = false;
                                localError =
                                    'Şifre şu an güncellenemedi. Lütfen tekrar dene.';
                              });
                            }
                          }
                        },
                  child: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Güncelle'),
                ),
              ],
            );
          },
        );
      },
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 300), () {
        currentPassController.dispose();
        newPassController.dispose();
      });
    });
  }

  Future<void> _pickAndSaveAvatar() async {
    if (_currentUserId.isEmpty || _isUpdatingPhoto) return;

    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 900,
      );
      if (picked == null || !mounted) return;

      setState(() => _isUpdatingPhoto = true);
      final uploadedUrl = await _storageService.uploadImage(
        file: File(picked.path),
        folder: 'avatars',
        ownerId: _currentUserId,
      );
      await _authService.updateProfilePhoto(uploadedUrl);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil fotoğrafı güncellendi!')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profil fotoğrafı güncellenemedi. Lütfen tekrar dene.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isUpdatingPhoto = false);
      }
    }
  }

  Widget _buildAvatarWidget(String? photoUrl, {double radius = 34}) {
    final trimmed = (photoUrl ?? '').trim();
    Widget inner;

    if (trimmed.isNotEmpty &&
        (trimmed.startsWith('http://') || trimmed.startsWith('https://'))) {
      inner = Image.network(
        trimmed,
        width: radius * 2,
        height: radius * 2,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const Icon(
          Icons.person,
          size: 32,
          color: AppTheme.deepPlum,
        ),
      );
    } else if (trimmed.isNotEmpty && File(trimmed).existsSync()) {
      inner = Image.file(
        File(trimmed),
        width: radius * 2,
        height: radius * 2,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const Icon(
          Icons.person,
          size: 32,
          color: AppTheme.deepPlum,
        ),
      );
    } else {
      inner = const Icon(
        Icons.person,
        size: 32,
        color: AppTheme.deepPlum,
      );
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: AppTheme.pastelPink.withValues(alpha: 0.35),
      child: ClipOval(
        child: SizedBox(
          width: radius * 2,
          height: radius * 2,
          child: Center(child: inner),
        ),
      ),
    );
  }

  int _countUnreadInDocs(List<QueryDocumentSnapshot> docs, String userId) {
    if (userId.isEmpty) return 0;
    var count = 0;
    for (final doc in docs) {
      final data = doc.data() as Map<String, dynamic>? ?? const {};
      final unreadList = (data['unreadBy'] is List)
          ? (data['unreadBy'] as List).map((e) => e.toString()).toList()
          : const <String>[];
      if (unreadList.contains(userId)) count++;
    }
    return count;
  }

  Widget _buildDmIconWithBadge(String userId) {
    if (userId.isEmpty) {
      return IconButton(
        tooltip: 'Mesaj Kutusu (DM)',
        icon: const Icon(Icons.send_outlined, color: AppTheme.deepPlum),
        onPressed: _openDirectInbox,
      );
    }

    return StreamBuilder<QuerySnapshot>(
      stream: _firestoreService.getUserDirectChatsStream(userId),
      builder: (context, directSnap) {
        final unreadCount =
            _countUnreadInDocs(directSnap.data?.docs ?? const [], userId);

        return IconButton(
          tooltip: 'Mesaj Kutusu (DM)',
          onPressed: _openDirectInbox,
          icon: Badge(
            isLabelVisible: unreadCount > 0,
            label: Text('$unreadCount'),
            child: const Icon(
              Icons.send_outlined,
              color: AppTheme.deepPlum,
            ),
          ),
        );
      },
    );
  }

  Future<void> _editPostDialog(PostModel post) async {
    final editController = TextEditingController(text: post.caption);
    final updated = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Açıklamayı Düzenle'),
          content: TextField(
            controller: editController,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Yeni açıklamayı yaz...',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Vazgeç'),
            ),
            ElevatedButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, editController.text.trim()),
              child: const Text('Kaydet'),
            ),
          ],
        );
      },
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 300), editController.dispose);
    });

    if (updated == null || updated == post.caption) return;
    await _firestoreService.updatePostCaption(post.id, updated);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Gönderi güncellendi.')),
    );
  }

  Future<void> _confirmDeletePost(
    PostModel post, {
    VoidCallback? onDeleted,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Gönderiyi Sil'),
          content: const Text(
            'Bu gönderiyi ve altındaki yorumları kalıcı olarak silmek istiyor musun?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Vazgeç'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Sil'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;
    await _firestoreService.deletePost(post.id);
    onDeleted?.call();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Gönderi silindi.')),
    );
  }

  Widget _buildCommentCard(
    BuildContext sheetContext,
    PostCommentModel item,
    String postId,
    VoidCallback? onClosePostDialog,
    void Function(PostCommentModel) onReplySelected,
  ) {
    final isReply = item.replyToAuthorName.trim().isNotEmpty;
    final isCommentLiked = item.likedBy.contains(_currentUserId);

    return Container(
      margin: EdgeInsets.only(left: isReply ? 28 : 0),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isReply
            ? AppTheme.pastelPink.withValues(alpha: 0.16)
            : AppTheme.creamBackground,
        borderRadius: BorderRadius.circular(12),
        border: isReply
            ? Border(
                left: BorderSide(
                  color: AppTheme.deepPlum.withValues(alpha: 0.45),
                  width: 3,
                ),
              )
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              clickableUserName(
                context: context,
                userId: item.authorId,
                userName: item.authorName,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: AppTheme.deepPlum,
                  decoration: TextDecoration.underline,
                ),
              ),
              if (isReply)
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Text(
                      '↪ @${item.replyToAuthorName}',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.deepPlum.withValues(alpha: 0.7),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            item.text,
            style: const TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              InkWell(
                onTap: () => _firestoreService.toggleCommentLike(
                  postId,
                  item,
                  _currentUserId,
                  actorName: _currentAuthorName,
                ),
                child: Row(
                  children: [
                    Icon(
                      isCommentLiked ? Icons.favorite : Icons.favorite_border,
                      size: 16,
                      color: AppTheme.deepPlum,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      item.likedBy.isEmpty ? 'Beğen' : '${item.likedBy.length}',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.deepPlum.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              InkWell(
                onTap: () => onReplySelected(item),
                child: Text(
                  'Yanıtla',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.deepPlum.withValues(alpha: 0.8),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openCommentsSheet(
    PostModel post, {
    VoidCallback? onClosePostDialog,
  }) {
    final commentController = TextEditingController();
    PostCommentModel? replyingToComment;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 16,
              ),
              child: SizedBox(
                height: 440,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        clickableUserName(
                          context: context,
                          userId: post.authorId,
                          userName: post.authorName,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.deepPlum,
                          ),
                        ),
                        const Text(
                          ' • Yorumlar',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.deepPlum,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 18),
                    Expanded(
                      child: StreamBuilder<List<PostCommentModel>>(
                        stream: _firestoreService.getCommentsStream(post.id),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          final comments = snapshot.data ?? const [];
                          if (comments.isEmpty) {
                            return Center(
                              child: Text(
                                'Henüz yorum yok.',
                                style: TextStyle(
                                  color:
                                      AppTheme.deepPlum.withValues(alpha: 0.7),
                                ),
                              ),
                            );
                          }
                          return ListView.separated(
                            itemCount: comments.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final item = comments[index];
                              return _buildCommentCard(
                                sheetContext,
                                item,
                                post.id,
                                onClosePostDialog,
                                (targetComment) {
                                  setSheetState(
                                    () => replyingToComment = targetComment,
                                  );
                                },
                              );
                            },
                          );
                        },
                      ),
                    ),
                    if (replyingToComment != null) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.pastelPink.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '@${replyingToComment!.authorName} kullanıcısına yanıt veriliyor',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.deepPlum,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () =>
                                  setSheetState(() => replyingToComment = null),
                              child: const Icon(Icons.close, size: 16),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: commentController,
                            decoration: InputDecoration(
                              hintText: replyingToComment != null
                                  ? '@${replyingToComment!.authorName} yanıtla...'
                                  : 'Yorum yaz...',
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.send, color: AppTheme.deepPlum),
                          onPressed: () async {
                            final text = commentController.text.trim();
                            if (text.isEmpty || _currentUserId.isEmpty) return;
                            final targetId = replyingToComment?.authorId ?? '';
                            final targetName =
                                replyingToComment?.authorName ?? '';
                            commentController.clear();
                            setSheetState(() => replyingToComment = null);
                            await _firestoreService.addComment(
                              post.id,
                              PostCommentModel(
                                id: '',
                                authorId: _currentUserId,
                                authorName: _currentAuthorName,
                                text: text,
                                replyToAuthorId: targetId,
                                replyToAuthorName: targetName,
                                createdAt: DateTime.now(),
                              ),
                              postOwnerId: post.authorId,
                              postCaption: post.caption,
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future.delayed(
          const Duration(milliseconds: 300),
          commentController.dispose,
        );
      });
    });
  }

  void _openPostDetailDialog(PostModel initialPost) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: StreamBuilder<List<PostModel>>(
            stream: _firestoreService.getPostsByAuthor(initialPost.authorId),
            builder: (context, snapshot) {
              final latestList = snapshot.data ?? const [];
              final post = latestList.firstWhere(
                (p) => p.id == initialPost.id,
                orElse: () => initialPost,
              );
              final isLiked = _currentUserId.isNotEmpty &&
                  post.likedBy.contains(_currentUserId);

              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        _buildAvatarWidget(widget.profile?.photoUrl, radius: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: clickableUserName(
                                  context: context,
                                  userId: post.authorId,
                                  userName: post.authorName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: AppTheme.deepPlum,
                                  ),
                                ),
                              ),
                              if (post.isEdited)
                                Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: Text(
                                    '• düzeltildi',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontStyle: FontStyle.italic,
                                      color: AppTheme.deepPlum
                                          .withValues(alpha: 0.5),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          icon: const Icon(
                            Icons.more_vert,
                            color: AppTheme.deepPlum,
                          ),
                          onSelected: (value) {
                            if (value == 'edit') {
                              _editPostDialog(post);
                            } else if (value == 'delete') {
                              _confirmDeletePost(
                                post,
                                onDeleted: () {
                                  if (dialogContext.mounted) {
                                    Navigator.pop(dialogContext);
                                  }
                                },
                              );
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'edit',
                              child: Text('Açıklamayı Düzenle'),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text(
                                'Gönderiyi Sil',
                                style: TextStyle(color: Colors.redAccent),
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(dialogContext),
                        ),
                      ],
                    ),
                    if (post.photoUrl.trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: _buildLargeImage(post.photoUrl.trim()),
                      ),
                    ],
                    if (post.caption.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        post.caption,
                        style: const TextStyle(
                          fontSize: 14.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        IconButton(
                          icon: Icon(
                            isLiked ? Icons.favorite : Icons.favorite_border,
                            color: isLiked
                                ? AppTheme.deepPlum
                                : AppTheme.deepPlum.withValues(alpha: 0.75),
                          ),
                          onPressed: _currentUserId.isEmpty
                              ? null
                              : () => _firestoreService.toggleLike(
                                    post.id,
                                    _currentUserId,
                                    actorName: _currentAuthorName,
                                    postOwnerId: post.authorId,
                                    postCaption: post.caption,
                                  ),
                        ),
                        Text(
                          '${post.likedBy.length} beğeni',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppTheme.deepPlum,
                          ),
                        ),
                        const SizedBox(width: 16),
                        IconButton(
                          icon: Icon(
                            Icons.chat_bubble_outline,
                            color: AppTheme.deepPlum.withValues(alpha: 0.75),
                          ),
                          onPressed: () => _openCommentsSheet(
                            post,
                            onClosePostDialog: () =>
                                Navigator.pop(dialogContext),
                          ),
                        ),
                        Text(
                          '${post.commentCount} yorum',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppTheme.deepPlum,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildLargeImage(String trimmed) {
    final isNetwork =
        trimmed.startsWith('http://') || trimmed.startsWith('https://');
    if (isNetwork) {
      return Image.network(
        trimmed,
        width: double.infinity,
        height: 280,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
    }
    final file = File(trimmed);
    if (!file.existsSync()) return const SizedBox.shrink();
    return Image.file(
      file,
      width: double.infinity,
      height: 280,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
  }

  Widget _buildPostTile(PostModel post) {
    final trimmed = post.photoUrl.trim();
    final isNetwork =
        trimmed.startsWith('http://') || trimmed.startsWith('https://');

    Widget content;
    if (trimmed.isNotEmpty && isNetwork) {
      content = Image.network(
        trimmed,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _captionTile(post.caption),
      );
    } else if (trimmed.isNotEmpty && File(trimmed).existsSync()) {
      content = Image.file(
        File(trimmed),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _captionTile(post.caption),
      );
    } else {
      content = _captionTile(post.caption);
    }

    return GestureDetector(
      onTap: () => _openPostDetailDialog(post),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: content,
      ),
    );
  }

  Widget _captionTile(String caption) {
    return Container(
      color: AppTheme.pastelPink.withValues(alpha: 0.22),
      padding: const EdgeInsets.all(8),
      alignment: Alignment.center,
      child: Text(
        caption.isNotEmpty ? caption : 'Gönderi',
        maxLines: 4,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 12,
          color: AppTheme.deepPlum,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildPostsTab(String userId) {
    if (userId.isEmpty) return const SizedBox.shrink();

    return StreamBuilder<List<PostModel>>(
      stream: _firestoreService.getPostsByAuthor(userId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Gönderiler şu an yüklenemedi.'),
          );
        }
        final posts = snapshot.data ?? const [];
        if (posts.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(28),
            child: Center(
              child: Text(
                'Henüz gönderin yok.',
                style: TextStyle(
                  color: AppTheme.deepPlum.withValues(alpha: 0.7),
                ),
              ),
            ),
          );
        }

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: posts.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 6,
            mainAxisSpacing: 6,
          ),
          itemBuilder: (context, index) => _buildPostTile(posts[index]),
        );
      },
    );
  }

  Widget _buildMyCatsTab(String userId) {
    if (userId.isEmpty) return const SizedBox.shrink();

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('cats')
          .where('ownerId', isEqualTo: userId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return const Padding(
            padding: EdgeInsets.all(16),
            child: Text('İlanlar şu an yüklenemedi.'),
          );
        }

        final docs = snapshot.data?.docs ?? const [];
        if (docs.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(28),
            child: Center(
              child: Text(
                'Henüz ilan vermedin.',
                style: TextStyle(
                  color: AppTheme.deepPlum.withValues(alpha: 0.7),
                ),
              ),
            ),
          );
        }

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: docs.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 0.85,
          ),
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data() as Map<String, dynamic>? ?? const {};
            final catName = (data['name'] ?? 'İsimsiz Kedi').toString();
            final ageText = (data['age'] ?? '').toString();
            final photoUrls = _extractPhotoUrls(data);
            final coverPhoto = photoUrls.isNotEmpty ? photoUrls.first : '';

            return GestureDetector(
              onTap: () {
                final rawTemperament = data['temperament'];
                final temperamentList = rawTemperament is List
                    ? rawTemperament
                        .map((e) => e.toString())
                        .where((e) => e.isNotEmpty)
                        .toList()
                    : (rawTemperament != null &&
                            rawTemperament.toString().trim().isNotEmpty
                        ? [rawTemperament.toString().trim()]
                        : const <String>['Sakin']);

                final cat = CatModel(
                  id: doc.id,
                  name: catName,
                  breed: (data['breed'] ?? 'Tekir').toString(),
                  gender: (data['gender'] ?? 'Bilinmiyor').toString(),
                  ageMonths: (data['ageMonths'] is num)
                      ? (data['ageMonths'] as num).toInt()
                      : 0,
                  city: (data['city'] ?? '').toString(),
                  district: (data['district'] ?? '').toString(),
                  description: (data['description'] ?? '').toString(),
                  photoUrls: photoUrls,
                  ownerId: (data['ownerId'] ?? userId).toString(),
                  temperament: temperamentList.isNotEmpty
                      ? temperamentList
                      : const <String>['Sakin'],
                  isVaccinated: (data['isVaccinated'] as bool?) ?? false,
                  isNeutered: (data['isNeutered'] as bool?) ?? false,
                  createdAt: _parseDateTime(data['createdAt']),
                );

                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => CatDetailScreen(
                      cat: cat,
                      onApplyPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                );
              },
              child: Card(
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _buildCatCoverImage(coverPhoto, catName),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            catName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                              color: AppTheme.deepPlum,
                            ),
                          ),
                          if (ageText.isNotEmpty)
                            Text(
                              ageText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppTheme.deepPlum.withValues(alpha: 0.7),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _catPlaceholder(String name) {
    return Container(
      color: AppTheme.pastelPink.withValues(alpha: 0.25),
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.pets, color: AppTheme.deepPlum, size: 28),
          const SizedBox(height: 4),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.deepPlum,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileSegmentBar() {
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: () => setState(() => _selectedTabIndex = 0),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.grid_on,
                        size: 18,
                        color: _selectedTabIndex == 0
                            ? AppTheme.deepPlum
                            : AppTheme.deepPlum.withValues(alpha: 0.45),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Gönderilerim',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: _selectedTabIndex == 0
                              ? FontWeight.bold
                              : FontWeight.w500,
                          color: _selectedTabIndex == 0
                              ? AppTheme.deepPlum
                              : AppTheme.deepPlum.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  height: 2,
                  color: _selectedTabIndex == 0
                      ? AppTheme.deepPlum
                      : Colors.transparent,
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: InkWell(
            onTap: () => setState(() => _selectedTabIndex = 1),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.pets,
                        size: 18,
                        color: _selectedTabIndex == 1
                            ? AppTheme.deepPlum
                            : AppTheme.deepPlum.withValues(alpha: 0.45),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'İlanlarım',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: _selectedTabIndex == 1
                              ? FontWeight.bold
                              : FontWeight.w500,
                          color: _selectedTabIndex == 1
                              ? AppTheme.deepPlum
                              : AppTheme.deepPlum.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  height: 2,
                  color: _selectedTabIndex == 1
                      ? AppTheme.deepPlum
                      : Colors.transparent,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = _authService.currentUser;
    final userId = _currentUserId;

    if (userId.isEmpty) {
      return const GuestGateCard(
        screenTitle: 'Profilim',
        cardTitle: 'Senin ve patili dostlarının alanı!',
        description:
            'Kendi ilanlarını yayınlamak, sahiplenme başvurularını yönetmek ve diğer hayvan severlerle mesajlaşmak için giriş yap.',
        icon: Icons.person_rounded,
      );
    }

    final usernameText = '@$_currentUsername';
    final fullNameText = (widget.profile?.fullName.trim().isNotEmpty ?? false)
        ? widget.profile!.fullName.trim()
        : (currentUser?.email?.split('@').first ?? 'Miyelo Üyesi');

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .snapshots(),
      builder: (context, userDocSnap) {
        final userData =
            userDocSnap.data?.data() as Map<String, dynamic>? ?? const {};
        final currentBio = (userData['bio'] ?? '').toString().trim();
        final livingScore = (userData['livingScore'] is num)
            ? (userData['livingScore'] as num).toInt()
            : (widget.profile?.livingScore ?? 0);
        final livingQuizCompleted =
            (userData['livingQuizCompleted'] as bool?) ??
                (widget.profile?.livingQuizCompleted ?? false);
        final canPop = Navigator.of(context).canPop();

        return Scaffold(
          backgroundColor: AppTheme.creamBackground,
          appBar: canPop
              ? AppBar(
                  title: Text(usernameText),
                  backgroundColor: AppTheme.creamBackground,
                  foregroundColor: AppTheme.deepPlum,
                  elevation: 0,
                )
              : null,
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  usernameText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.deepPlum,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    GestureDetector(
                      onTap: _pickAndSaveAvatar,
                      child: Stack(
                        children: [
                          _buildAvatarWidget(
                            widget.profile?.photoUrl,
                            radius: 34,
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                color: AppTheme.deepPlum,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1.5,
                                ),
                              ),
                              child: _isUpdatingPhoto
                                  ? const SizedBox(
                                      width: 12,
                                      height: 12,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 1.8,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.camera_alt,
                                      size: 13,
                                      color: Colors.white,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: StreamBuilder<List<PostModel>>(
                        stream: userId.isNotEmpty
                            ? _firestoreService.getPostsByAuthor(userId)
                            : const Stream.empty(),
                        builder: (context, postSnap) {
                          final postCount = postSnap.data?.length ?? 0;
                          return StreamBuilder<List<String>>(
                            stream: userId.isNotEmpty
                                ? _firestoreService.getFollowersIds(userId)
                                : const Stream.empty(),
                            builder: (context, followerSnap) {
                              final followerIds =
                                  followerSnap.data ?? const <String>[];
                              return StreamBuilder<List<String>>(
                                stream: userId.isNotEmpty
                                    ? _firestoreService.getFollowingIds(userId)
                                    : const Stream.empty(),
                                builder: (context, followingSnap) {
                                  final followingIds =
                                      followingSnap.data ?? const <String>[];
                                  return Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceAround,
                                    children: [
                                      _statItem('$postCount', 'Gönderi'),
                                      _statItem(
                                        '${followerIds.length}',
                                        'Takipçi',
                                        onTap: () => _openFollowListSheet(
                                          title: 'Takipçiler',
                                          userIds: followerIds,
                                        ),
                                      ),
                                      _statItem(
                                        '${followingIds.length}',
                                        'Takip',
                                        onTap: () => _openFollowListSheet(
                                          title: 'Takip Edilenler',
                                          userIds: followingIds,
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              );
                            },
                          );
                        },
                      ),
                    ),
                    _buildDmIconWithBadge(userId),
                    IconButton(
                      tooltip: 'Ayarlar ve Hesap',
                      icon: const Icon(Icons.menu, color: AppTheme.deepPlum),
                      onPressed: () => _openAccountSettingsSheet(currentBio),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Text(
                      fullNameText,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.deepPlum,
                      ),
                    ),
                    GestureDetector(
                      onTap: widget.onOpenQuiz,
                      child: LivingScoreBadge(
                        score: livingScore,
                        isCompleted: livingQuizCompleted,
                      ),
                    ),
                  ],
                ),
                if (currentBio.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  GestureDetector(
                    onTap: () => _editBioDialog(currentBio),
                    child: Text(
                      currentBio,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.35,
                        color: AppTheme.deepPlum.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 4),
                  GestureDetector(
                    onTap: () => _editBioDialog(currentBio),
                    child: Text(
                      '+ Biyografi ekle',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppTheme.deepPlum.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                _buildProfileSegmentBar(),
                const SizedBox(height: 12),
                if (_selectedTabIndex == 0)
                  _buildPostsTab(userId)
                else
                  _buildMyCatsTab(userId),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _statItem(String count, String label, {VoidCallback? onTap}) {
    final content = Column(
      children: [
        Text(
          count,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppTheme.deepPlum,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            color: AppTheme.deepPlum.withValues(alpha: 0.75),
          ),
        ),
      ],
    );

    if (onTap == null) return content;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: content,
      ),
    );
  }
}