import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/followup_check_model.dart';
import '../services/firestore_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';

class FollowupChecksScreen extends StatefulWidget {
  const FollowupChecksScreen({super.key});

  @override
  State<FollowupChecksScreen> createState() => _FollowupChecksScreenState();
}

class _FollowupChecksScreenState extends State<FollowupChecksScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final StorageService _storageService = StorageService();
  final ImagePicker _picker = ImagePicker();
  final Map<String, String> _catNameCache = <String, String>{};
  final Set<String> _loadingCatNames = <String>{};

  late final String _userId;
  late final Stream<List<FollowupCheckModel>> _followupsStream;

  @override
  void initState() {
    super.initState();
    _userId = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (_userId.isNotEmpty) {
      _followupsStream = _firestoreService.getFollowupsForAdopter(_userId);
    } else {
      _followupsStream = const Stream.empty();
    }
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();
    return '$day.$month.$year';
  }

  String _resolveCatName(String catId) {
    final cleanId = catId.trim();
    if (cleanId.isEmpty) return 'Kedi';

    final cached = _catNameCache[cleanId];
    if (cached != null && cached.isNotEmpty) return cached;

    if (!_loadingCatNames.contains(cleanId)) {
      _loadingCatNames.add(cleanId);
      FirebaseFirestore.instance
          .collection('cats')
          .doc(cleanId)
          .get()
          .then((snap) {
        _loadingCatNames.remove(cleanId);
        if (!mounted || !snap.exists) return;
        final name = (snap.data()?['name'] ?? '').toString().trim();
        if (name.isNotEmpty) {
          setState(() => _catNameCache[cleanId] = name);
        }
      }).catchError((_) {
        _loadingCatNames.remove(cleanId);
      });
    }

    return 'Kedi';
  }

  Color _statusColor(String status, bool isOverdue) {
    if (status == 'submitted') return Colors.green.shade700;
    if (isOverdue) return Colors.redAccent;
    return AppTheme.deepPlum;
  }

  String _statusLabel(String status, bool isOverdue) {
    if (status == 'submitted') return 'Rapor Gönderildi';
    if (isOverdue) return 'Gecikti';
    return 'Bekliyor';
  }

  Future<void> _openReportSheet(FollowupCheckModel followup) async {
    final noteController = TextEditingController(text: followup.healthNote);
    XFile? pickedPhoto;
    bool isSubmitting = false;

    await showModalBottomSheet<void>(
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
                    Text(
                      '${followup.dayMilestone}. Gün Takip Raporu',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.deepPlum,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${_resolveCatName(followup.catId)} nasıl? Kısaca durumunu yazıp istersen güncel bir fotoğraf ekleyebilirsin.',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: AppTheme.deepPlum.withValues(alpha: 0.75),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: noteController,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Sağlık ve uyum notu',
                        hintText: 'İştahı, enerjisi, aşı durumu...',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (pickedPhoto != null) ...[
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              width: double.infinity,
                              height: 180,
                              color: Colors.white,
                              child: Image.file(
                                File(pickedPhoto!.path),
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                          Positioned(
                            top: 6,
                            right: 6,
                            child: GestureDetector(
                              onTap: () =>
                                  setModalState(() => pickedPhoto = null),
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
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
                      const SizedBox(height: 10),
                    ],
                    OutlinedButton.icon(
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              final file = await _picker.pickImage(
                                source: ImageSource.gallery,
                                imageQuality: 80,
                                maxWidth: 1280,
                              );
                              if (file == null) return;
                              setModalState(() => pickedPhoto = file);
                            },
                      icon: const Icon(Icons.photo_outlined),
                      label: Text(
                        pickedPhoto == null
                            ? 'Güncel Fotoğraf Ekle (İsteğe Bağlı)'
                            : 'Fotoğrafı Değiştir',
                      ),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              final note = noteController.text.trim();
                              if (note.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Lütfen kısa bir sağlık/uyum notu yaz.',
                                    ),
                                  ),
                                );
                                return;
                              }

                              setModalState(() => isSubmitting = true);
                              try {
                                String? uploadedUrl = followup.photoUrl;
                                if (pickedPhoto != null) {
                                  uploadedUrl =
                                      await _storageService.uploadImage(
                                    file: File(pickedPhoto!.path),
                                    folder: 'followups',
                                    ownerId: _userId,
                                  );
                                }

                                await _firestoreService.submitFollowupReport(
                                  followupId: followup.id,
                                  healthNote: note,
                                  photoUrl: uploadedUrl,
                                );

                                if (sheetContext.mounted) {
                                  Navigator.of(sheetContext).pop();
                                }
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Takip raporun başarıyla gönderildi!',
                                      ),
                                    ),
                                  );
                                }
                              } catch (e) {
                                setModalState(() => isSubmitting = false);
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content:
                                          Text('Rapor gönderilemedi: $e'),
                                    ),
                                  );
                                }
                              }
                            },
                      child: isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Raporu Gönder'),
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

  Widget _buildFollowupCard(FollowupCheckModel item) {
    final isSubmitted = item.status == 'submitted';
    final isOverdue = !isSubmitted && item.dueDate.isBefore(DateTime.now());
    final statusColor = _statusColor(item.status, isOverdue);
    final statusText = _statusLabel(item.status, isOverdue);
    final catName = _resolveCatName(item.catId);
    final photoUrl = (item.photoUrl ?? '').trim();

    return Card(
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppTheme.pastelPink.withValues(alpha: 0.35),
                  child: Text(
                    '${item.dayMilestone}g',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: AppTheme.deepPlum,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$catName • ${item.dayMilestone}. Gün Kontrolü',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: AppTheme.deepPlum,
                        ),
                      ),
                      Text(
                        'Tarih: ${_formatDate(item.dueDate)}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.deepPlum.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    statusText,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            if (isSubmitted && (item.healthNote ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                item.healthNote!.trim(),
                style: const TextStyle(fontSize: 14, height: 1.4),
              ),
            ],
            if (isSubmitted && photoUrl.isNotEmpty) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: double.infinity,
                  height: 200,
                  color: AppTheme.creamBackground,
                  child: Image.network(
                    photoUrl,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
            if (!isSubmitted) ...[
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () => _openReportSheet(item),
                icon: const Icon(Icons.edit_note_rounded, size: 20),
                label: const Text('Rapor Gönder'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.creamBackground,
      appBar: AppBar(
        backgroundColor: AppTheme.creamBackground,
        surfaceTintColor: Colors.transparent,
        title: const Text('7 / 30 / 90. Gün Takip'),
      ),
      body: _userId.isEmpty
          ? const Center(
              child: Text('Takip kontrollerini görmek için giriş yapmalısın.'),
            )
          : StreamBuilder<List<FollowupCheckModel>>(
              stream: _followupsStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        'Takip verileri yüklenemedi:\n${snapshot.error}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                    ),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final items = snapshot.data ?? const [];
                if (items.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Henüz aktif bir 7 / 30 / 90. gün takip kontrolün yok.\nBir sahiplenme başvurun onaylandığında burada görünecek!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppTheme.deepPlum.withValues(alpha: 0.75),
                          height: 1.4,
                        ),
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) =>
                      _buildFollowupCard(items[index]),
                );
              },
            ),
    );
  }
}