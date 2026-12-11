import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/post_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import 'user_profile_screen.dart';

class ProfileScreen extends StatefulWidget {
  final UserModel? profile;
  final VoidCallback onOpenQuiz;

  const ProfileScreen({
    super.key,
    required this.profile,
    required this.onOpenQuiz,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();
  final StorageService _storageService = StorageService();
  final ImagePicker _picker = ImagePicker();

  bool _isUpdatingPhoto = false;

  String get _currentUserId => _authService.currentUser?.uid ?? '';

  String get _currentAuthorName {
    final fromProfile = widget.profile?.fullName.trim() ?? '';
    if (fromProfile.isNotEmpty) return fromProfile;
    final email = _authService.currentUser?.email ?? '';
    if (email.contains('@')) return email.split('@').first;
    return 'Miyelo Üyesi';
  }

  Future<void> _pickAndSaveAvatar() async {
    if (_currentUserId.isEmpty || _isUpdatingPhoto) return;

    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 900,
      );
      if (picked == null || !mounted) return;

      setState(() => _isUpdatingPhoto = true);
      final uploadedUrl = await _storageService.uploadImage(
        file: File(picked.path),
        folder: 'avatars',
        ownerId: _currentUserId,
      );
      await _authService.updateProfilePhoto(uploadedUrl);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil fotoğrafı güncellendi!')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Profil fotoğrafı güncellenemedi: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isUpdatingPhoto = false);
      }
    }
  }

  Widget _buildAvatarWidget(String? photoUrl, {double radius = 34}) {
    final trimmed = (photoUrl ?? '').trim();
    Widget inner;

    if (trimmed.isNotEmpty &&
        (trimmed.startsWith('http://') || trimmed.startsWith('https://'))) {
      inner = Image.network(
        trimmed,
        width: radius * 2,
        height: radius * 2,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const Icon(
          Icons.person,
          size: 32,
          color: AppTheme.deepPlum,
        ),
      );
    } else if (trimmed.isNotEmpty && File(trimmed).existsSync()) {
      inner = Image.file(
        File(trimmed),
        width: radius * 2,
        height: radius * 2,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const Icon(
          Icons.person,
          size: 32,
          color: AppTheme.deepPlum,
        ),
      );
    } else {
      inner = const Icon(
        Icons.person,
        size: 32,
        color: AppTheme.deepPlum,
      );
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: AppTheme.pastelPink.withValues(alpha: 0.35),
      child: ClipOval(
        child: SizedBox(
          width: radius * 2,
          height: radius * 2,
          child: Center(child: inner),
        ),
      ),
    );
  }

  void _openUserProfile(String userId, String userName) {
    if (userId.trim().isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => UserProfileScreen(
          targetUserId: userId,
          targetUserName: userName.trim().isEmpty ? 'Miyelo Üyesi' : userName,
        ),
      ),
    );
  }

  void _openAccountSettingsSheet() {
    final user = _authService.currentUser;
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Ayarlar ve Hesap',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.deepPlum,
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  leading: const Icon(
                    Icons.add_a_photo_outlined,
                    color: AppTheme.deepPlum,
                  ),
                  title: const Text('Profil Fotoğrafını Değiştir'),
                  subtitle: const Text('Galeriden yeni bir fotoğraf seç'),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _pickAndSaveAvatar();
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.email_outlined,
                    color: AppTheme.deepPlum,
                  ),
                  title: const Text('Hesap E-postası'),
                  subtitle: Text(user?.email ?? 'Bilinmiyor'),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.quiz_outlined,
                    color: AppTheme.deepPlum,
                  ),
                  title: const Text('Yuva Uyum Testi'),
                  subtitle: Text(
                    (widget.profile?.livingQuizCompleted ?? false)
                        ? 'Mevcut puan: ${widget.profile!.livingScore}/100'
                        : 'Henüz çözülmedi',
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    widget.onOpenQuiz();
                  },
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.logout, color: Colors.redAccent),
                  title: const Text(
                    'Çıkış Yap',
                    style: TextStyle(
                      color: Colors.redAccent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    await _authService.signOut();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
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
    await _firestoreService.updatePostCaption(post.id, updated);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Gönderi güncellendi.')),
    );
  }

  Future<void> _confirmDeletePost(
    PostModel post, {
    VoidCallback? onDeleted,
  }) async {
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
    await _firestoreService.deletePost(post.id);
    onDeleted?.call();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Gönderi silindi.')),
    );
  }

  Widget _buildCommentCard(
    BuildContext sheetContext,
    PostCommentModel item,
    String postId,
    VoidCallback? onClosePostDialog,
    void Function(PostCommentModel) onReplySelected,
  ) {
    final isReply = item.replyToAuthorName.trim().isNotEmpty;
    final isCommentLiked = item.likedBy.contains(_currentUserId);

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
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  Navigator.pop(sheetContext);
                  onClosePostDialog?.call();
                  _openUserProfile(item.authorId, item.authorName);
                },
                child: Text(
                  item.authorName,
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
            ],
          ),
        ],
      ),
    );
  }

  void _openCommentsSheet(
    PostModel post, {
    VoidCallback? onClosePostDialog,
  }) {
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
                height: 440,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${post.authorName} • Yorumlar',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.deepPlum,
                      ),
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
                                'Henüz yorum yok.',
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
                                onClosePostDialog,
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
                            if (text.isEmpty || _currentUserId.isEmpty) return;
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

  void _openPostDetailDialog(PostModel initialPost) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: StreamBuilder<List<PostModel>>(
            stream: _firestoreService.getPostsByAuthor(initialPost.authorId),
            builder: (context, snapshot) {
              final latestList = snapshot.data ?? const [];
              final post = latestList.firstWhere(
                (p) => p.id == initialPost.id,
                orElse: () => initialPost,
              );
              final isLiked = _currentUserId.isNotEmpty &&
                  post.likedBy.contains(_currentUserId);

              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        _buildAvatarWidget(widget.profile?.photoUrl, radius: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  post.authorName,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                    color: AppTheme.deepPlum,
                                  ),
                                ),
                              ),
                              if (post.isEdited)
                                Padding(
                                  padding: const EdgeInsets.only(left: 6),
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
                        PopupMenuButton<String>(
                          icon: const Icon(
                            Icons.more_vert,
                            color: AppTheme.deepPlum,
                          ),
                          onSelected: (value) {
                            if (value == 'edit') {
                              _editPostDialog(post);
                            } else if (value == 'delete') {
                              _confirmDeletePost(
                                post,
                                onDeleted: () {
                                  if (dialogContext.mounted) {
                                    Navigator.pop(dialogContext);
                                  }
                                },
                              );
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
                                style: TextStyle(color: Colors.redAccent),
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(dialogContext),
                        ),
                      ],
                    ),
                    if (post.photoUrl.trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: _buildLargeImage(post.photoUrl.trim()),
                      ),
                    ],
                    if (post.caption.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        post.caption,
                        style: const TextStyle(
                          fontSize: 14.5,
                          height: 1.4,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        IconButton(
                          icon: Icon(
                            isLiked ? Icons.favorite : Icons.favorite_border,
                            color: isLiked
                                ? AppTheme.deepPlum
                                : AppTheme.deepPlum.withValues(alpha: 0.75),
                          ),
                          onPressed: _currentUserId.isEmpty
                              ? null
                              : () => _firestoreService.toggleLike(
                                    post.id,
                                    _currentUserId,
                                    actorName: _currentAuthorName,
                                    postOwnerId: post.authorId,
                                    postCaption: post.caption,
                                  ),
                        ),
                        Text(
                          '${post.likedBy.length} beğeni',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppTheme.deepPlum,
                          ),
                        ),
                        const SizedBox(width: 16),
                        IconButton(
                          icon: Icon(
                            Icons.chat_bubble_outline,
                            color: AppTheme.deepPlum.withValues(alpha: 0.75),
                          ),
                          onPressed: () => _openCommentsSheet(
                            post,
                            onClosePostDialog: () =>
                                Navigator.pop(dialogContext),
                          ),
                        ),
                        Text(
                          '${post.commentCount} yorum',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppTheme.deepPlum,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildLargeImage(String trimmed) {
    final isNetwork =
        trimmed.startsWith('http://') || trimmed.startsWith('https://');
    if (isNetwork) {
      return Image.network(
        trimmed,
        width: double.infinity,
        height: 280,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
    }
    final file = File(trimmed);
    if (!file.existsSync()) return const SizedBox.shrink();
    return Image.file(
      file,
      width: double.infinity,
      height: 280,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
  }

  Widget _buildPostTile(PostModel post) {
    final trimmed = post.photoUrl.trim();
    final isNetwork =
        trimmed.startsWith('http://') || trimmed.startsWith('https://');

    Widget content;
    if (trimmed.isNotEmpty && isNetwork) {
      content = Image.network(
        trimmed,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _captionTile(post.caption),
      );
    } else if (trimmed.isNotEmpty && File(trimmed).existsSync()) {
      content = Image.file(
        File(trimmed),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _captionTile(post.caption),
      );
    } else {
      content = _captionTile(post.caption);
    }

    return GestureDetector(
      onTap: () => _openPostDetailDialog(post),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: content,
      ),
    );
  }

  Widget _captionTile(String caption) {
    return Container(
      color: AppTheme.pastelPink.withValues(alpha: 0.22),
      padding: const EdgeInsets.all(8),
      alignment: Alignment.center,
      child: Text(
        caption.isNotEmpty ? caption : 'Gönderi',
        maxLines: 4,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 12,
          color: AppTheme.deepPlum,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = _authService.currentUser;
    final userId = _currentUserId;

    final displayName = (widget.profile?.fullName.isNotEmpty ?? false)
        ? widget.profile!.fullName
        : (currentUser?.email?.split('@').first ?? 'Miyelo Üyesi');

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: _pickAndSaveAvatar,
                child: Stack(
                  children: [
                    _buildAvatarWidget(widget.profile?.photoUrl, radius: 34),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: AppTheme.deepPlum,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: _isUpdatingPhoto
                            ? const SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.8,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.camera_alt,
                                size: 13,
                                color: Colors.white,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: StreamBuilder<List<PostModel>>(
                  stream: userId.isNotEmpty
                      ? _firestoreService.getPostsByAuthor(userId)
                      : const Stream.empty(),
                  builder: (context, postSnap) {
                    final postCount = postSnap.data?.length ?? 0;
                    return StreamBuilder<List<String>>(
                      stream: userId.isNotEmpty
                          ? _firestoreService.getFollowersIds(userId)
                          : const Stream.empty(),
                      builder: (context, followerSnap) {
                        final followerCount = followerSnap.data?.length ?? 0;
                        return StreamBuilder<List<String>>(
                          stream: userId.isNotEmpty
                              ? _firestoreService.getFollowingIds(userId)
                              : const Stream.empty(),
                          builder: (context, followingSnap) {
                            final followingCount =
                                followingSnap.data?.length ?? 0;
                            return Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _statItem('$postCount', 'Gönderi'),
                                _statItem('$followerCount', 'Takipçi'),
                                _statItem('$followingCount', 'Takip'),
                              ],
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),
              IconButton(
                tooltip: 'Ayarlar ve Hesap',
                icon: const Icon(Icons.menu, color: AppTheme.deepPlum),
                onPressed: _openAccountSettingsSheet,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            displayName,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppTheme.deepPlum,
            ),
          ),
          const Divider(height: 24),
          if (userId.isNotEmpty)
            StreamBuilder<List<PostModel>>(
              stream: _firestoreService.getPostsByAuthor(userId),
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
                    child: Text('Gönderiler yüklenemedi: ${snapshot.error}'),
                  );
                }
                final posts = snapshot.data ?? const [];
                if (posts.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.all(28),
                    child: Center(
                      child: Text(
                        'Henüz gönderin yok.',
                        style: TextStyle(
                          color: AppTheme.deepPlum.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                  );
                }

                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: posts.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 6,
                    mainAxisSpacing: 6,
                  ),
                  itemBuilder: (context, index) => _buildPostTile(posts[index]),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _statItem(String count, String label) {
    return Column(
      children: [
        Text(
          count,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: AppTheme.deepPlum,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            color: AppTheme.deepPlum.withValues(alpha: 0.75),
          ),
        ),
      ],
    );
  }
}