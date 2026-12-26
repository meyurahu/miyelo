import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/adoption_request_model.dart';
import '../models/cat_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import '../utils/turkey_locations.dart';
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

  // Gelişmiş filtre durumları
  String? _selectedCity;
  String? _selectedDistrict;
  String? _selectedGender;
  String _selectedAgeRange = 'all'; // all, 0_3, 4_6, 7_12, 12_plus
  final Set<String> _selectedTemperaments = {};

  // Spam engeli için başvuru yapılan / gönderilmekte olan ilanlar
  final Set<String> _appliedCatIds = {};
  final Set<String> _submittingCatIds = {};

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

  int get _activeFilterCount {
    var count = 0;
    if (_selectedCity != null && _selectedCity!.isNotEmpty) count++;
    if (_selectedDistrict != null && _selectedDistrict!.isNotEmpty) count++;
    if (_selectedGender != null && _selectedGender!.isNotEmpty) count++;
    if (_selectedAgeRange != 'all') count++;
    if (_selectedTemperaments.isNotEmpty) count += _selectedTemperaments.length;
    return count;
  }

  void _resetFilters() {
    setState(() {
      _selectedCity = null;
      _selectedDistrict = null;
      _selectedGender = null;
      _selectedAgeRange = 'all';
      _selectedTemperaments.clear();
    });
  }

  bool _matchesFilters(CatModel cat) {
    if (_selectedCity != null &&
        _selectedCity!.isNotEmpty &&
        cat.city.trim() != _selectedCity!.trim()) {
      return false;
    }

    if (_selectedDistrict != null &&
        _selectedDistrict!.isNotEmpty &&
        cat.district.trim() != _selectedDistrict!.trim()) {
      return false;
    }

    if (_selectedGender != null &&
        _selectedGender!.isNotEmpty &&
        cat.gender.trim().toLowerCase() !=
            _selectedGender!.trim().toLowerCase()) {
      return false;
    }

    final age = cat.ageMonths;
    switch (_selectedAgeRange) {
      case '0_3':
        if (age < 0 || age > 3) return false;
        break;
      case '4_6':
        if (age < 4 || age > 6) return false;
        break;
      case '7_12':
        if (age < 7 || age > 12) return false;
        break;
      case '12_plus':
        if (age <= 12) return false;
        break;
    }

    if (_selectedTemperaments.isNotEmpty) {
      final catTempLower =
          cat.temperament.map((e) => e.trim().toLowerCase()).toSet();
      final matchesAll = _selectedTemperaments.every(
        (tag) => catTempLower.contains(tag.trim().toLowerCase()),
      );
      if (!matchesAll) return false;
    }

    return true;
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

  Future<void> _openFilterSheet() async {
    String? tempCity = _selectedCity;
    String? tempDistrict = _selectedDistrict;
    String? tempGender = _selectedGender;
    String tempAgeRange = _selectedAgeRange;
    final tempTemperaments = Set<String>.from(_selectedTemperaments);

    final ageOptions = [
      {'key': 'all', 'label': 'Tümü'},
      {'key': '0_3', 'label': '0-3 ay'},
      {'key': '4_6', 'label': '4-6 ay'},
      {'key': '7_12', 'label': '7-12 ay'},
      {'key': '12_plus', 'label': '12+ ay'},
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.creamBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final districts = tempCity != null
                ? (AppLocations.cityDistricts[tempCity!] ?? const <String>[])
                : const <String>[];

            return SafeArea(
              child: DraggableScrollableSheet(
                expand: false,
                initialChildSize: 0.78,
                minChildSize: 0.5,
                maxChildSize: 0.92,
                builder: (_, scrollController) {
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: AppTheme.deepPlum.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Icon(Icons.tune, color: AppTheme.deepPlum),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'İlanları Filtrele',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.deepPlum,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                setSheetState(() {
                                  tempCity = null;
                                  tempDistrict = null;
                                  tempGender = null;
                                  tempAgeRange = 'all';
                                  tempTemperaments.clear();
                                });
                              },
                              child: const Text('Temizle'),
                            ),
                          ],
                        ),
                        const Divider(height: 16),
                        Expanded(
                          child: ListView(
                            controller: scrollController,
                            children: [
                              const Text(
                                'Şehir',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.deepPlum,
                                ),
                              ),
                              const SizedBox(height: 6),
                              DropdownButtonFormField<String?>(
                                initialValue: tempCity,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  hintText: 'Tüm Şehirler',
                                  prefixIcon: Icon(
                                    Icons.location_city_outlined,
                                    size: 20,
                                  ),
                                ),
                                items: [
                                  const DropdownMenuItem<String?>(
                                    value: null,
                                    child: Text('Tüm Şehirler'),
                                  ),
                                  ...AppLocations.cities.map(
                                    (city) => DropdownMenuItem<String?>(
                                      value: city,
                                      child: Text(city),
                                    ),
                                  ),
                                ],
                                onChanged: (val) {
                                  setSheetState(() {
                                    tempCity = val;
                                    tempDistrict = null;
                                  });
                                },
                              ),
                              const SizedBox(height: 14),
                              const Text(
                                'İlçe',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.deepPlum,
                                ),
                              ),
                              const SizedBox(height: 6),
                              DropdownButtonFormField<String?>(
                                key: ValueKey(tempCity ?? 'all_cities'),
                                initialValue: tempDistrict,
                                isExpanded: true,
                                decoration: InputDecoration(
                                  hintText: tempCity == null
                                      ? 'Önce şehir seçin'
                                      : 'Tüm İlçeler',
                                  prefixIcon: const Icon(
                                    Icons.place_outlined,
                                    size: 20,
                                  ),
                                ),
                                items: tempCity == null
                                    ? const []
                                    : [
                                        const DropdownMenuItem<String?>(
                                          value: null,
                                          child: Text('Tüm İlçeler'),
                                        ),
                                        ...districts.map(
                                          (d) => DropdownMenuItem<String?>(
                                            value: d,
                                            child: Text(d),
                                          ),
                                        ),
                                      ],
                                onChanged: tempCity == null
                                    ? null
                                    : (val) {
                                        setSheetState(() => tempDistrict = val);
                                      },
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Cinsiyet',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.deepPlum,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                children: [null, 'Dişi', 'Erkek'].map((g) {
                                  final selected = tempGender == g;
                                  return ChoiceChip(
                                    label: Text(g ?? 'Tümü'),
                                    selected: selected,
                                    selectedColor: AppTheme.pastelPink
                                        .withValues(alpha: 0.45),
                                    onSelected: (_) {
                                      setSheetState(() => tempGender = g);
                                    },
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Yaş (Ay)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.deepPlum,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: ageOptions.map((opt) {
                                  final selected = tempAgeRange == opt['key'];
                                  return ChoiceChip(
                                    label: Text(opt['label']!),
                                    selected: selected,
                                    selectedColor: AppTheme.pastelPink
                                        .withValues(alpha: 0.45),
                                    onSelected: (_) {
                                      setSheetState(
                                        () => tempAgeRange = opt['key']!,
                                      );
                                    },
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Mizaç ve Özellikler',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.deepPlum,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children:
                                    AppLocations.temperamentOptions.map((tag) {
                                  final selected =
                                      tempTemperaments.contains(tag);
                                  return FilterChip(
                                    label: Text(tag),
                                    selected: selected,
                                    selectedColor: AppTheme.pastelPink
                                        .withValues(alpha: 0.45),
                                    onSelected: (isSelected) {
                                      setSheetState(() {
                                        if (isSelected) {
                                          tempTemperaments.add(tag);
                                        } else {
                                          tempTemperaments.remove(tag);
                                        }
                                      });
                                    },
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 16),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            setState(() {
                              _selectedCity = tempCity;
                              _selectedDistrict = tempDistrict;
                              _selectedGender = tempGender;
                              _selectedAgeRange = tempAgeRange;
                              _selectedTemperaments
                                ..clear()
                                ..addAll(tempTemperaments);
                            });
                            Navigator.pop(sheetContext);
                          },
                          child: const Text('Filtreleri Uygula'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        );
      },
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
                      title:
                          const Text('Düzenli mama ve veteriner bütçem hazır'),
                      subtitle: const Text('+20 puan'),
                      value: hasDedicatedBudget,
                      activeTrackColor: AppTheme.pastelPink,
                      onChanged: (val) {
                        setDialogState(() => hasDedicatedBudget = val);
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title:
                          const Text('Evde gün boyu uzun süre yalnız kalmaz'),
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
    if (_submittingCatIds.contains(cat.id) || _appliedCatIds.contains(cat.id)) {
      if (mounted && _appliedCatIds.contains(cat.id)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${cat.name} için zaten başvuru yaptın.'),
          ),
        );
      }
      return;
    }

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

    setState(() => _submittingCatIds.add(cat.id));

    try {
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

      await _firestoreService.submitAdoptionRequest(request);
      if (!mounted) return;
      setState(() => _appliedCatIds.add(cat.id));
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
    } finally {
      if (mounted) {
        setState(() => _submittingCatIds.remove(cat.id));
      }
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
    required bool isAppliedRemotely,
  }) {
    final photoCount = cat.photoUrls.length;
    final isOwnListing =
        currentUserId.isNotEmpty && cat.ownerId == currentUserId;
    final isAdopted = cat.status.trim().toLowerCase() == 'adopted';
    final isApplied = isAppliedRemotely || _appliedCatIds.contains(cat.id);
    final isSubmitting = _submittingCatIds.contains(cat.id);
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
            else if (isApplied)
              OutlinedButton.icon(
                onPressed: null,
                icon: const Icon(Icons.check_circle_outline, size: 18),
                label: const Text('Başvuru Yapıldı'),
              )
            else
              ElevatedButton(
                onPressed: isSubmitting
                    ? null
                    : () => _sendAdoptionRequest(cat, profile),
                child: isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Sahiplenme Başvurusu Yap'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildListingsTab(
    UserModel? profile,
    Set<String> favoriteIds,
    Set<String> remoteAppliedCatIds,
  ) {
    final currentUserId = _authService.currentUser?.uid ?? '';
    final filterCount = _activeFilterCount;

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
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              OutlinedButton.icon(
                onPressed: _openFilterSheet,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.deepPlum,
                  backgroundColor: filterCount > 0
                      ? AppTheme.pastelPink.withValues(alpha: 0.35)
                      : null,
                  side: BorderSide(
                    color: AppTheme.deepPlum.withValues(alpha: 0.45),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.tune, size: 18),
                label: Text(
                  filterCount > 0 ? 'Filtrele ($filterCount)' : 'Filtrele',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              if (filterCount > 0) ...[
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: _resetFilters,
                  icon: const Icon(Icons.close, size: 16),
                  label: const Text('Temizle'),
                ),
              ],
            ],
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
                  .where(_matchesFilters)
                  .toList();

              if (allCats.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      filterCount > 0
                          ? 'Seçtiğin filtrelere uygun ilan bulunamadı.'
                          : 'Şu an gösterilecek sahiplendirme ilanı bulunmuyor.',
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
                itemCount: allCats.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final cat = allCats[index];
                  return _buildCatCard(
                    cat: cat,
                    profile: profile,
                    currentUserId: currentUserId,
                    isFavorite: favoriteIds.contains(cat.id),
                    isAppliedRemotely: remoteAppliedCatIds.contains(cat.id),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFavoritesTab(
    UserModel? profile,
    Set<String> favoriteIds,
    Set<String> remoteAppliedCatIds,
  ) {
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
              isAppliedRemotely: remoteAppliedCatIds.contains(cat.id),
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

                return StreamBuilder<List<AdoptionRequestModel>>(
                  stream: isGuest
                      ? Stream.value(const <AdoptionRequestModel>[])
                      : _firestoreService.getMyAdoptionRequests(currentUserId),
                  builder: (context, reqSnapshot) {
                    final remoteAppliedCatIds =
                        (reqSnapshot.data ?? const <AdoptionRequestModel>[])
                            .where((r) {
                              final s = r.status.trim().toLowerCase();
                              return s == 'pending' || s == 'approved';
                            })
                            .map((r) => r.catId)
                            .toSet();

                    return Scaffold(
                      appBar: _currentIndex == 4
                          ? null
                          : AppBar(
                              title: Text(_screenTitle),
                              actions: [
                                if (isGuest && _currentIndex == 0)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 12),
                                    child: ElevatedButton(
                                      onPressed: () =>
                                          Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => const AuthScreen(),
                                        ),
                                      ),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppTheme.deepPlum,
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 8,
                                        ),
                                        minimumSize: const Size(0, 36),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                      ),
                                      child: const Text(
                                        'Giriş Yap',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  )
                                else if (!isGuest && _currentIndex == 0)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 12),
                                    child: Tooltip(
                                      message: 'Kullanıcı Ara',
                                      child: InkWell(
                                        onTap: _openSearchUsers,
                                        borderRadius: BorderRadius.circular(12),
                                        child: Container(
                                          width: 38,
                                          height: 38,
                                          decoration: BoxDecoration(
                                            color: AppTheme.pastelPink
                                                .withValues(alpha: 0.22),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            border: Border.all(
                                              color: AppTheme.deepPlum,
                                              width: 1.5,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.search_rounded,
                                            color: AppTheme.deepPlum,
                                            size: 22,
                                          ),
                                        ),
                                      ),
                                    ),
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
                                          icon:
                                              Icons.add_circle_outline_rounded,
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
                          _buildListingsTab(
                            profile,
                            favoriteIds,
                            remoteAppliedCatIds,
                          ),
                          _buildFavoritesTab(
                            profile,
                            favoriteIds,
                            remoteAppliedCatIds,
                          ),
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
                                  child:
                                      const Icon(Icons.notifications_outlined),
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