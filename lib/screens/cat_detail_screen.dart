import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/cat_model.dart';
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
  int _currentPage = 0;
  late bool _isFavorite;

  @override
  void initState() {
    super.initState();
    _isFavorite = widget.isFavorite;
  }

  @override
  void didUpdateWidget(covariant CatDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isFavorite != widget.isFavorite) {
      _isFavorite = widget.isFavorite;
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

  Widget _buildSlideImage(String photoPath) {
    final trimmed = photoPath.trim();
    final isNetwork =
        trimmed.startsWith('http://') || trimmed.startsWith('https://');

    if (isNetwork) {
      return Image.network(
        trimmed,
        width: double.infinity,
        height: 290,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _emptyGalleryPlaceholder(),
      );
    }

    final file = File(trimmed);
    if (file.existsSync()) {
      return Image.file(
        file,
        width: double.infinity,
        height: 290,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _emptyGalleryPlaceholder(),
      );
    }

    return _emptyGalleryPlaceholder();
  }

  Widget _emptyGalleryPlaceholder() {
    return Container(
      width: double.infinity,
      height: 290,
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
    final cat = widget.cat;
    final photos = cat.photoUrls;
    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    final isOwnListing =
        currentUserId.isNotEmpty && cat.ownerId == currentUserId;

    return Scaffold(
      appBar: AppBar(
        title: Text(cat.name),
        actions: [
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
                height: 290,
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