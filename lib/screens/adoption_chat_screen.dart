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

class AdoptionChatScreen extends StatefulWidget {
  final String chatId;
  final String otherUserId;
  final String otherUserName;
  final String catName;
  final String? requestId;
  final String? catId;
  final String? catPhotoUrl;
  final String? ownerId;
  final String? adopterId;
  final String? adopterName;

  const AdoptionChatScreen({
    super.key,
    required this.chatId,
    required this.otherUserId,
    required this.otherUserName,
    required this.catName,
    this.requestId,
    this.catId,
    this.catPhotoUrl,
    this.ownerId,
    this.adopterId,
    this.adopterName,
  });

  @override
  State<AdoptionChatScreen> createState() => _AdoptionChatScreenState();
}

class _AdoptionChatScreenState extends State<AdoptionChatScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final TextEditingController _messageController = TextEditingController();
  bool _isApproving = false;

  String? _resolvedRequestId;
  String? _resolvedCatId;
  String? _resolvedCatPhotoUrl;
  String? _resolvedOwnerId;
  String? _resolvedAdopterId;
  String? _resolvedAdopterName;
  String? _resolvedCatName;
  String? _resolvedOtherAccountName;
  String? _resolvedOtherPhotoUrl;
  int _resolvedOtherScore = 0;
  bool _resolvedOtherQuizCompleted = false;
  bool _isAlreadyAdopted = false;

  @override
  void initState() {
    super.initState();
    _resolvedRequestId = widget.requestId;
    _resolvedCatId = widget.catId;
    _resolvedCatPhotoUrl = widget.catPhotoUrl;
    _resolvedOwnerId = widget.ownerId;
    _resolvedAdopterId = widget.adopterId;
    _resolvedAdopterName = widget.adopterName;
    _resolvedCatName = widget.catName;
    if (widget.otherUserName.trim().isNotEmpty &&
        widget.otherUserName.trim() != 'İlan Sahibi') {
      _resolvedOtherAccountName = widget.otherUserName.trim();
    }
    _hydrateChatMetadata();
  }

  Future<void> _hydrateOtherUserProfile(String targetUid) async {
    final uid = targetUid.trim();
    if (uid.isEmpty) return;
    try {
      final userSnap = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();
      if (!userSnap.exists || !mounted) return;
      final data = userSnap.data() ?? const <String, dynamic>{};
      final username = (data['username'] ?? '').toString().trim();
      final fullName = (data['fullName'] ?? '').toString().trim();
      final emailPrefix =
          (data['email'] ?? '').toString().split('@').first.trim();
      final photoUrl = (data['photoUrl'] ?? data['avatarUrl'] ?? '')
          .toString()
          .trim();
      final score = (data['livingScore'] is num)
          ? (data['livingScore'] as num).toInt()
          : 0;
      final completed = (data['livingQuizCompleted'] as bool?) ?? false;

      final accountLabel = username.isNotEmpty
          ? '@$username'
          : (fullName.isNotEmpty
              ? fullName
              : (emailPrefix.isNotEmpty ? emailPrefix : widget.otherUserName));

      setState(() {
        _resolvedOtherAccountName = accountLabel;
        if (photoUrl.isNotEmpty) {
          _resolvedOtherPhotoUrl = photoUrl;
        }
        _resolvedOtherScore = score;
        _resolvedOtherQuizCompleted = completed;
      });
    } catch (_) {}
  }

  Future<void> _hydrateChatMetadata() async {
    String otherUid = widget.otherUserId.trim();
    if (widget.chatId.trim().isNotEmpty) {
      try {
        final chatSnap = await FirebaseFirestore.instance
            .collection('adoption_chats')
            .doc(widget.chatId)
            .get();

        if (chatSnap.exists && mounted) {
          final data = chatSnap.data() ?? const <String, dynamic>{};
          setState(() {
            if ((_resolvedRequestId ?? '').isEmpty) {
              _resolvedRequestId = (data['requestId'] ?? '').toString();
            }
            if ((_resolvedCatId ?? '').isEmpty) {
              _resolvedCatId = (data['catId'] ?? '').toString();
            }
            if ((_resolvedOwnerId ?? '').isEmpty) {
              _resolvedOwnerId = (data['ownerId'] ?? '').toString();
            }
            if ((_resolvedAdopterId ?? '').isEmpty) {
              _resolvedAdopterId = (data['adopterId'] ?? '').toString();
            }
            if ((_resolvedAdopterName ?? '').isEmpty) {
              _resolvedAdopterName = (data['adopterName'] ?? '').toString();
            }
            if ((_resolvedCatName ?? '').isEmpty) {
              _resolvedCatName = (data['catName'] ?? '').toString();
            }
          });
        }

        final catIdToCheck = (_resolvedCatId ?? '').trim();
        if (catIdToCheck.isNotEmpty) {
          final catSnap = await FirebaseFirestore.instance
              .collection('cats')
              .doc(catIdToCheck)
              .get();
          if (catSnap.exists && mounted) {
            final catData = catSnap.data() ?? const <String, dynamic>{};
            setState(() {
              if ((_resolvedOwnerId ?? '').isEmpty) {
                _resolvedOwnerId = (catData['ownerId'] ?? '').toString();
              }
              if ((_resolvedCatPhotoUrl ?? '').isEmpty) {
                _resolvedCatPhotoUrl = (catData['photoUrl'] ?? '').toString();
              }
              if ((_resolvedCatName ?? '').isEmpty) {
                _resolvedCatName = (catData['name'] ?? '').toString();
              }
              _isAlreadyAdopted = (catData['status'] ?? '') == 'adopted';
            });
          }
        }
      } catch (_) {}
    }

    final myId = FirebaseAuth.instance.currentUser?.uid ?? '';
    final ownerId = (_resolvedOwnerId ?? '').trim();
    final adopterId = (_resolvedAdopterId ?? '').trim();
    if (otherUid.isEmpty && myId.isNotEmpty) {
      if (ownerId.isNotEmpty && ownerId != myId) {
        otherUid = ownerId;
      } else if (adopterId.isNotEmpty && adopterId != myId) {
        otherUid = adopterId;
      }
    }
    if (otherUid.isNotEmpty) {
      await _hydrateOtherUserProfile(otherUid);
    }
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

  Widget _buildOtherUserAvatar() {
    final trimmed = (_resolvedOtherPhotoUrl ?? '').trim();
    Widget child;

    if (trimmed.isEmpty) {
      child = const Icon(Icons.person, size: 18, color: AppTheme.deepPlum);
    } else if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      child = Image.network(
        trimmed,
        width: 36,
        height: 36,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) =>
            const Icon(Icons.person, size: 18, color: AppTheme.deepPlum),
      );
    } else if (trimmed.startsWith('assets/')) {
      child = Image.asset(
        trimmed,
        width: 36,
        height: 36,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) =>
            const Icon(Icons.person, size: 18, color: AppTheme.deepPlum),
      );
    } else if (File(trimmed).existsSync()) {
      child = Image.file(
        File(trimmed),
        width: 36,
        height: 36,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) =>
            const Icon(Icons.person, size: 18, color: AppTheme.deepPlum),
      );
    } else {
      final bytes = _tryDecodeBase64(trimmed);
      if (bytes != null) {
        child = Image.memory(
          bytes,
          width: 36,
          height: 36,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) =>
              const Icon(Icons.person, size: 18, color: AppTheme.deepPlum),
        );
      } else {
        child = const Icon(Icons.person, size: 18, color: AppTheme.deepPlum);
      }
    }

    return CircleAvatar(
      radius: 18,
      backgroundColor: AppTheme.pastelPink.withValues(alpha: 0.35),
      child: ClipOval(
        child: SizedBox(
          width: 36,
          height: 36,
          child: Center(child: child),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _send(String myId, String myName) async {
    final text = _messageController.text.trim();
    if (text.isEmpty || myId.isEmpty) return;
    _messageController.clear();
    await _firestoreService.sendChatMessage(
      chatId: widget.chatId,
      senderId: myId,
      senderName: myName,
      text: text,
      recipientUserId: widget.otherUserId,
      catName: _resolvedCatName ?? widget.catName,
    );
  }

  Future<void> _approveThisAdopter() async {
    final cId = (_resolvedCatId ?? '').trim();
    final oId = (_resolvedOwnerId ?? '').trim();
    final aId = (_resolvedAdopterId ?? '').trim();
    final catTitle = (_resolvedCatName ?? widget.catName).trim();
    final adopterTitle =
        (_resolvedAdopterName ?? widget.otherUserName).trim().isEmpty
            ? widget.otherUserName
            : (_resolvedAdopterName ?? widget.otherUserName).trim();

    if (cId.isEmpty || oId.isEmpty || aId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Başvuru bilgisi bulunamadı, ilan sayfasından kontrol et.'),
        ),
      );
      return;
    }

    setState(() => _isApproving = true);
    try {
      String reqId = (_resolvedRequestId ?? '').trim();
      if (reqId.isEmpty) {
        final reqQuery = await FirebaseFirestore.instance
            .collection('adoption_requests')
            .where('catId', isEqualTo: cId)
            .where('adopterId', isEqualTo: aId)
            .limit(1)
            .get();
        if (reqQuery.docs.isNotEmpty) {
          reqId = reqQuery.docs.first.id;
        } else {
          reqId = '${cId}_$aId';
        }
      }

      final now = DateTime.now();
      final request = AdoptionRequestModel(
        id: reqId,
        catId: cId,
        catName: catTitle.isEmpty ? 'Kedi İlanı' : catTitle,
        catPhotoUrl: _resolvedCatPhotoUrl ?? '',
        ownerId: oId,
        adopterId: aId,
        adopterName: adopterTitle,
        message: 'Sohbet üzerinden şartlar görüşülerek onaylandı.',
        status: 'pending',
        createdAt: now,
        updatedAt: now,
      );
      await _firestoreService.approveAdoptionRequest(request);
      if (!mounted) return;
      setState(() => _isAlreadyAdopted = true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '$catTitle için $adopterTitle seçildi ve sahiplendirme onaylandı!',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isApproving = false);
      }
    }
  }

  String _formatTime(dynamic ts) {
    if (ts is! Timestamp) return '';
    final dt = ts.toDate();
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    final myId = currentUser?.uid ?? '';
    final myName = currentUser?.email?.split('@').first ?? 'Miyelo Üyesi';
    final ownerId = (_resolvedOwnerId ?? '').trim();
    final isOwner = ownerId.isNotEmpty && ownerId == myId;
    final catTitle = (_resolvedCatName ?? widget.catName).trim();
    final displayAccountName = (_resolvedOtherAccountName ?? '').trim().isNotEmpty
        ? _resolvedOtherAccountName!.trim()
        : (widget.otherUserName.trim().isNotEmpty
            ? widget.otherUserName.trim()
            : 'Miyelo Üyesi');

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        title: Row(
          children: [
            _buildOtherUserAvatar(),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          displayAccountName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (_resolvedOtherQuizCompleted) ...[
                        const SizedBox(width: 6),
                        LivingScoreBadge(
                          score: _resolvedOtherScore,
                          isCompleted: true,
                          compact: true,
                        ),
                      ],
                    ],
                  ),
                  if (catTitle.isNotEmpty)
                    Text(
                      catTitle,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.deepPlum.withValues(alpha: 0.7),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (isOwner && !_isAlreadyAdopted)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                onPressed: _isApproving ? null : _approveThisAdopter,
                icon: _isApproving
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_circle_outline, size: 18),
                label: const Text(
                  'Sahiplendir',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            )
          else if (isOwner && _isAlreadyAdopted)
            const Padding(
              padding: EdgeInsets.only(right: 12),
              child: Center(
                child: Text(
                  'Sahiplendirildi',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.green,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _firestoreService.getChatMessagesStream(widget.chatId),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snapshot.data?.docs ?? const [];
                if (docs.isEmpty) {
                  return Center(
                    child: Text(
                      'Şartları konuşmak için ilk mesajı gönder.',
                      style: TextStyle(
                        color: AppTheme.deepPlum.withValues(alpha: 0.7),
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: docs.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final data =
                        docs[index].data() as Map<String, dynamic>? ?? const {};
                    final senderId = (data['senderId'] ?? '').toString();
                    final text = (data['text'] ?? '').toString();
                    final timeStr = _formatTime(data['createdAt']);
                    final isMe = senderId == myId;

                    return Align(
                      alignment:
                          isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 285),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isMe
                              ? AppTheme.deepPlum
                              : AppTheme.pastelPink.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(16),
                            topRight: const Radius.circular(16),
                            bottomLeft: Radius.circular(isMe ? 16 : 4),
                            bottomRight: Radius.circular(isMe ? 4 : 16),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: isMe
                              ? CrossAxisAlignment.end
                              : CrossAxisAlignment.start,
                          children: [
                            Text(
                              text,
                              style: TextStyle(
                                color: isMe ? Colors.white : AppTheme.deepPlum,
                                fontSize: 14,
                              ),
                            ),
                            if (timeStr.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                timeStr,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: isMe
                                      ? Colors.white.withValues(alpha: 0.75)
                                      : AppTheme.deepPlum
                                          .withValues(alpha: 0.55),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      decoration: const InputDecoration(
                        hintText: 'Mesaj yaz...',
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.send, color: AppTheme.deepPlum),
                    onPressed: () => _send(myId, myName),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}