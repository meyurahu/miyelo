import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/post_model.dart';
import '../models/user_model.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import '../utils/user_profile_navigation.dart';
import '../widgets/guest_gate_card.dart';
import 'adoption_requests_screen.dart';
import 'direct_chat_screen.dart';
import 'followup_checks_screen.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  String _actionTextForType(String type, String catName) {
    switch (type) {
      case 'like':
        return 'gönderini beğendi';
      case 'comment_like':
        return 'yorumunu beğendi';
      case 'comment_reply':
        return 'yorumuna yanıt verdi';
      case 'adoption_request':
        return catName.isNotEmpty
            ? '• $catName için talep gönderdi'
            : 'sahiplenme talebi gönderdi';
      case 'adoption_message':
      case 'direct_message':
        return 'yeni mesaj gönderdi';
      case 'adoption_approved':
        return catName.isNotEmpty
            ? '• $catName sahiplendirme talebin onaylandı'
            : 'sahiplendirme talebin onaylandı';
      case 'comment':
      default:
        return 'gönderine yorum yaptı';
    }
  }

  IconData _iconForType(String type) {
    switch (type) {
      case 'like':
      case 'comment_like':
        return Icons.favorite;
      case 'comment_reply':
        return Icons.reply;
      case 'adoption_request':
        return Icons.pets;
      case 'adoption_message':
      case 'direct_message':
        return Icons.chat;
      case 'adoption_approved':
        return Icons.verified;
      case 'comment':
      default:
        return Icons.chat_bubble;
    }
  }

  bool _isChatNotification(String type) {
    return type == 'adoption_message' || type == 'direct_message';
  }

  bool _isPostCommentNotification(String type) {
    return type == 'comment' ||
        type == 'comment_reply' ||
        type == 'comment_like' ||
        type == 'like';
  }

  DateTime _parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
    return DateTime.now();
  }

  Future<void> _markAllAsRead(
    BuildContext context,
    FirestoreService firestoreService,
    String userId,
    List<QueryDocumentSnapshot> unreadDocs,
  ) async {
    if (unreadDocs.isEmpty) return;
    try {
      final batch = FirebaseFirestore.instance.batch();
      for (final doc in unreadDocs) {
        batch.update(doc.reference, {'isRead': true});
      }
      await batch.commit();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tüm bildirimler okundu işaretlendi.')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('İşlem tamamlanamadı: $e')),
      );
    }
  }

  Future<void> _openPostCommentsFromNotification(
    BuildContext context, {
    required FirestoreService firestoreService,
    required String currentUserId,
    required String postId,
    required String fallbackAuthorId,
    required String fallbackAuthorUsername,
  }) async {
    final cleanPostId = postId.trim();
    if (cleanPostId.isEmpty) {
      if (fallbackAuthorId.isNotEmpty) {
        final canonicalUsername = await resolveCanonicalUsername(
          fallbackAuthorId,
          fallbackName: fallbackAuthorUsername,
        );
        if (!context.mounted) return;
        await openUserProfileScreen(
          context,
          targetUserId: fallbackAuthorId,
          targetUserName: canonicalUsername,
        );
      }
      return;
    }

    try {
      final postSnap = await FirebaseFirestore.instance
          .collection('posts')
          .doc(cleanPostId)
          .get();

      if (!context.mounted) return;

      if (!postSnap.exists || postSnap.data() == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('İlgili gönderi bulunamadı veya silinmiş.'),
          ),
        );
        if (fallbackAuthorId.isNotEmpty) {
          final canonicalUsername = await resolveCanonicalUsername(
            fallbackAuthorId,
            fallbackName: fallbackAuthorUsername,
          );
          if (!context.mounted) return;
          await openUserProfileScreen(
            context,
            targetUserId: fallbackAuthorId,
            targetUserName: canonicalUsername,
          );
        }
        return;
      }

      final postData = postSnap.data()!;
      final likedRaw = postData['likedBy'];
      final likedBy = likedRaw is List
          ? likedRaw.map((e) => e.toString()).toList()
          : const <String>[];

      final post = PostModel(
        id: postSnap.id,
        authorId: (postData['authorId'] ?? fallbackAuthorId).toString(),
        authorName: (postData['authorName'] ?? fallbackAuthorUsername).toString(),
        caption: (postData['caption'] ?? '').toString(),
        photoUrl: (postData['photoUrl'] ?? '').toString(),
        likedBy: likedBy,
        commentCount: (postData['commentCount'] is num)
            ? (postData['commentCount'] as num).toInt()
            : 0,
        isEdited: postData['isEdited'] == true,
        createdAt: _parseDate(postData['createdAt']),
      );

      final currentUser = FirebaseAuth.instance.currentUser;
      final currentUsername = UserModel.normalizeUsername(
        currentUser?.displayName,
        fallbackEmail: currentUser?.email,
        fallbackUid: currentUser?.uid,
      );

      final commentController = TextEditingController();
      PostCommentModel? replyingToComment;

      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (sheetContext) {
          return StatefulBuilder(
            builder: (sheetInnerContext, setSheetState) {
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
                            context: sheetInnerContext,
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
                          stream: firestoreService.getCommentsStream(post.id),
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
                                    color: AppTheme.deepPlum
                                        .withValues(alpha: 0.7),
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
                                final isReply =
                                    item.replyToAuthorName.trim().isNotEmpty;
                                final isCommentLiked =
                                    item.likedBy.contains(currentUserId);

                                return Container(
                                  margin: EdgeInsets.only(
                                    left: isReply ? 28 : 0,
                                  ),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: isReply
                                        ? AppTheme.pastelPink
                                            .withValues(alpha: 0.16)
                                        : AppTheme.creamBackground,
                                    borderRadius: BorderRadius.circular(12),
                                    border: isReply
                                        ? Border(
                                            left: BorderSide(
                                              color: AppTheme.deepPlum
                                                  .withValues(alpha: 0.45),
                                              width: 3,
                                            ),
                                          )
                                        : null,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          clickableUserName(
                                            context: sheetInnerContext,
                                            userId: item.authorId,
                                            userName: item.authorName,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                              color: AppTheme.deepPlum,
                                              decoration:
                                                  TextDecoration.underline,
                                            ),
                                          ),
                                          if (isReply)
                                            Flexible(
                                              child: Padding(
                                                padding: const EdgeInsets.only(
                                                  left: 6,
                                                ),
                                                child: Text(
                                                  '↪ @${item.replyToAuthorName}',
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: AppTheme.deepPlum
                                                        .withValues(alpha: 0.7),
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
                                            onTap: () =>
                                                firestoreService.toggleCommentLike(
                                              post.id,
                                              item,
                                              currentUserId,
                                              actorName: currentUsername,
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  isCommentLiked
                                                      ? Icons.favorite
                                                      : Icons.favorite_border,
                                                  size: 16,
                                                  color: AppTheme.deepPlum,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  item.likedBy.isEmpty
                                                      ? 'Beğen'
                                                      : '${item.likedBy.length}',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: AppTheme.deepPlum
                                                        .withValues(alpha: 0.8),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 16),
                                          InkWell(
                                            onTap: () => setSheetState(
                                              () => replyingToComment = item,
                                            ),
                                            child: Text(
                                              'Yanıtla',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AppTheme.deepPlum
                                                    .withValues(alpha: 0.8),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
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
                                onTap: () => setSheetState(
                                  () => replyingToComment = null,
                                ),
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
                            icon: const Icon(
                              Icons.send,
                              color: AppTheme.deepPlum,
                            ),
                            onPressed: () async {
                              final text = commentController.text.trim();
                              if (text.isEmpty || currentUserId.isEmpty) return;
                              final targetId = replyingToComment?.authorId ?? '';
                              final targetName =
                                  replyingToComment?.authorName ?? '';
                              commentController.clear();
                              setSheetState(() => replyingToComment = null);
                              await firestoreService.addComment(
                                post.id,
                                PostCommentModel(
                                  id: '',
                                  authorId: currentUserId,
                                  authorName: currentUsername,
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

      Future.delayed(const Duration(milliseconds: 400), () {
        commentController.dispose();
      });
    } catch (_) {
      if (!context.mounted) return;
      if (fallbackAuthorId.isNotEmpty) {
        final canonicalUsername = await resolveCanonicalUsername(
          fallbackAuthorId,
          fallbackName: fallbackAuthorUsername,
        );
        if (!context.mounted) return;
        await openUserProfileScreen(
          context,
          targetUserId: fallbackAuthorId,
          targetUserName: canonicalUsername,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final firestoreService = FirestoreService();

    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnapshot) {
        final userId =
            authSnapshot.data?.uid ?? FirebaseAuth.instance.currentUser?.uid ?? '';

        if (userId.isEmpty) {
          return const GuestGateCard(
            screenTitle: 'Bildirimler',
            cardTitle: 'Hiçbir miyavlamayı kaçırma!',
            description:
                'Paylaşımlarına gelen beğenileri, yorumları ve sahiplenme başvurularını anında görebilmek için giriş yap.',
            icon: Icons.notifications_active_rounded,
          );
        }

        return StreamBuilder<QuerySnapshot>(
          key: ValueKey('notifications_stream_$userId'),
          stream: firestoreService.getNotificationsStream(userId),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text('Bildirimler yüklenemedi: ${snapshot.error}'),
                ),
              );
            }

            final docs = snapshot.data?.docs.toList() ?? [];
            docs.sort((a, b) {
              final aData = a.data() as Map<String, dynamic>? ?? const {};
              final bData = b.data() as Map<String, dynamic>? ?? const {};
              final aTs = aData['createdAt'];
              final bTs = bData['createdAt'];
              final aDate = aTs is Timestamp ? aTs.toDate() : DateTime(2000);
              final bDate = bTs is Timestamp ? bTs.toDate() : DateTime(2000);
              return bDate.compareTo(aDate);
            });

            if (docs.isEmpty) {
              return Center(
                child: Text(
                  'Henüz bildirimin yok.',
                  style: TextStyle(
                    color: AppTheme.deepPlum.withValues(alpha: 0.75),
                  ),
                ),
              );
            }

            final unreadDocs = docs.where((doc) {
              final data = doc.data() as Map<String, dynamic>? ?? const {};
              return data['isRead'] != true;
            }).toList();

            return Column(
              children: [
                if (unreadDocs.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 12, 0),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${unreadDocs.length} okunmamış bildirim',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.deepPlum.withValues(alpha: 0.75),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: () => _markAllAsRead(
                            context,
                            firestoreService,
                            userId,
                            unreadDocs,
                          ),
                          icon: const Icon(Icons.done_all, size: 17),
                          label: const Text(
                            'Tümünü Okundu',
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: docs.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final doc = docs[index];
                      final data = doc.data() as Map<String, dynamic>? ?? const {};
                      final type = (data['type'] ?? 'comment').toString();
                      final fromUserId = (data['fromUserId'] ?? '').toString();
                      final rawFromName =
                          (data['fromUserName'] ?? 'miyelo_uye').toString();
                      final commentText = (data['commentText'] ?? '').toString();
                      final catName = (data['catName'] ?? '').toString();
                      final postId = (data['postId'] ?? '').toString();
                      final isRead = data['isRead'] == true;
                      final actionLabel = _actionTextForType(type, catName);

                      return Card(
                        color: isRead
                            ? null
                            : AppTheme.pastelPink.withValues(alpha: 0.16),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          onTap: () async {
                            if (!isRead) {
                              await firestoreService.markNotificationRead(
                                userId,
                                doc.id,
                              );
                            }
                            if (!context.mounted) return;

                            if (type == 'adoption_request') {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const AdoptionRequestsScreen(
                                    initialTabIndex: 0,
                                  ),
                                ),
                              );
                              return;
                            }

                            if (type == 'adoption_approved') {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const FollowupChecksScreen(),
                                ),
                              );
                              return;
                            }

                            final canonicalUsername =
                                await resolveCanonicalUsername(
                              fromUserId,
                              fallbackName: rawFromName,
                            );
                            if (!context.mounted) return;

                            if (_isPostCommentNotification(type)) {
                              await _openPostCommentsFromNotification(
                                context,
                                firestoreService: firestoreService,
                                currentUserId: userId,
                                postId: postId,
                                fallbackAuthorId: fromUserId,
                                fallbackAuthorUsername: canonicalUsername,
                              );
                              return;
                            }

                            if (_isChatNotification(type) &&
                                fromUserId.isNotEmpty) {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => DirectChatScreen(
                                    recipientId: fromUserId,
                                    recipientName: canonicalUsername,
                                  ),
                                ),
                              );
                            } else if (fromUserId.isNotEmpty) {
                              await openUserProfileScreen(
                                context,
                                targetUserId: fromUserId,
                                targetUserName: canonicalUsername,
                              );
                            }
                          },
                          leading: GestureDetector(
                            onTap: fromUserId.isEmpty
                                ? null
                                : () => openUserProfileScreen(
                                      context,
                                      targetUserId: fromUserId,
                                      targetUserName: rawFromName,
                                    ),
                            child: CircleAvatar(
                              radius: 20,
                              backgroundColor:
                                  AppTheme.pastelPink.withValues(alpha: 0.35),
                              child: Icon(
                                _iconForType(type),
                                color: AppTheme.deepPlum,
                                size: 20,
                              ),
                            ),
                          ),
                          title: Row(
                            children: [
                              if (fromUserId.isNotEmpty)
                                Flexible(
                                  child: clickableUserName(
                                    context: context,
                                    userId: fromUserId,
                                    userName: rawFromName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: AppTheme.deepPlum,
                                      decoration: TextDecoration.underline,
                                    ),
                                  ),
                                ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  actionLabel,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                    fontSize: 14,
                                    color: AppTheme.deepPlum,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          subtitle: commentText.isNotEmpty
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    commentText,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: AppTheme.deepPlum
                                          .withValues(alpha: 0.78),
                                    ),
                                  ),
                                )
                              : null,
                          trailing: isRead
                              ? null
                              : TextButton(
                                  onPressed: () => firestoreService
                                      .markNotificationRead(userId, doc.id),
                                  child: const Text('Okundu'),
                                ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}