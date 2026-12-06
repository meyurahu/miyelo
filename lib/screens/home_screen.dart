import 'package:flutter/material.dart';

import '../models/adoption_request_model.dart';
import '../models/cat_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import 'add_cat_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();

  String? _selectedCity;

  Future<void> _openLivingQuizDialog(UserModel? profile) async {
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
    final user = _authService.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Başvuru yapmak için önce giriş yapmalısın.'),
        ),
      );
      return;
    }

    if (profile != null && !profile.livingQuizCompleted) {
      await _openLivingQuizDialog(profile);
      profile = await _authService.getCurrentUserProfile();
    }

    final adopterName = (profile?.fullName.isNotEmpty ?? false)
        ? profile!.fullName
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
      livingConditionsNote: profile != null
          ? 'Uyum Puanı: ${profile.livingScore}/100 | ${profile.homeType} | File: ${profile.hasBalconyNet ? "Var" : "Yok"} | Diğer evcil: ${profile.hasOtherPets ? "Var" : "Yok"}'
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

  @override
  Widget build(BuildContext context) {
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

    return StreamBuilder<UserModel?>(
      stream: _authService.streamCurrentUserProfile(),
      builder: (context, profileSnapshot) {
        final profile = profileSnapshot.data;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Miyelo'),
            actions: [
              if (profile != null)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: ActionChip(
                    avatar: const Icon(
                      Icons.verified_outlined,
                      size: 18,
                      color: AppTheme.deepPlum,
                    ),
                    label: Text(
                      profile.livingQuizCompleted
                          ? '${profile.livingScore} Puan'
                          : 'Testi Çöz',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.deepPlum,
                      ),
                    ),
                    backgroundColor:
                        AppTheme.pastelPink.withValues(alpha: 0.25),
                    onPressed: () => _openLivingQuizDialog(profile),
                  ),
                ),
              IconButton(
                tooltip: 'Çıkış Yap',
                icon: const Icon(Icons.logout),
                onPressed: () => _authService.signOut(),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: AppTheme.deepPlum,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add),
            label: const Text('İlan Ekle'),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const AddCatScreen(),
                ),
              );
            },
          ),
          body: Column(
            children: [
              if (profile != null && !profile.livingQuizCompleted)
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
                                    color: AppTheme.deepPlum
                                        .withValues(alpha: 0.8),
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
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  scrollDirection: Axis.horizontal,
                  itemCount: cities.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final city = cities[index];
                    final isSelected = _selectedCity == city;
                    return ChoiceChip(
                      label: Text(city ?? 'Tüm Şehirler'),
                      selected: isSelected,
                      selectedColor:
                          AppTheme.pastelPink.withValues(alpha: 0.45),
                      onSelected: (_) {
                        setState(() => _selectedCity = city);
                      },
                    );
                  },
                ),
              ),
              Expanded(
                child: StreamBuilder<List<CatModel>>(
                  stream:
                      _firestoreService.getAvailableCats(city: _selectedCity),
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

                    final cats = snapshot.data ?? const [];
                    if (cats.isEmpty) {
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
                      itemCount: cats.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final cat = cats[index];
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(14),
                                      child: cat.photoUrls.isNotEmpty
                                          ? Image.network(
                                              cat.photoUrls.first,
                                              width: 76,
                                              height: 76,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, _, _) =>
                                                  _placeholderBox(),
                                            )
                                          : _placeholderBox(),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            cat.name,
                                            style: const TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                              color: AppTheme.deepPlum,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${cat.breed} • ${cat.gender} • ${cat.ageMonths} ay',
                                            style: TextStyle(
                                              color: AppTheme.deepPlum
                                                  .withValues(alpha: 0.75),
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            '${cat.city} / ${cat.district}',
                                            style: const TextStyle(
                                              fontSize: 13,
                                              color: AppTheme.softLavender,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                if (cat.description.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Text(cat.description),
                                ],
                                const SizedBox(height: 12),
                                ElevatedButton(
                                  onPressed: () =>
                                      _sendAdoptionRequest(cat, profile),
                                  child: const Text('Sahiplenme Başvurusu Yap'),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _placeholderBox() {
    return Container(
      width: 76,
      height: 76,
      color: AppTheme.creamBackground,
      child: const Icon(Icons.pets, color: AppTheme.deepPlum),
    );
  }
}