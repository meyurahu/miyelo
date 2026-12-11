import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import 'adoption_chat_screen.dart';
import 'user_profile_screen.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  String _titleForType(String type, String fromName, String catName) {
    switch (type) {
      case 'like':
        return '$fromName gönderini beğendi';
      case 'comment_like':
        return '$fromName yorumunu beğendi';
      case 'comment_reply':
        return '$fromName yorumuna yanıt verdi';
      case 'adoption_request':
        return catName.isNotEmpty
            ? '$fromName • $catName için talep gönderdi'
            : '$fromName sahiplenme talebi gönderdi';
      case 'adoption_message':
        return '$fromName yeni mesaj gönderdi';
      case 'adoption_approved':
        return catName.isNotEmpty
            ? '$catName sahiplendirme talebin onaylandı'
            : 'Sahiplendirme talebin onaylandı';
      case 'comment':
      default:
        return '$fromName gönderine yorum yaptı';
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
        return Icons.chat;
      case 'adoption_approved':
        return Icons.verified;
      case 'comment':
      default:
        return Icons.chat_bubble;
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    final userId = currentUser?.uid ?? '';
    final firestoreService = FirestoreService();

    if (userId.isEmpty) {
      return const Center(
        child: Text('Bildirimleri görmek için giriş yapmalısın.'),
      );
    }

    return StreamBuilder<QuerySnapshot>(
      stream: firestoreService.getNotificationsStream(userId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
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

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data() as Map<String, dynamic>? ?? const {};
            final type = (data['type'] ?? 'comment').toString();
            final fromUserId = (data['fromUserId'] ?? '').toString();
            final fromName = (data['fromUserName'] ?? 'Bir kullanıcı').toString();
            final commentText = (data['commentText'] ?? '').toString();
            final catName = (data['catName'] ?? '').toString();
            final chatId = (data['chatId'] ?? '').toString();
            final requestId = (data['requestId'] ?? '').toString();
            final catId = (data['catId'] ?? '').toString();
            final isRead = data['isRead'] == true;

            final isAdoptionType = type == 'adoption_request' ||
                type == 'adoption_message' ||
                type == 'adoption_approved';

            return Card(
              color: isRead
                  ? null
                  : AppTheme.pastelPink.withValues(alpha: 0.16),
              child: ListTile(
                onTap: () {
                  if (isAdoptionType && chatId.isNotEmpty) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AdoptionChatScreen(
                          chatId: chatId,
                          otherUserId: fromUserId,
                          otherUserName: fromName,
                          catName: catName,
                          requestId: requestId.isEmpty ? null : requestId,
                          catId: catId.isEmpty ? null : catId,
                          ownerId: type == 'adoption_request' ? userId : null,
                          adopterId:
                              type == 'adoption_request' ? fromUserId : null,
                          adopterName:
                              type == 'adoption_request' ? fromName : null,
                        ),
                      ),
                    );
                  } else if (fromUserId.isNotEmpty) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => UserProfileScreen(
                          targetUserId: fromUserId,
                          targetUserName: fromName,
                        ),
                      ),
                    );
                  }
                },
                leading: CircleAvatar(
                  backgroundColor: AppTheme.pastelPink.withValues(alpha: 0.35),
                  child: Icon(
                    _iconForType(type),
                    color: AppTheme.deepPlum,
                    size: 20,
                  ),
                ),
                title: Text(
                  _titleForType(type, fromName, catName),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14.5,
                    color: AppTheme.deepPlum,
                  ),
                ),
                subtitle: commentText.isNotEmpty
                    ? Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          commentText,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      )
                    : null,
                trailing: isRead
                    ? null
                    : TextButton(
                        onPressed: () =>
                            firestoreService.markNotificationRead(userId, doc.id),
                        child: const Text('Okundu'),
                      ),
              ),
            );
          },
        );
      },
    );
  }
}