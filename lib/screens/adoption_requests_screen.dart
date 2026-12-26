import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/adoption_request_model.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import '../widgets/living_score_badge.dart';
import 'adoption_chat_screen.dart';

class AdoptionRequestsScreen extends StatefulWidget {
  final int initialTabIndex;

  const AdoptionRequestsScreen({
    super.key,
    this.initialTabIndex = 0,
  });

  @override
  State<AdoptionRequestsScreen> createState() => _AdoptionRequestsScreenState();
}

class _AdoptionRequestsScreenState extends State<AdoptionRequestsScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final Set<String> _processingIds = <String>{};
  final Map<String, String> _catPhotoCache = <String, String>{};
  final Map<String, bool> _catExistsCache = <String, bool>{};
  final Set<String> _loadingCatMeta = <String>{};
  final Map<String, String> _userLabelCache = <String, String>{};
  final Map<String, ({int score, bool completed})> _userScoreCache = {};
  final Set<String> _loadingUserLabels = <String>{};

  late final String _userId;
  late final Stream<List<AdoptionRequestModel>> _incomingStream;
  late final Stream<List<AdoptionRequestModel>> _myRequestsStream;

  @override
  void initState() {
    super.initState();
    _userId = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (_userId.isNotEmpty) {
      _incomingStream = _firestoreService.getIncomingRequestsForOwner(_userId);
      _myRequestsStream = _firestoreService.getMyAdoptionRequests(_userId);
    } else {
      _incomingStream = const Stream.empty();
      _myRequestsStream = const Stream.empty();
    }
  }

  String _extractCatPhoto(Map<String, dynamic> data) {
    final lists = [
      data['photoUrls'],
      data['photos'],
      data['images'],
    ];
    for (final rawList in lists) {
      if (rawList is List) {
        for (final item in rawList) {
          final s = (item ?? '').toString().trim();
          if (s.isNotEmpty) return s;
        }
      }
    }
    for (final key in ['photoUrl', 'imageUrl', 'coverUrl']) {
      final s = (data[key] ?? '').toString().trim();
      if (s.isNotEmpty) return s;
    }
    return '';
  }

  void _ensureCatMetaLoaded(String catId) {
    final cleanId = catId.trim();
    if (cleanId.isEmpty ||
        _catExistsCache.containsKey(cleanId) ||
        _loadingCatMeta.contains(cleanId)) {
      return;
    }

    _loadingCatMeta.add(cleanId);
    FirebaseFirestore.instance
        .collection('cats')
        .doc(cleanId)
        .get()
        .then((snap) {
      _loadingCatMeta.remove(cleanId);
      if (!mounted) return;
      setState(() {
        _catExistsCache[cleanId] = snap.exists;
        if (snap.exists) {
          final url =
              _extractCatPhoto(snap.data() ?? const <String, dynamic>{});
          if (url.isNotEmpty) {
            _catPhotoCache[cleanId] = url;
          }
        }
      });
    }).catchError((_) {
      _loadingCatMeta.remove(cleanId);
    });
  }

  String _resolveCatPhoto(AdoptionRequestModel req) {
    _ensureCatMetaLoaded(req.catId);
    final direct = req.catPhotoUrl.trim();
    if (direct.isNotEmpty) return direct;
    return _catPhotoCache[req.catId.trim()] ?? '';
  }

  String _resolveEffectiveStatus(AdoptionRequestModel req) {
    if (req.status == 'listing_deleted') return 'listing_deleted';
    final exists = _catExistsCache[req.catId.trim()];
    if (exists == false) return 'listing_deleted';
    return req.status;
  }

  void _ensureUserMetaLoaded(String uid, {String fallback = 'Miyelo Üyesi'}) {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) return;

    if (_userLabelCache.containsKey(cleanUid) &&
        _userScoreCache.containsKey(cleanUid)) {
      return;
    }

    if (!_loadingUserLabels.contains(cleanUid)) {
      _loadingUserLabels.add(cleanUid);
      FirebaseFirestore.instance
          .collection('users')
          .doc(cleanUid)
          .get()
          .then((snap) {
        _loadingUserLabels.remove(cleanUid);
        if (!mounted || !snap.exists) return;
        final data = snap.data() ?? const <String, dynamic>{};
        final username = (data['username'] ?? '').toString().trim();
        final fullName = (data['fullName'] ?? '').toString().trim();
        final emailPrefix =
            (data['email'] ?? '').toString().split('@').first.trim();
        final label = username.isNotEmpty
            ? '@$username'
            : (fullName.isNotEmpty
                ? fullName
                : (emailPrefix.isNotEmpty ? emailPrefix : fallback));
        final score = (data['livingScore'] is num)
            ? (data['livingScore'] as num).toInt()
            : 0;
        final completed = (data['livingQuizCompleted'] as bool?) ?? false;

        setState(() {
          _userLabelCache[cleanUid] = label;
          _userScoreCache[cleanUid] = (score: score, completed: completed);
        });
      }).catchError((_) {
        _loadingUserLabels.remove(cleanUid);
      });
    }
  }

  String _resolveUserAccountLabel(
    String uid, {
    String fallback = 'Miyelo Üyesi',
  }) {
    _ensureUserMetaLoaded(uid, fallback: fallback);
    final cached = _userLabelCache[uid.trim()];
    if (cached != null && cached.isNotEmpty) return cached;
    return fallback;
  }

  ({int score, bool completed})? _resolveUserScore(String uid) {
    _ensureUserMetaLoaded(uid);
    return _userScoreCache[uid.trim()];
  }

  Uint8List? _tryDecodeBase64(String value) {
    try {
      final clean =
          value.contains(',') ? value.split(',').last.trim() : value.trim();
      if (clean.length < 40) return null;
      return base64Decode(clean);
    } catch (_) {
      return null;
    }
  }

  Widget _buildCatAvatar(String photoSource) {
    final trimmed = photoSource.trim();
    Widget child;

    if (trimmed.isEmpty) {
      child = const Icon(Icons.pets, color: AppTheme.deepPlum, size: 20);
    } else if (trimmed.startsWith('http://') ||
        trimmed.startsWith('https://')) {
      child = Image.network(
        trimmed,
        width: 44,
        height: 44,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) =>
            const Icon(Icons.pets, color: AppTheme.deepPlum, size: 20),
      );
    } else if (trimmed.startsWith('assets/')) {
      child = Image.asset(
        trimmed,
        width: 44,
        height: 44,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) =>
            const Icon(Icons.pets, color: AppTheme.deepPlum, size: 20),
      );
    } else if (File(trimmed).existsSync()) {
      child = Image.file(
        File(trimmed),
        width: 44,
        height: 44,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) =>
            const Icon(Icons.pets, color: AppTheme.deepPlum, size: 20),
      );
    } else {
      final bytes = _tryDecodeBase64(trimmed);
      if (bytes != null) {
        child = Image.memory(
          bytes,
          width: 44,
          height: 44,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) =>
              const Icon(Icons.pets, color: AppTheme.deepPlum, size: 20),
        );
      } else {
        child = const Icon(Icons.pets, color: AppTheme.deepPlum, size: 20);
      }
    }

    return CircleAvatar(
      radius: 22,
      backgroundColor: AppTheme.pastelPink.withValues(alpha: 0.35),
      child: ClipOval(
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(child: child),
        ),
      ),
    );
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'approved':
        return 'Onaylandı';
      case 'rejected':
        return 'Reddedildi';
      case 'listing_deleted':
        return 'İlandan Kalktı';
      case 'pending':
      default:
        return 'Bekliyor';
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'approved':
        return Colors.green.shade700;
      case 'rejected':
        return Colors.redAccent;
      case 'listing_deleted':
        return Colors.grey.shade700;
      case 'pending':
      default:
        return AppTheme.deepPlum;
    }
  }

  Future<void> _handleApprove(AdoptionRequestModel request) async {
    if (_processingIds.contains(request.id)) return;
    setState(() => _processingIds.add(request.id));
    try {
      await _firestoreService.approveAdoptionRequest(request);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${request.catName} için ${request.adopterName} onaylandı!',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _processingIds.remove(request.id));
      }
    }
  }

  Future<void> _handleReject(AdoptionRequestModel request) async {
    if (_processingIds.contains(request.id)) return;
    setState(() => _processingIds.add(request.id));
    try {
      await _firestoreService.rejectAdoptionRequest(request);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${request.adopterName} başvurusu reddedildi.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _processingIds.remove(request.id));
      }
    }
  }

  Widget _buildRequestCard({
    required AdoptionRequestModel req,
    required bool isIncoming,
  }) {
    final isBusy = _processingIds.contains(req.id);
    final chatId = _firestoreService.buildAdoptionChatId(
      catId: req.catId,
      adopterId: req.adopterId,
    );
    final otherUserId = isIncoming ? req.adopterId : req.ownerId;
    final otherUserName = isIncoming
        ? _resolveUserAccountLabel(
            req.adopterId,
            fallback: req.adopterName.trim().isEmpty
                ? 'Miyelo Üyesi'
                : req.adopterName.trim(),
          )
        : _resolveUserAccountLabel(req.ownerId, fallback: 'Miyelo Üyesi');
    final otherUserScore = _resolveUserScore(otherUserId);
    final catPhotoUrl = _resolveCatPhoto(req);
    final effectiveStatus = _resolveEffectiveStatus(req);
    final isListingDeleted = effectiveStatus == 'listing_deleted';
    final showDecisionButtons = isIncoming && effectiveStatus == 'pending';

    return Card(
      color: isListingDeleted ? Colors.grey.shade50 : Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _buildCatAvatar(catPhotoUrl),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        req.catName.isEmpty ? 'Kedi İlanı' : req.catName,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15.5,
                          color: isListingDeleted
                              ? Colors.grey.shade700
                              : AppTheme.deepPlum,
                        ),
                      ),
                      Text(
                        isIncoming
                            ? 'Başvuran: $otherUserName'
                            : 'İlan Sahibi: $otherUserName • ${_statusLabel(effectiveStatus)}',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.deepPlum.withValues(alpha: 0.75),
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
                    color:
                        _statusColor(effectiveStatus).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _statusLabel(effectiveStatus),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _statusColor(effectiveStatus),
                    ),
                  ),
                ),
              ],
            ),
            if (otherUserScore != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: LivingScoreBadge(
                  score: otherUserScore.score,
                  isCompleted: otherUserScore.completed,
                ),
              ),
            ],
            if (req.message.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                req.message.trim(),
                style: const TextStyle(fontSize: 14, height: 1.35),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      minimumSize: const Size(0, 40),
                    ),
                    onPressed: otherUserId.isEmpty
                        ? null
                        : () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => AdoptionChatScreen(
                                  chatId: chatId,
                                  otherUserId: otherUserId,
                                  otherUserName: otherUserName,
                                  catName: req.catName,
                                  requestId: req.id,
                                  catId: req.catId,
                                  catPhotoUrl: catPhotoUrl,
                                  ownerId: req.ownerId,
                                  adopterId: req.adopterId,
                                  adopterName: req.adopterName,
                                ),
                              ),
                            );
                          },
                    icon: const Icon(Icons.chat_bubble_outline, size: 16),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Sohbet',
                        maxLines: 1,
                        softWrap: false,
                      ),
                    ),
                  ),
                ),
                if (showDecisionButtons) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                        minimumSize: const Size(0, 40),
                      ),
                      onPressed: isBusy ? null : () => _handleReject(req),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Reddet',
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                        minimumSize: const Size(0, 40),
                      ),
                      onPressed: isBusy ? null : () => _handleApprove(req),
                      child: isBusy
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Onayla',
                                maxLines: 1,
                                softWrap: false,
                              ),
                            ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabBody({
    required Stream<List<AdoptionRequestModel>> stream,
    required bool isIncoming,
    required String emptyText,
  }) {
    return Container(
      color: AppTheme.creamBackground,
      child: StreamBuilder<List<AdoptionRequestModel>>(
        stream: stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Veriler yüklenirken hata oluştu:\n${snapshot.error}',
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
              child: Text(
                emptyText,
                style: TextStyle(
                  color: AppTheme.deepPlum.withValues(alpha: 0.75),
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) => _buildRequestCard(
              req: items[index],
              isIncoming: isIncoming,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
      child: Scaffold(
        backgroundColor: AppTheme.creamBackground,
        appBar: AppBar(
          backgroundColor: AppTheme.creamBackground,
          surfaceTintColor: Colors.transparent,
          title: const Text('Sahiplenme Başvuruları'),
          bottom: const TabBar(
            labelColor: AppTheme.deepPlum,
            indicatorColor: AppTheme.deepPlum,
            tabs: [
              Tab(text: 'Gelen Başvurular'),
              Tab(text: 'Başvurularım'),
            ],
          ),
        ),
        body: _userId.isEmpty
            ? const Center(
                child: Text('Başvuruları görmek için giriş yapmalısın.'),
              )
            : TabBarView(
                children: [
                  _buildTabBody(
                    stream: _incomingStream,
                    isIncoming: true,
                    emptyText: 'İlanlarına henüz başvuru gelmedi.',
                  ),
                  _buildTabBody(
                    stream: _myRequestsStream,
                    isIncoming: false,
                    emptyText: 'Henüz bir sahiplenme başvurusu göndermedin.',
                  ),
                ],
              ),
      ),
    );
  }
}