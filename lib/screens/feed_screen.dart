import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/post_model.dart';
import '../models/user_model.dart';
import '../services/firestore_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../utils/user_profile_navigation.dart';
import '../widgets/guest_gate_card.dart';
import '../widgets/living_score_badge.dart';

class FeedScreen extends StatefulWidget {
  final UserModel? profile;

  const FeedScreen({
    super.key,
    required this.profile,
  });

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final StorageService _storageService = StorageService();
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _captionController = TextEditingController();

  XFile? _pickedPhoto;
  bool _isPosting = false;

  // Uyum puanı önbelleği (authorId -> {score, completed})
  final Map<String, ({int score, bool completed})> _authorScoreCache = {};
  final Set<String> _loadingScoreIds = {};

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  String get _currentUserId => FirebaseAuth.instance.currentUser?.uid ?? '';

  String get _currentAuthorName {
    final fromProfile = widget.profile?.fullName.trim() ?? '';
    if (fromProfile.isNotEmpty) return fromProfile;
    final email = FirebaseAuth.instance.currentUser?.email ?? '';
    if (email.contains('@')) return email.split('@').first;
    return 'Kedi Sever';
  }

  ({int score, bool completed})? _getAuthorScore(String authorId) {
    if (authorId.isEmpty) return null;
    if (authorId == _currentUserId && widget.profile != null) {
      return (
        score: widget.profile!.livingScore,
        completed: widget.profile!.livingQuizCompleted,
      );
    }
    final cached = _authorScoreCache[authorId];
    if (cached != null) return cached;

    if (!_loadingScoreIds.contains(authorId)) {
      _loadingScoreIds.add(authorId);
      FirebaseFirestore.instance
          .collection('users')
          .doc(authorId)
          .get()
          .then((doc) {
        _loadingScoreIds.remove(authorId);
        if (!mounted || !doc.exists) return;
        final data = doc.data() ?? const <String, dynamic>{};
        final score = (data['livingScore'] is num)
            ? (data['livingScore'] as num).toInt()
            : 0;
        final completed = (data['livingQuizCompleted'] as bool?) ?? false;
        setState(() {
          _authorScoreCache[authorId] = (score: score, completed: completed);
        });
      }).catchError((_) {
        _loadingScoreIds.remove(authorId);
      });
    }
    return null;
  }

  String _formatRelativeTime(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime);

    if (diff.inSeconds < 60) return 'Az önce';
    if (diff.inMinutes < 60) return '${diff.inMinutes} dk önce';
    if (diff.inHours < 24) return '${diff.inHours} saat önce';
    if (diff.inDays < 7) return '${diff.inDays} gün önce';

