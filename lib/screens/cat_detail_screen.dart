import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/cat_model.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import 'adoption_requests_screen.dart';
import 'auth_screen.dart';

class CatDetailScreen extends StatefulWidget {
  final CatModel cat;
  final VoidCallback onApplyPressed;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;

  const CatDetailScreen({
    super.key,
    required this.cat,
    required this.onApplyPressed,
    this.isFavorite = false,
    this.onToggleFavorite,
  });

  @override
  State<CatDetailScreen> createState() => _CatDetailScreenState();
}

class _CatDetailScreenState extends State<CatDetailScreen> {
  final PageController _pageController = PageController();
  final FirestoreService _firestoreService = FirestoreService();
  int _currentPage = 0;
  late bool _isFavorite;
  late CatModel _cat;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _isFavorite = widget.isFavorite;
    _cat = widget.cat;
  }

  @override
  void didUpdateWidget(covariant CatDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isFavorite != widget.isFavorite) {
      _isFavorite = widget.isFavorite;
    }
    if (oldWidget.cat != widget.cat) {
      _cat = widget.cat;
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _handleFavoriteTap() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('İlanları favorilemek için giriş yapmalısın.'),
        ),
      );
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const AuthScreen()),
      );
      return;
    }

    setState(() => _isFavorite = !_isFavorite);
    widget.onToggleFavorite?.call();
  }

  Future<void> _handleEditListing() async {
    final nameController = TextEditingController(text: _cat.name);
    final breedController = TextEditingController(text: _cat.breed);
    final ageController = TextEditingController(text: _cat.ageMonths.toString());
    final cityController = TextEditingController(text: _cat.city);
    final districtController = TextEditingController(text: _cat.district);
    final descriptionController = TextEditingController(text: _cat.description);

    String gender = _cat.gender;
    bool isVaccinated = _cat.isVaccinated;
    bool isNeutered = _cat.isNeutered;
    bool isSaving = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.creamBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'İlanı Düzenle',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.deepPlum,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: nameController,
                      decoration: const InputDecoration(labelText: 'Kedi Adı'),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: breedController,
                            decoration: const InputDecoration(labelText: 'Irk'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: ageController,
                            keyboardType: TextInputType.number,
                            decoration:
                                const InputDecoration(labelText: 'Yaş (Ay)'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue:
                          (gender == 'Erkek' || gender == 'Dişi')
                              ? gender
                              : 'Erkek',
                      decoration: const InputDecoration(labelText: 'Cinsiyet'),
                      items: const [
                        DropdownMenuItem(value: 'Erkek', child: Text('Erkek')),
                        DropdownMenuItem(value: 'Dişi', child: Text('Dişi')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setModalState(() => gender = val);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: cityController,
                            decoration:
                                const InputDecoration(labelText: 'Şehir'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: districtController,
                            decoration: const InputDecoration(labelText: 'İlçe'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Aşıları Tam'),
                      value: isVaccinated,
                      onChanged: (val) =>
                          setModalState(() => isVaccinated = val),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Kısırlaştırılmış'),
                      value: isNeutered,
                      onChanged: (val) => setModalState(() => isNeutered = val),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: descriptionController,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Açıklama'),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: isSaving
                          ? null
                          : () async {
                              final newName = nameController.text.trim();
                              if (newName.isEmpty) return;

                              setModalState(() => isSaving = true);
                              final newAge =
                                  int.tryParse(ageController.text.trim()) ??
                                      _cat.ageMonths;
                              final newBreed = breedController.text.trim();
                              final newCity = cityController.text.trim();
                              final newDistrict =
                                  districtController.text.trim();
                              final newDesc = descriptionController.text.trim();

                              try {
                                await FirebaseFirestore.instance
                                    .collection('cats')
                                    .doc(_cat.id)
                                    .update({
                                  'name': newName,
                                  'breed': newBreed,
                                  'ageMonths': newAge,
                                  'gender': gender,
                                  'city': newCity,
                                  'district': newDistrict,
                                  'isVaccinated': isVaccinated,
                                  'isNeutered': isNeutered,
                                  'description': newDesc,
                                });

                                if (mounted) {
                                  setState(() {
                                    _cat = CatModel(
                                      id: _cat.id,
                                      name: newName,
                                      breed: newBreed,
                                      gender: gender,
                                      ageMonths: newAge,
                                      city: newCity,
                                      district: newDistrict,
                                      description: newDesc,
                                      photoUrls: _cat.photoUrls,
                                      isVaccinated: isVaccinated,
                                      isNeutered: isNeutered,
                                      temperament: _cat.temperament,
                                      ownerId: _cat.ownerId,
                                      ownerName: _cat.ownerName,
                                      status: _cat.status,
                                      createdAt: _cat.createdAt,
                                    );
                                  });
                                }

                                if (sheetContext.mounted) {
                                  Navigator.of(sheetContext).pop();
                                }
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('İlan güncellendi.'),
                                    ),
                                  );
                                }
                              } catch (e) {
                                setModalState(() => isSaving = false);
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content:
                                          Text('Güncellenirken hata: $e'),
                                    ),
                                  );
                                }
                              }
                            },
                      child: isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Değişiklikleri Kaydet'),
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

  Future<void> _handleDeleteListing() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('İlanı Sil'),
        content: Text(
          '${_cat.name} ilanını kalıcı olarak silmek istediğine emin misin?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(
              'Sil',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      await _firestoreService.deleteCatListing(_cat.id);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('İlan silindi.')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('İlan silinirken hata oluştu: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  Widget _buildSlideImage(String photoPath) {
    final trimmed = photoPath.trim();
    final isNetwork =
        trimmed.startsWith('http://') || trimmed.startsWith('https://');

    if (isNetwork) {
      return Container(
        width: double.infinity,
        height: 320,
        color: AppTheme.creamBackground,
        child: Image.network(
          trimmed,
          width: double.infinity,
          height: 320,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) {
            debugPrint('GÖRSEL HATASI ($trimmed): $error');
            return _emptyGalleryPlaceholder();
          },
        ),
      );
    }

    final file = File(trimmed);
    if (file.existsSync()) {
      return Container(
        width: double.infinity,
        height: 320,
        color: AppTheme.creamBackground,
        child: Image.file(
          file,
          width: double.infinity,
          height: 320,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) {
            debugPrint('YEREL GÖRSEL HATASI ($trimmed): $error');
            return _emptyGalleryPlaceholder();
          },
        ),
      );
    }

    return _emptyGalleryPlaceholder();
  }

  Widget _emptyGalleryPlaceholder() {
    return Container(
      width: double.infinity,
      height: 320,
      color: AppTheme.creamBackground,
      child: const Center(
        child: Icon(
          Icons.pets,
          size: 56,
          color: AppTheme.deepPlum,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cat = _cat;
    final photos = cat.photoUrls;
    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    final isOwnListing =
        currentUserId.isNotEmpty && cat.ownerId == currentUserId;

    return Scaffold(
      appBar: AppBar(
        title: Text(cat.name),
        actions: [
          if (isOwnListing) ...[
            IconButton(
              tooltip: 'İlanı Düzenle',
              icon: const Icon(
                Icons.edit_outlined,
                color: AppTheme.deepPlum,
              ),
              onPressed: _handleEditListing,
            ),
            IconButton(
              tooltip: 'İlanı Sil',
              icon: _isDeleting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(
                      Icons.delete_outline,
                      color: Colors.redAccent,
                    ),
              onPressed: _isDeleting ? null : _handleDeleteListing,
            ),
          ],
          IconButton(
            tooltip: _isFavorite ? 'Favorilerden Çıkar' : 'Favorilere Ekle',
            icon: Icon(
              _isFavorite ? Icons.favorite : Icons.favorite_border,
              color: _isFavorite ? Colors.redAccent : AppTheme.deepPlum,
            ),
            onPressed: _handleFavoriteTap,
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 320,
                child: Stack(
                  children: [
                    photos.isNotEmpty
                        ? PageView.builder(
                            controller: _pageController,
                            itemCount: photos.length,
                            onPageChanged: (index) {
                              setState(() => _currentPage = index);
                            },
                            itemBuilder: (context, index) {
                              return _buildSlideImage(photos[index]);
                            },
                          )
                        : _emptyGalleryPlaceholder(),
                    if (photos.length > 1)
                      Positioned(
                        top: 12,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${_currentPage + 1} / ${photos.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    if (photos.length > 1)
                      Positioned(
                        bottom: 12,
                        left: 0,
                        right: 0,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(photos.length, (index) {
                            final active = index == _currentPage;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: active ? 18 : 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: active
                                    ? Colors.white
                                    : Colors.white.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            );
                          }),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cat.name,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.deepPlum,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${cat.breed} • ${cat.gender} • ${cat.ageMonths} ay',
                      style: TextStyle(
                        fontSize: 15,
                        color: AppTheme.deepPlum.withValues(alpha: 0.8),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${cat.city} / ${cat.district}',
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppTheme.softLavender,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Chip(
                          avatar: Icon(
                            cat.isVaccinated
                                ? Icons.check_circle
                                : Icons.info_outline,
                            size: 18,
                            color: AppTheme.deepPlum,
                          ),
                          label: Text(
                            cat.isVaccinated
                                ? 'Aşıları Tam'
                                : 'Aşı Eksik/Bilinmiyor',
                          ),
                        ),
                        Chip(
                          avatar: Icon(
                            cat.isNeutered
                                ? Icons.check_circle
                                : Icons.info_outline,
                            size: 18,
                            color: AppTheme.deepPlum,
                          ),
                          label: Text(
                            cat.isNeutered
                                ? 'Kısırlaştırılmış'
                                : 'Kısırlaştırılmamış',
                          ),
                        ),
                      ],
                    ),
                    if (cat.temperament.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      const Text(
                        'Mizaç ve Özellikler',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.deepPlum,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: cat.temperament
                            .map(
                              (tag) => Chip(
                                label: Text(tag),
                                backgroundColor:
                                    AppTheme.pastelPink.withValues(alpha: 0.3),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                    if (cat.description.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      const Text(
                        'Açıklama',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.deepPlum,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        cat.description,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.5,
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    if (isOwnListing)
                      ElevatedButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const AdoptionRequestsScreen(
                                initialTabIndex: 0,
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.inbox_outlined),
                        label: const Text(
                          'Bu Senin İlanın • Gelen Başvuruları Gör',
                        ),
                      )
                    else
                      ElevatedButton(
                        onPressed: widget.onApplyPressed,
                        child: const Text('Sahiplenme Başvurusu Yap'),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}