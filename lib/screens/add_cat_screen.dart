import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/cat_model.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';

class AddCatScreen extends StatefulWidget {
  const AddCatScreen({super.key});

  @override
  State<AddCatScreen> createState() => _AddCatScreenState();
}

class _AddCatScreenState extends State<AddCatScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firestoreService = FirestoreService();
  final _authService = AuthService();
  final _storageService = StorageService();
  final _picker = ImagePicker();

  final _nameController = TextEditingController();
  final _breedController = TextEditingController();
  final _ageMonthsController = TextEditingController();
  final _descriptionController = TextEditingController();

  static const _cityDistricts = {
    'İstanbul': [
      'Ataşehir',
      'Kadıköy',
      'Üsküdar',
      'Beşiktaş',
      'Beyoğlu',
      'Maltepe',
      'Kartal',
      'Pendik',
      'Sancaktepe',
      'Ümraniye',
      'Şişli',
      'Bakırköy',
    ],
    'Ankara': ['Çankaya', 'Yenimahalle', 'Keçiören', 'Etimesgut', 'Mamak'],
    'İzmir': ['Karşıyaka', 'Bornova', 'Konak', 'Buca', 'Alsancak', 'Urla'],
    'Bursa': ['Nilüfer', 'Osmangazi', 'Yıldırım', 'Mudanya'],
    'Trabzon': ['Ortahisar', 'Akçaabat', 'Yomra', 'Of'],
    'Kocaeli': ['İzmit', 'Gebze', 'Darıca', 'Kartepe'],
    'Balıkesir': ['Altıeylül', 'Karesi', 'Bandırma', 'Edremit', 'Marmara'],
  };

  static const _temperamentOptions = [
    'Oyuncu',
    'Uysal',
    'Sakin',
    'Kucak Sever',
    'Çocuklarla İyi',
    'Kedilerle İyi',
  ];

  final List<XFile> _selectedPhotos = [];
  final Set<String> _selectedTemperament = {'Uysal'};

  String _selectedGender = 'Dişi';
  String _selectedCity = 'İstanbul';
  String _selectedDistrict = 'Ataşehir';
  bool _isVaccinated = true;
  bool _isNeutered = false;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _breedController.dispose();
    _ageMonthsController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    try {
      final picked = await _picker.pickMultiImage(
        imageQuality: 80,
        maxWidth: 1280,
      );
      if (picked.isEmpty || !mounted) return;

      setState(() {
        for (final file in picked) {
          final exists = _selectedPhotos.any((p) => p.path == file.path);
          if (!exists && _selectedPhotos.length < 5) {
            _selectedPhotos.add(file);
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Fotoğraf seçilemedi: $e')),
      );
    }
  }

  void _makeCoverPhoto(int index) {
    if (index <= 0 || index >= _selectedPhotos.length) return;
    setState(() {
      final chosen = _selectedPhotos.removeAt(index);
      _selectedPhotos.insert(0, chosen);
    });
  }

  Future<void> _saveCatListing() async {
    if (!_formKey.currentState!.validate()) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('İlan eklemek için önce giriş yapmalısın.')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final ageMonths = int.tryParse(_ageMonthsController.text.trim()) ?? 0;
      final breed = _breedController.text.trim().isEmpty
          ? 'Melez / Tekir'
          : _breedController.text.trim();

      final uploadedPhotoUrls = <String>[];
      for (var i = 0; i < _selectedPhotos.length; i++) {
        final localFile = File(_selectedPhotos[i].path);
        final resolvedUrl = await _storageService.uploadImage(
          file: localFile,
          folder: 'cats',
          ownerId: user.uid,
        );
        uploadedPhotoUrls.add(resolvedUrl);
      }

      final currentProfile = await _authService.getCurrentUserProfile();
      final ownerUsername = currentProfile?.effectiveUsername.trim() ?? '';
      final resolvedOwnerName = ownerUsername.isNotEmpty
          ? '@$ownerUsername'
          : ((user.displayName?.trim().isNotEmpty ?? false)
              ? user.displayName!.trim()
              : (user.email?.split('@').first ?? 'Miyelo Üyesi'));

      final newCat = CatModel(
        id: '',
        name: _nameController.text.trim(),
        ageMonths: ageMonths,
        gender: _selectedGender,
        breed: breed,
        city: _selectedCity,
        district: _selectedDistrict,
        isVaccinated: _isVaccinated,
        isNeutered: _isNeutered,
        temperament: _selectedTemperament.toList(),
        description: _descriptionController.text.trim(),
        photoUrls: uploadedPhotoUrls,
        ownerId: user.uid,
        ownerName: resolvedOwnerName,
        status: 'available',
        createdAt: DateTime.now(),
      );

      await _firestoreService.addCat(newCat);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kedi ilanı başarıyla eklendi!')),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('İlan kaydedilirken hata oluştu: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final districts = _cityDistricts[_selectedCity] ?? const <String>[];
    final currentDistrict = districts.contains(_selectedDistrict)
        ? _selectedDistrict
        : districts.first;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Yeni Kedi İlanı Ekle'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Fotoğraflar (En fazla 5 • İlk fotoğraf kapaktır)',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.deepPlum,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 116,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      InkWell(
                        onTap: _isSaving ? null : _pickPhotos,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          width: 104,
                          height: 112,
                          decoration: BoxDecoration(
                            color: AppTheme.pastelPink.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: AppTheme.deepPlum.withValues(alpha: 0.35),
                            ),
                          ),
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_photo_alternate_outlined,
                                color: AppTheme.deepPlum,
                                size: 30,
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Fotoğraf Seç',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.deepPlum,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ...List.generate(_selectedPhotos.length, (index) {
                        final photo = _selectedPhotos[index];
                        final isCover = index == 0;
                        return Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: SizedBox(
                            width: 104,
                            height: 112,
                            child: Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: Image.file(
                                    File(photo.path),
                                    width: 104,
                                    height: 112,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                Positioned(
                                  top: 6,
                                  left: 6,
                                  child: GestureDetector(
                                    onTap: _isSaving || isCover
                                        ? null
                                        : () => _makeCoverPhoto(index),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isCover
                                            ? AppTheme.deepPlum
                                            : Colors.black.withValues(
                                                alpha: 0.65,
                                              ),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        isCover ? 'Kapak' : 'Kapak Yap',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 6,
                                  right: 6,
                                  child: GestureDetector(
                                    onTap: _isSaving
                                        ? null
                                        : () {
                                            setState(() {
                                              _selectedPhotos.removeAt(index);
                                            });
                                          },
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        color: Colors.black54,
                                        shape: BoxShape.circle,
                                      ),
                                      padding: const EdgeInsets.all(2),
                                      child: const Icon(
                                        Icons.close,
                                        size: 16,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nameController,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Kedi Adı *',
                    hintText: 'Örn: Pamuk',
                    prefixIcon: Icon(Icons.pets_outlined),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Lütfen kedinin adını girin';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _breedController,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Cins',
                          hintText: 'Örn: Tekir, Sarman',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _ageMonthsController,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Yaş (Ay) *',
                          hintText: 'Örn: 6',
                        ),
                        validator: (value) {
                          final parsed = int.tryParse(value?.trim() ?? '');
                          if (parsed == null || parsed < 0) {
                            return 'Geçerli bir ay girin';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _selectedGender,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Cinsiyet',
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Dişi', child: Text('Dişi')),
                    DropdownMenuItem(value: 'Erkek', child: Text('Erkek')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _selectedGender = value);
                    }
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _selectedCity,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Şehir',
                          prefixIcon: Icon(
                            Icons.location_city_outlined,
                            size: 20,
                          ),
                          prefixIconConstraints: BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 14,
                          ),
                        ),
                        items: _cityDistricts.keys
                            .map(
                              (city) => DropdownMenuItem<String>(
                                value: city,
                                child: Text(
                                  city,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() {
                              _selectedCity = value;
                              _selectedDistrict =
                                  _cityDistricts[value]!.first;
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(_selectedCity),
                        initialValue: currentDistrict,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'İlçe',
                          prefixIcon: Icon(
                            Icons.place_outlined,
                            size: 20,
                          ),
                          prefixIconConstraints: BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 14,
                          ),
                        ),
                        items: districts
                            .map(
                              (district) => DropdownMenuItem<String>(
                                value: district,
                                child: Text(
                                  district,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _selectedDistrict = value);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  'Mizaç ve Özellikler',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.deepPlum,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: _temperamentOptions.map((tag) {
                    final selected = _selectedTemperament.contains(tag);
                    return FilterChip(
                      label: Text(tag),
                      selected: selected,
                      selectedColor:
                          AppTheme.pastelPink.withValues(alpha: 0.45),
                      onSelected: (isSelected) {
                        setState(() {
                          if (isSelected) {
                            _selectedTemperament.add(tag);
                          } else {
                            _selectedTemperament.remove(tag);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 4,
                  textInputAction: TextInputAction.newline,
                  decoration: const InputDecoration(
                    labelText: 'Açıklama *',
                    hintText: 'Huyları, alışkanlıkları ve yuva beklentisi...',
                    alignLabelWithHint: true,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Lütfen kısa bir açıklama girin';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: AppTheme.deepPlum,
                  title: const Text('Aşıları Tam'),
                  value: _isVaccinated,
                  onChanged: (value) => setState(() => _isVaccinated = value),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: AppTheme.deepPlum,
                  title: const Text('Kısırlaştırılmış'),
                  value: _isNeutered,
                  onChanged: (value) => setState(() => _isNeutered = value),
                ),
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: _isSaving ? null : _saveCatListing,
                  child: _isSaving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : const Text('İlanı Yayınla'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}