    final day = dateTime.day.toString().padLeft(2, '0');
    final month = dateTime.month.toString().padLeft(2, '0');
    final year = dateTime.year.toString();
    return '$day.$month.$year';
  }

  Future<void> _pickPostPhoto() async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 1280,
      );
      if (file == null || !mounted) return;
      setState(() => _pickedPhoto = file);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Fotoğraf seçilemedi: $e')),
      );
    }
  }

  Future<void> _publishPost() async {
    final caption = _captionController.text.trim();
    if (caption.isEmpty && _pickedPhoto == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lütfen bir fotoğraf seç veya kısa bir not yaz.'),
        ),
      );
      return;
    }

    setState(() => _isPosting = true);
    try {
      String finalPhotoUrl = '';
      if (_pickedPhoto != null) {
        finalPhotoUrl = await _storageService.uploadImage(
          file: File(_pickedPhoto!.path),
          folder: 'posts',
          ownerId: _currentUserId,
        );
      }

      final post = PostModel(
        id: '',
        authorId: _currentUserId,
        authorName: _currentAuthorName,
        caption: caption,
        photoUrl: finalPhotoUrl,
        likedBy: const [],
        commentCount: 0,
        isEdited: false,
        createdAt: DateTime.now(),
      );

      await _firestoreService.createPost(post);
      _captionController.clear();
      if (!mounted) return;
      setState(() => _pickedPhoto = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Paylaşımın Pati Akışı’na eklendi!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Paylaşım gönderilemedi: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isPosting = false);
      }
    }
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

    if (updated == null || updated == post.caption) return;
    try {
      await _firestoreService.updatePostCaption(post.id, updated);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gönderi güncellendi.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gönderi güncellenemedi: $e')),
      );
    }
  }

  Future<void> _confirmDeletePost(PostModel post) async {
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
    try {
      await _firestoreService.deletePost(post.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Gönderi silindi.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gönderi silinemedi: $e')),
      );
    }
  }

  Widget _buildCommentCard(
    BuildContext sheetContext,
    PostCommentModel item,
    String postId,
    String postOwnerId,
    void Function(PostCommentModel) onReplySelected,
  ) {
    final isReply = item.replyToAuthorName.trim().isNotEmpty;
    final isCommentLiked = item.likedBy.contains(_currentUserId);
    final canDelete =
        item.authorId == _currentUserId || postOwnerId == _currentUserId;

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
              InkWell(
                onTap: () => Navigator.pop(sheetContext),
                child: clickableUserName(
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
              Text(
                ' • ${_formatRelativeTime(item.createdAt)}',
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppTheme.deepPlum.withValues(alpha: 0.55),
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
              if (canDelete) ...[
                const SizedBox(width: 16),
                InkWell(
                  onTap: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (dialogContext) => AlertDialog(
                        title: const Text('Yorumu Sil'),
                        content: const Text(
                          'Bu yorumu silmek istediğine emin misin?',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () =>
                                Navigator.pop(dialogContext, false),
                            child: const Text('Vazgeç'),
                          ),
                          TextButton(
                            onPressed: () =>
                                Navigator.pop(dialogContext, true),
                            child: const Text(
                              'Sil',
                              style: TextStyle(color: Colors.redAccent),
                            ),
                          ),
                        ],
                      ),
                    );
                    if (confirm != true) return;
                    try {
                      await _firestoreService.deleteComment(postId, item.id);
                    } catch (e) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Yorum silinemedi: $e')),
                      );
                    }
                  },
                  child: const Text(
                    'Sil',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Colors.redAccent,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  void _openCommentsSheet(PostModel post) {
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
                height: 450,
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
                                'İlk yorumu sen bırak!',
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
                                post.authorId,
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
                            if (text.isEmpty) return;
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
    );
  }

  Widget _buildPostImage(String photoUrl) {
    final trimmed = photoUrl.trim();
    if (trimmed.isEmpty) return const SizedBox.shrink();

    final isNetwork =
        trimmed.startsWith('http://') || trimmed.startsWith('https://');
    if (isNetwork) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: double.infinity,
          height: 300,
          color: AppTheme.creamBackground,
          child: Image.network(
            trimmed,
            width: double.infinity,
            height: 300,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ),
      );
    }

    final file = File(trimmed);
    if (!file.existsSync()) return const SizedBox.shrink();

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: double.infinity,
        height: 300,
        color: AppTheme.creamBackground,
        child: Image.file(
          file,
          width: double.infinity,
          height: 300,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_currentUserId.isEmpty) {
      return const GuestGateCard(
        screenTitle: 'Pati Akışı',
        cardTitle: 'Pati dünyasından en tatlı anlar burada!',
        description:
            'Diğer kedi severlerin günlük paylaşımlarını görmek, kendi minik dostunun fotoğraflarını paylaşmak ve sohbete katılmak için giriş yapmalısın.',
        icon: Icons.pets_rounded,
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _captionController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'Kedinle bir an paylaş...',
                    border: InputBorder.none,
                  ),
                ),
                if (_pickedPhoto != null) ...[
                  const SizedBox(height: 8),
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: double.infinity,
                          height: 200,
                          color: AppTheme.creamBackground,
                          child: Image.file(
                            File(_pickedPhoto!.path),
                            width: double.infinity,
                            height: 200,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      Positioned(
                        top: 6,
                        right: 6,
                        child: GestureDetector(
                          onTap: () => setState(() => _pickedPhoto = null),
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
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: _isPosting ? null : _pickPostPhoto,
                      icon: const Icon(
                        Icons.photo_outlined,
                        color: AppTheme.deepPlum,
                      ),
                      label: const Text(
                        'Fotoğraf Ekle',
                        style: TextStyle(color: AppTheme.deepPlum),
                      ),
                    ),
                    const Spacer(),
                    ElevatedButton(
                      onPressed: _isPosting ? null : _publishPost,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(100, 40),
                      ),
                      child: _isPosting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Paylaş'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        StreamBuilder<List<PostModel>>(
          stream: _firestoreService.getPostsStream(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.hasError) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Text('Akış yüklenirken hata: ${snapshot.error}'),
              );
            }

            final posts = snapshot.data ?? const [];
            if (posts.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'Henüz paylaşım yok. İlk kedi anını sen paylaş!',
                    style: TextStyle(
                      color: AppTheme.deepPlum.withValues(alpha: 0.75),
                    ),
                  ),
                ),
              );
            }

            return Column(
              children: posts.map((post) {
                final isLiked = post.likedBy.contains(_currentUserId);
                final isOwnPost = post.authorId == _currentUserId;
                final timeLabel = _formatRelativeTime(post.createdAt);
                final authorScore = _getAuthorScore(post.authorId);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    GestureDetector(
                                      onTap: () => openUserProfileScreen(
                                        context,
                                        targetUserId: post.authorId,
                                        targetUserName: post.authorName,
                                      ),
                                      child: CircleAvatar(
                                        radius: 18,
                                        backgroundColor: AppTheme.pastelPink
                                            .withValues(alpha: 0.35),
                                        child: const Icon(
                                          Icons.pets,
                                          size: 18,
                                          color: AppTheme.deepPlum,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Flexible(
                                      child: clickableUserName(
                                        context: context,
                                        userId: post.authorId,
                                        userName: post.authorName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: AppTheme.deepPlum,
                                          decoration: TextDecoration.underline,
                                        ),
                                      ),
                                    ),
                                    if (authorScore != null &&
                                        authorScore.completed) ...[
                                      const SizedBox(width: 6),
                                      LivingScoreBadge(
                                        score: authorScore.score,
                                        isCompleted: true,
                                        compact: true,
                                      ),
                                    ],
                                    Text(
                                      ' • $timeLabel',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.deepPlum
                                            .withValues(alpha: 0.6),
                                      ),
                                    ),
                                    if (post.isEdited)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(left: 4),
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
                              if (isOwnPost)
                                PopupMenuButton<String>(
                                  icon: const Icon(
                                    Icons.more_vert,
                                    color: AppTheme.deepPlum,
                                  ),
                                  onSelected: (value) {
                                    if (value == 'edit') {
                                      _editPostDialog(post);
                                    } else if (value == 'delete') {
                                      _confirmDeletePost(post);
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
                                        style:
                                            TextStyle(color: Colors.redAccent),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                          if (post.caption.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text(
                              post.caption,
                              style: const TextStyle(
                                fontSize: 14.5,
                                height: 1.4,
                              ),
                            ),
                          ],
                          if (post.photoUrl.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            _buildPostImage(post.photoUrl),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              IconButton(
                                icon: Icon(
                                  isLiked
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  color: isLiked
                                      ? AppTheme.deepPlum
                                      : AppTheme.deepPlum.withValues(alpha: 0.7),
                                ),
                                onPressed: () => _firestoreService.toggleLike(
                                  post.id,
                                  _currentUserId,
                                  actorName: _currentAuthorName,
                                  postOwnerId: post.authorId,
                                  postCaption: post.caption,
                                ),
                              ),
                              Text(
                                '${post.likedBy.length}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.deepPlum,
                                ),
                              ),
                              const SizedBox(width: 14),
                              IconButton(
                                icon: Icon(
                                  Icons.chat_bubble_outline,
                                  color:
                                      AppTheme.deepPlum.withValues(alpha: 0.75),
                                ),
                                onPressed: () => _openCommentsSheet(post),
                              ),
                              Text(
                                '${post.commentCount}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.deepPlum,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}