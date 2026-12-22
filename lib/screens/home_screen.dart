import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/adoption_request_model.dart';
import '../models/cat_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import '../widgets/guest_gate_card.dart';
import 'add_cat_screen.dart';
import 'adoption_requests_screen.dart';
import 'auth_screen.dart';
import 'cat_detail_screen.dart';
import 'feed_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import 'search_users_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();

  int _currentIndex = 0;
  String? _selectedCity;
  final Map<String, String> _ownerNameCache = {};
  final Set<String> _loadingOwnerIds = {};

  String get _screenTitle {
    switch (_currentIndex) {
      case 1:
        return 'Favorilerim';
      case 2:
        return 'Pati Akışı';
      case 3:
        return 'Bildirimler';
      default:
        return 'Miyelo';
    }
  }

  String _formatRelativeTime(DateTime dateTime) {
    final now = DateTime.now();
    final diff = now.difference(dateTime);

    if (diff.inSeconds < 60) return 'Az önce';
    if (diff.inMinutes < 60) return '${diff.inMinutes} dk önce';
    if (diff.inHours < 24) return '${diff.inHours} saat önce';
    if (diff.inDays < 7) return '${diff.inDays} gün önce';

    final day = dateTime.day.toString().padLeft(2, '0');
    final month = dateTime.month.toString().padLeft(2, '0');
    final year = dateTime.year.toString();
    return '$day.$month.$year';
  }

  String _resolveOwnerLabel(CatModel cat) {
    if (cat.ownerName.trim().isNotEmpty) {
      return cat.ownerName.trim();
    }
    final cached = _ownerNameCache[cat.ownerId];
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }
    if (cat.ownerId.isNotEmpty && !_loadingOwnerIds.contains(cat.ownerId)) {
      _loadingOwnerIds.add(cat.ownerId);
      _authService.getUserProfileById(cat.ownerId).then((ownerProfile) {
        _loadingOwnerIds.remove(cat.ownerId);
        if (!mounted) return;
        final username = ownerProfile?.effectiveUsername.trim() ?? '';
        final fullName = ownerProfile?.fullName.trim() ?? '';
        final label = username.isNotEmpty
            ? '@$username'
            : (fullName.isNotEmpty ? fullName : 'Miyelo Üyesi');
        setState(() {
          _ownerNameCache[cat.ownerId] = label;
        });
      }).catchError((_) {
        _loadingOwnerIds.remove(cat.ownerId);
      });
    }
    return 'Miyelo Üyesi';
  }

  Future<bool> _ensureSignedIn({String? reasonMessage}) async {
    if (_authService.currentUser != null) return true;

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            reasonMessage ?? 'Bu özelliği kullanmak için giriş yapmalısın.',
          ),
        ),
      );
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const AuthScreen()),
      );
    }

    return _authService.currentUser != null;
  }

  void _onBottomNavTap(int index) {
    setState(() => _currentIndex = index);
  }

  void _openSearchUsers() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const SearchUsersScreen(),
      ),
    );
  }

  Future<void> _toggleFavorite(CatModel cat, bool isFavorite) async {
    final user = _authService.currentUser;
    if (user == null) {
      await _ensureSignedIn(
        reasonMessage: 'İlanları favorilemek için giriş yapmalısın.',
      );
      return;
    }

    try {
      await _firestoreService.toggleFavoriteCat(
        userId: user.uid,
        cat: cat,
        isCurrentlyFavorite: isFavorite,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isFavorite
                ? '${cat.name} favorilerden çıkarıldı.'
                : '${cat.name} favorilere eklendi!',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Favori işlemi yapılamadı: $e')),
      );
    }
  }

  Future<void> _openLivingQuizDialog(UserModel? profile) async {
    final signedIn = await _ensureSignedIn(
      reasonMessage: 'Yuva uyum testini çözmek için giriş yapmalısın.',
    );
    if (!signedIn || !mounted) return;

    bool hasBalconyNet = profile?.hasBalconyNet ?? false;
    bool hasOtherPets = profile?.hasOtherPets ?? false;
    bool hasDedicatedBudget = true;
    bool staysAloneLongHours = false;

    final savedScore = await showDialog<int>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Yuva Uyum & Puanlama Testi'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Bu yanıtlar sahiplenme başvurularında ilan sahibine güven puanı olarak gösterilir.',
                      style: TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Balkon ve camlarda kedi filesi var'),
                      subtitle: const Text('+25 puan'),
                      value: hasBalconyNet,
                      activeTrackColor: AppTheme.pastelPink,
                      onChanged: (val) {
                        setDialogState(() => hasBalconyNet = val);
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Düzenli mama ve veteriner bütçem hazır'),
                      subtitle: const Text('+20 puan'),
                      value: hasDedicatedBudget,
                      activeTrackColor: AppTheme.pastelPink,
                      onChanged: (val) {
                        setDialogState(() => hasDedicatedBudget = val);
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Evde gün boyu uzun süre yalnız kalmaz'),
                      subtitle: const Text('+10 puan'),
                      value: !staysAloneLongHours,
                      activeTrackColor: AppTheme.softLavender,
                      onChanged: (val) {
                        setDialogState(() => staysAloneLongHours = !val);
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Evde başka evcil hayvan yaşıyor'),
                      subtitle: const Text('Uyum bilgisi olarak eklenir'),
                      value: hasOtherPets,
                      activeTrackColor: AppTheme.softLavender,
                      onChanged: (val) {
                        setDialogState(() => hasOtherPets = val);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Vazgeç'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final score = await _authService.saveLivingConditionsQuiz(
                      hasBalconyNet: hasBalconyNet,
                      hasOtherPets: hasOtherPets,
                      hasDedicatedBudget: hasDedicatedBudget,
                      staysAloneLongHours: staysAloneLongHours,
                    );
                    if (!context.mounted) return;
                    Navigator.pop(context, score);
                  },
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(120, 42),
                  ),
                  child: const Text('Puanı Kaydet'),
                ),
              ],
            );
          },
        );
      },
    );

    if (savedScore != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Yuva uyum puanın güncellendi: $savedScore / 100'),
        ),
      );
    }
  }

  Future<void> _sendAdoptionRequest(CatModel cat, UserModel? profile) async {
    if (cat.status.trim().toLowerCase() == 'adopted') {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bu kedi sahiplendirildi, yeni başvurular kapalı.'),
          ),
        );
      }
      return;
    }

    final signedIn = await _ensureSignedIn(
      reasonMessage: 'Başvuru yapmak için önce giriş yapmalısın.',
    );
    if (!signedIn || !mounted) return;

    final user = _authService.currentUser!;

    if (cat.ownerId.isNotEmpty && cat.ownerId == user.uid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kendi ilanına sahiplenme başvurusu yapamazsın.'),
        ),
      );
      return;
    }

    var currentProfile = profile;
    if (currentProfile != null && !currentProfile.livingQuizCompleted) {
      await _openLivingQuizDialog(currentProfile);
      currentProfile = await _authService.getCurrentUserProfile();
    }

    final adopterName = (currentProfile?.fullName.isNotEmpty ?? false)
        ? currentProfile!.fullName
        : (user.email ?? 'Gönüllü');

    final now = DateTime.now();
    final request = AdoptionRequestModel(
      id: '',
      catId: cat.id,
      catName: cat.name,
      catPhotoUrl: cat.photoUrls.isNotEmpty ? cat.photoUrls.first : '',
      adopterId: user.uid,
      adopterName: adopterName,
      ownerId: cat.ownerId,
      message: '${cat.name} için sıcak ve güvenli bir yuva sunmak istiyorum.',
      livingConditionsNote: currentProfile != null
          ? 'Uyum Puanı: ${currentProfile.livingScore}/100 | ${currentProfile.homeType} | File: ${currentProfile.hasBalconyNet ? "Var" : "Yok"} | Diğer evcil: ${currentProfile.hasOtherPets ? "Var" : "Yok"}'
          : '',
      createdAt: now,
      updatedAt: now,
    );

    try {
      await _firestoreService.submitAdoptionRequest(request);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${cat.name} için sahiplenme başvurun iletildi!'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Başvuru gönderilemedi: $e')),
      );
    }
  }

  void _openCatDetail(CatModel cat, UserModel? profile, bool isFavorite) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => CatDetailScreen(
          cat: cat,
          isFavorite: isFavorite,
          onToggleFavorite: () => _toggleFavorite(cat, isFavorite),
          onApplyPressed: () {
            Navigator.of(context).pop();
            _sendAdoptionRequest(cat, profile);
          },
        ),
      ),
    );
  }

  Widget _buildCatCard({
    required CatModel cat,
    required UserModel? profile,
    required String currentUserId,
    required bool isFavorite,
  }) {
    final photoCount = cat.photoUrls.length;
    final isOwnListing =
        currentUserId.isNotEmpty && cat.ownerId == currentUserId;
    final isAdopted = cat.status.trim().toLowerCase() == 'adopted';
    final ownerLabel = _resolveOwnerLabel(cat);
    final timeLabel = _formatRelativeTime(cat.createdAt);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _openCatDetail(cat, profile, isFavorite),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: _buildCatImage(
                          cat.photoUrls.isNotEmpty ? cat.photoUrls.first : null,
                        ),
                      ),
                      if (isAdopted)
                        Positioned(
                          top: 4,
                          left: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.green.shade700,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Sahiplendirildi',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      if (photoCount > 1)
                        Positioned(
                          bottom: 4,
                          right: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '+${photoCount - 1}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                cat.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.deepPlum,
                                ),
                              ),
                            ),
                            if (isAdopted)
                              Container(
                                margin: const EdgeInsets.only(right: 6),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.green.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'Sahiplendirildi',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green.shade800,
                                  ),
                                ),
                              ),
                            InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () => _toggleFavorite(cat, isFavorite),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Icon(
                                  isFavorite
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  color: isFavorite
                                      ? Colors.redAccent
                                      : AppTheme.deepPlum.withValues(alpha: 0.65),
                                  size: 22,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${cat.breed} • ${cat.gender} • ${cat.ageMonths} ay',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppTheme.deepPlum.withValues(alpha: 0.75),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${cat.city} / ${cat.district}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.softLavender,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              Icons.person_outline,
                              size: 13.5,
                              color: AppTheme.deepPlum.withValues(alpha: 0.65),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                ownerLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color:
                                      AppTheme.deepPlum.withValues(alpha: 0.75),
                                ),
                              ),
                            ),
                            Text(
                              ' • $timeLabel',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color:
                                    AppTheme.deepPlum.withValues(alpha: 0.6),
                              ),
                            ),
                          ],
                        ),
                        if (cat.description.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          SizedBox(
                            width: double.infinity,
                            child: Text(
                              cat.description,
                              softWrap: true,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: AppTheme.deepPlum.withValues(alpha: 0.85),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (isOwnListing)
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const AdoptionRequestsScreen(
                        initialTabIndex: 0,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.inbox_outlined, size: 18),
                label: Text(
                  isAdopted
                      ? 'Sahiplendirildi • Başvuruları Gör'
                      : 'Senin İlanın • Gelen Başvurular',
                ),
              )
            else if (isAdopted)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Sahiplendirildi • Yeni Başvurulara Kapalı',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Colors.green.shade800,
                  ),
                ),
              )
            else
              ElevatedButton(
                onPressed: () => _sendAdoptionRequest(cat, profile),
                child: const Text('Sahiplenme Başvurusu Yap'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildListingsTab(UserModel? profile, Set<String> favoriteIds) {
    final currentUserId = _authService.currentUser?.uid ?? '';
    final cities = [
      null,
      'İstanbul',
      'Ankara',
      'İzmir',
      'Bursa',
      'Trabzon',
      'Kocaeli',
      'Balıkesir',
    ];

    return Column(
      children: [
        if (currentUserId.isNotEmpty &&
            profile != null &&
            !profile.livingQuizCompleted)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Card(
              color: AppTheme.pastelPink.withValues(alpha: 0.22),
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(
                      Icons.quiz_outlined,
                      color: AppTheme.deepPlum,
                      size: 32,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Yuva Uygunluk Puanını Oluştur',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AppTheme.deepPlum,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Balkon filesi ve ev koşulları sorularını yanıtlayarak güven puanı kazan.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.deepPlum.withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () => _openLivingQuizDialog(profile),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(96, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      child: const Text('Başla'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        SizedBox(
          height: 48,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            scrollDirection: Axis.horizontal,
            itemCount: cities.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final city = cities[index];
              final isSelected = _selectedCity == city;
              return ChoiceChip(
                label: Text(city ?? 'Tüm Şehirler'),
                selected: isSelected,
                selectedColor: AppTheme.pastelPink.withValues(alpha: 0.45),
                onSelected: (_) {
                  setState(() => _selectedCity = city);
                },
              );
            },
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('cats')
                .orderBy('createdAt', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'İlanlar yüklenirken hata: ${snapshot.error}',
                    ),
                  ),
                );
              }

              final allCats = (snapshot.data?.docs ?? const [])
                  .map((doc) => CatModel.fromFirestore(doc))
                  .where((cat) {
                    if (_selectedCity == null ||
                        _selectedCity!.trim().isEmpty) {
                      return true;
                    }
                    return cat.city.trim() == _selectedCity!.trim();
                  })
                  .toList();

              if (allCats.isEmpty) {
                return Center(
                  child: Text(
                    'Şu an gösterilecek sahiplendirme ilanı bulunmuyor.',
                    style: TextStyle(
                      color: AppTheme.deepPlum.withValues(alpha: 0.75),
                    ),
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: allCats.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final cat = allCats[index];
                  return _buildCatCard(
                    cat: cat,
                    profile: profile,
                    currentUserId: currentUserId,
                    isFavorite: favoriteIds.contains(cat.id),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFavoritesTab(UserModel? profile, Set<String> favoriteIds) {
    final currentUserId = _authService.currentUser?.uid ?? '';
    if (currentUserId.isEmpty) {
      return const GuestGateCard(
        screenTitle: 'Favoriler',
        cardTitle: 'Kalbine dokunan patiler burada!',
        description:
            'İlanlardaki kalplere dokunarak beğendiğin minikleri burada biriktirebilir, yuva kurmaya bir adım daha yaklaşabilirsin. Hemen giriş yap ve favorilerini oluşturmaya başla!',
        icon: Icons.favorite_rounded,
      );
    }

    return StreamBuilder<List<CatModel>>(
      stream: _firestoreService.getFavoriteCatsStream(currentUserId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Favoriler yüklenemedi: ${snapshot.error}'),
            ),
          );
        }

        final favCats = snapshot.data ?? const [];
        if (favCats.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Henüz favori ilanın yok. İlanlar sekmesindeki kalp simgesine dokunarak favorileyebilirsin.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.deepPlum.withValues(alpha: 0.75),
                ),
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: favCats.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final cat = favCats[index];
            return _buildCatCard(
              cat: cat,
              profile: profile,
              currentUserId: currentUserId,
              isFavorite: favoriteIds.contains(cat.id),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: _authService.authStateChanges(),
      builder: (context, authSnapshot) {
        final currentUserId =
            authSnapshot.data?.uid ?? _authService.currentUser?.uid ?? '';
        final isGuest = currentUserId.isEmpty;

        return StreamBuilder<UserModel?>(
          stream: isGuest
              ? Stream.value(null)
              : _authService.streamCurrentUserProfile(),
          builder: (context, profileSnapshot) {
            final profile = profileSnapshot.data;

            return StreamBuilder<Set<String>>(
              stream: isGuest
                  ? Stream.value(<String>{})
                  : _firestoreService.getFavoriteCatIdsStream(currentUserId),
              builder: (context, favSnapshot) {
                final favoriteIds = favSnapshot.data ?? const <String>{};

                return Scaffold(
                  appBar: _currentIndex == 4
                      ? null
                      : AppBar(
                          title: Text(_screenTitle),
                          actions: [
                            IconButton(
                              tooltip: 'Kullanıcı Ara',
                              onPressed: _openSearchUsers,
                              icon: const Icon(Icons.search_rounded),
                            ),
                            if (isGuest)
                              TextButton(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const AuthScreen(),
                                  ),
                                ),
                                child: const Text('Giriş Yap'),
                              ),
                          ],
                        ),
                  floatingActionButton: _currentIndex == 0
                      ? FloatingActionButton.extended(
                          backgroundColor: AppTheme.deepPlum,
                          foregroundColor: Colors.white,
                          icon: const Icon(Icons.add),
                          label: const Text('İlan Ekle'),
                          onPressed: () {
                            if (_authService.currentUser == null) {
                              showModalBottomSheet<void>(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: AppTheme.creamBackground,
                                shape: const RoundedRectangleBorder(
                                  borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(28),
                                  ),
                                ),
                                builder: (sheetContext) {
                                  return const Padding(
                                    padding: EdgeInsets.only(bottom: 12),
                                    child: GuestGateCard(
                                      screenTitle: 'İlan Ekle',
                                      cardTitle:
                                          'Minik bir dostuna sıcak bir yuva bul!',
                                      description:
                                          'Yeni sahiplendirme ilanı oluşturmak, fotoğraflarını paylaşmak ve başvuruları değerlendirmek için giriş yapmalısın.',
                                      icon: Icons.add_circle_outline_rounded,
                                    ),
                                  );
                                },
                              );
                              return;
                            }

                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) => const AddCatScreen(),
                              ),
                            );
                          },
                        )
                      : null,
                  body: IndexedStack(
                    index: _currentIndex,
                    children: [
                      _buildListingsTab(profile, favoriteIds),
                      _buildFavoritesTab(profile, favoriteIds),
                      FeedScreen(
                        key: ValueKey('feed_$currentUserId'),
                        profile: profile,
                      ),
                      NotificationsScreen(
                        key: ValueKey('notif_$currentUserId'),
                      ),
                      ProfileScreen(
                        key: ValueKey('profile_$currentUserId'),
                        profile: profile,
                        onOpenQuiz: () => _openLivingQuizDialog(profile),
                      ),
                    ],
                  ),
                  bottomNavigationBar: StreamBuilder<QuerySnapshot>(
                    stream: isGuest
                        ? const Stream.empty()
                        : _firestoreService
                            .getNotificationsStream(currentUserId),
                    builder: (context, notifSnap) {
                      final unreadCount = isGuest
                          ? 0
                          : (notifSnap.data?.docs ?? const []).where((doc) {
                              final data =
                                  doc.data() as Map<String, dynamic>? ??
                                      const {};
                              return data['isRead'] != true;
                            }).length;

                      return BottomNavigationBar(
                        type: BottomNavigationBarType.fixed,
                        currentIndex: _currentIndex,
                        selectedItemColor: AppTheme.deepPlum,
                        unselectedItemColor:
                            AppTheme.deepPlum.withValues(alpha: 0.55),
                        onTap: _onBottomNavTap,
                        items: [
                          const BottomNavigationBarItem(
                            icon: Icon(Icons.pets_outlined),
                            activeIcon: Icon(Icons.pets),
                            label: 'İlanlar',
                          ),
                          const BottomNavigationBarItem(
                            icon: Icon(Icons.favorite_border),
                            activeIcon: Icon(Icons.favorite),
                            label: 'Favoriler',
                          ),
                          const BottomNavigationBarItem(
                            icon: Icon(Icons.dynamic_feed_outlined),
                            activeIcon: Icon(Icons.dynamic_feed),
                            label: 'Pati Akışı',
                          ),
                          BottomNavigationBarItem(
                            icon: Badge(
                              isLabelVisible: unreadCount > 0,
                              label: Text(
                                unreadCount > 99 ? '99+' : '$unreadCount',
                              ),
                              child: const Icon(Icons.notifications_outlined),
                            ),
                            activeIcon: Badge(
                              isLabelVisible: unreadCount > 0,
                              label: Text(
                                unreadCount > 99 ? '99+' : '$unreadCount',
                              ),
                              child: const Icon(Icons.notifications),
                            ),
                            label: 'Bildirimler',
                          ),
                          const BottomNavigationBarItem(
                            icon: Icon(Icons.person_outline),
                            activeIcon: Icon(Icons.person),
                            label: 'Profilim',
                          ),
                        ],
                      );
                    },
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildCatImage(String? photoPath) {
    if (photoPath == null || photoPath.trim().isEmpty) {
      return _placeholderBox();
    }

    final trimmed = photoPath.trim();
    final isNetwork =
        trimmed.startsWith('http://') || trimmed.startsWith('https://');

    if (isNetwork) {
      return Image.network(
        trimmed,
        width: 84,
        height: 84,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _placeholderBox(),
      );
    }

    final file = File(trimmed);
    if (file.existsSync()) {
      return Image.file(
        file,
        width: 84,
        height: 84,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _placeholderBox(),
      );
    }

    return _placeholderBox();
  }

  Widget _placeholderBox() {
    return Container(
      width: 84,
      height: 84,
      color: AppTheme.creamBackground,
      child: const Icon(Icons.pets, color: AppTheme.deepPlum),
    );
  }
}