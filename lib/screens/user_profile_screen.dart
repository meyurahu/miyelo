import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/post_model.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import '../utils/user_profile_navigation.dart';
import '../widgets/living_score_badge.dart';
import 'auth_screen.dart';
import 'direct_chat_screen.dart';

class UserProfileScreen extends StatefulWidget {
  final String targetUserId;
  final String targetUserName;

  const UserProfileScreen({
    super.key,
    required this.targetUserId,
    required this.targetUserName,
  });

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();
  bool _isUpdatingFollow = false;

  String get _currentUserId => _authService.currentUser?.uid ?? '';

  String get _currentUserName {
    final email = _authService.currentUser?.email ?? '';
    if (email.contains('@')) return email.split('@').first;
    return 'Miyelo Üyesi';
  }

  Future<void> _openFollowListSheet({
    required String title,
    required List<String> userIds,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SizedBox(
            height: 420,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.deepPlum,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(sheetContext),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: userIds.isEmpty
                      ? Center(
                          child: Text(
                            'Bu listede henüz kimse yok.',
                            style: TextStyle(
                              color: AppTheme.deepPlum.withValues(alpha: 0.7),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: userIds.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final uid = userIds[index];
                            return FutureBuilder<UserModel?>(
                              future: _authService.getUserProfileById(uid),
                              builder: (context, snap) {
                                final u = snap.data;
                                final username =
                                    u?.effectiveUsername.trim() ?? 'miyelo_uye';
                                final fullName =
                                    (u?.fullName.trim().isNotEmpty ?? false)
                                        ? u!.fullName.trim()
                                        : '@$username';

                                return ListTile(
                                  leading: _buildAvatar(
                                    u?.photoUrl,
                                    radius: 20,
                                  ),
                                  title: Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          fullName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            color: AppTheme.deepPlum,
                                          ),
                                        ),
                                      ),
                                      if (u != null &&
                                          u.livingQuizCompleted) ...[
                                        const SizedBox(width: 6),
                                        LivingScoreBadge(
                                          score: u.livingScore,
                                          isCompleted: true,
                                          compact: true,
                                        ),
                                      ],
                                    ],
                                  ),
                                  subtitle: Text(
                                    '@$username',
                                    style: TextStyle(
                                      color: AppTheme.deepPlum
                                          .withValues(alpha: 0.65),
                                    ),
                                  ),
                                  trailing: const Icon(
                                    Icons.chevron_right,
                                    color: AppTheme.deepPlum,
                                  ),
                                  onTap: () {
                                    Navigator.pop(sheetContext);
                                    openUserProfileScreen(
                                      this.context,
                                      targetUserId: uid,
                                      targetUserName: username,
                                    );
                                  },
                                );
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildGuestView(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kullanıcı Profili'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: AppTheme.pastelPink.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: AppTheme.pastelPink.withValues(alpha: 0.55),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor:
                        AppTheme.pastelPink.withValues(alpha: 0.45),
                    child: const Icon(
                      Icons.person_outline,
                      size: 34,
                      color: AppTheme.deepPlum,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Kullanıcı Profilleri',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.deepPlum,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Diğer kedi severlerin profillerini, paylaşımlarını ve ilanlarını görmek; arkadaş eklemek ve mesajlaşmak için giriş yapmalısın.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: AppTheme.deepPlum.withValues(alpha: 0.8),
                    ),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const AuthScreen()),
                      );
                    },
                    child: const Text('Giriş Yap'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar(String? photoUrl, {double radius = 34}) {
    final trimmed = (photoUrl ?? '').trim();
    Widget child;

    if (trimmed.isNotEmpty &&
        (trimmed.startsWith('http://') || trimmed.startsWith('https://'))) {
      child = Image.network(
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
      child = Image.file(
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
      child = const Icon(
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
          child: Center(child: child),
        ),
      ),
    );
  }

  void _openPostDetailDialog(PostModel post, String displayName, String? avatar) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _buildAvatar(avatar, radius: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        displayName,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: AppTheme.deepPlum,
                        ),
                      ),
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
                    child: _buildPostImage(post.photoUrl.trim(), height: 270),
                  ),
                ],
                if (post.caption.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    post.caption,
                    style: const TextStyle(fontSize: 14.5, height: 1.4),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPostImage(String trimmed, {double height = 120}) {
    final isNetwork =
        trimmed.startsWith('http://') || trimmed.startsWith('https://');
    if (isNetwork) {
      return Image.network(
        trimmed,
        width: double.infinity,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
    }
    final file = File(trimmed);
    if (!file.existsSync()) return const SizedBox.shrink();
    return Image.file(
      file,
      width: double.infinity,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final myId = _currentUserId;

    if (myId.isEmpty) {
      return _buildGuestView(context);
    }

    final isSelf = myId == widget.targetUserId;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.targetUserName),
      ),
      body: FutureBuilder<DocumentSnapshot>(
        future: FirebaseFirestore.instance
            .collection('users')
            .doc(widget.targetUserId)
            .get(),
        builder: (context, docSnap) {
          final userData =
              docSnap.data?.data() as Map<String, dynamic>? ?? const {};
          final profile = docSnap.hasData && docSnap.data!.exists
              ? UserModel.fromFirestore(docSnap.data!)
              : null;
          final displayName = (profile?.fullName.isNotEmpty ?? false)
              ? profile!.fullName
              : widget.targetUserName;
          final bio = (userData['bio'] ?? '').toString().trim();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  _buildAvatar(profile?.photoUrl, radius: 34),
                  const SizedBox(width: 16),
                  Expanded(
                    child: StreamBuilder<List<PostModel>>(
                      stream: _firestoreService.getPostsByAuthor(
                        widget.targetUserId,
                      ),
                      builder: (context, postSnap) {
                        final postCount = postSnap.data?.length ?? 0;
                        return StreamBuilder<List<String>>(
                          stream: _firestoreService.getFollowersIds(
                            widget.targetUserId,
                          ),
                          builder: (context, followerSnap) {
                            final followerIds =
                                followerSnap.data ?? const <String>[];
                            return StreamBuilder<List<String>>(
                              stream: _firestoreService.getFollowingIds(
                                widget.targetUserId,
                              ),
                              builder: (context, followingSnap) {
                                final followingIds =
                                    followingSnap.data ?? const <String>[];
                                return Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
                                  children: [
                                    _statItem('$postCount', 'Gönderi'),
                                    _statItem(
                                      '${followerIds.length}',
                                      'Takipçi',
                                      onTap: () => _openFollowListSheet(
                                        title: 'Takipçiler',
                                        userIds: followerIds,
                                      ),
                                    ),
                                    _statItem(
                                      '${followingIds.length}',
                                      'Takip',
                                      onTap: () => _openFollowListSheet(
                                        title: 'Takip Edilenler',
                                        userIds: followingIds,
                                      ),
                                    ),
                                  ],
                                );
                              },
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Text(
                    displayName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.deepPlum,
                    ),
                  ),
                  if (profile != null)
                    LivingScoreBadge(
                      score: profile.livingScore,
                      isCompleted: profile.livingQuizCompleted,
                    ),
                ],
              ),
              if (bio.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  bio,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.35,
                    color: AppTheme.deepPlum.withValues(alpha: 0.85),
                  ),
                ),
              ],
              if (!isSelf) ...[
                const SizedBox(height: 12),
                StreamBuilder<List<String>>(
                  stream: _firestoreService.getFollowingIds(myId),
                  builder: (context, followingSnap) {
                    final followingIds = followingSnap.data ?? const [];
                    final isFollowing =
                        followingIds.contains(widget.targetUserId);

                    return Row(
                      children: [
                        Expanded(
                          child: isFollowing
                              ? OutlinedButton.icon(
                                  onPressed: _isUpdatingFollow
                                      ? null
                                      : () async {
                                          setState(
                                            () => _isUpdatingFollow = true,
                                          );
                                          try {
                                            await _firestoreService
                                                .toggleFollow(
                                              currentUserId: myId,
                                              currentUserName: _currentUserName,
                                              targetUserId: widget.targetUserId,
                                              targetUserName: displayName,
                                              currentlyFollowing: true,
                                            );
                                          } finally {
                                            if (mounted) {
                                              setState(
                                                () => _isUpdatingFollow = false,
                                              );
                                            }
                                          }
                                        },
                                  icon: const Icon(Icons.check, size: 18),
                                  label: const Text('Arkadaş / Takip'),
                                )
                              : ElevatedButton.icon(
                                  onPressed: _isUpdatingFollow
                                      ? null
                                      : () async {
                                          setState(
                                            () => _isUpdatingFollow = true,
                                          );
                                          try {
                                            await _firestoreService
                                                .toggleFollow(
                                              currentUserId: myId,
                                              currentUserName: _currentUserName,
                                              targetUserId: widget.targetUserId,
                                              targetUserName: displayName,
                                              currentlyFollowing: false,
                                            );
                                          } finally {
                                            if (mounted) {
                                              setState(
                                                () => _isUpdatingFollow = false,
                                              );
                                            }
                                          }
                                        },
                                  icon: const Icon(
                                    Icons.person_add_alt_1,
                                    size: 18,
                                  ),
                                  label: const Text('Arkadaş Ekle'),
                                ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => DirectChatScreen(
                                    recipientId: widget.targetUserId,
                                    recipientName: displayName,
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.send_outlined, size: 18),
                            label: const Text('Mesaj Gönder'),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
              const Divider(height: 24),
              StreamBuilder<List<PostModel>>(
                stream: _firestoreService.getPostsByAuthor(widget.targetUserId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final posts = snapshot.data ?? const [];
                  if (posts.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          'Henüz gönderi yok.',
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
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 6,
                      mainAxisSpacing: 6,
                    ),
                    itemBuilder: (context, index) {
                      final post = posts[index];
                      return GestureDetector(
                        onTap: () => _openPostDetailDialog(
                          post,
                          displayName,
                          profile?.photoUrl,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: post.photoUrl.trim().isNotEmpty
                              ? _buildPostImage(post.photoUrl.trim())
                              : Container(
                                  color: AppTheme.pastelPink
                                      .withValues(alpha: 0.22),
                                  padding: const EdgeInsets.all(8),
                                  alignment: Alignment.center,
                                  child: Text(
                                    post.caption,
                                    maxLines: 4,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.deepPlum,
                                    ),
                                  ),
                                ),
                        ),
                      );
                    },
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _statItem(String count, String label, {VoidCallback? onTap}) {
    final content = Column(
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

    if (onTap == null) return content;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: content,
      ),
    );
  }
}