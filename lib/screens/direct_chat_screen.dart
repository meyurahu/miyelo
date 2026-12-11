import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/user_model.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import '../utils/user_profile_navigation.dart';

class DirectChatScreen extends StatefulWidget {
  final String recipientId;
  final String recipientName;

  const DirectChatScreen({
    super.key,
    required this.recipientId,
    required this.recipientName,
  });

  @override
  State<DirectChatScreen> createState() => _DirectChatScreenState();
}

class _DirectChatScreenState extends State<DirectChatScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  late final String _currentUserId;
  late final String _chatId;
  String _resolvedRecipientUsername = '';
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    _resolvedRecipientUsername = UserModel.normalizeUsername(
      widget.recipientName,
      fallbackUid: widget.recipientId,
    );
    _chatId = _currentUserId.isNotEmpty
        ? _firestoreService.buildDirectChatId(_currentUserId, widget.recipientId)
        : '';

    _resolveRecipientUsername();
    if (_currentUserId.isNotEmpty && _chatId.isNotEmpty) {
      _firestoreService.markChatRead(
        collectionName: 'direct_chats',
        chatId: _chatId,
        userId: _currentUserId,
      );
    }
  }

  Future<void> _resolveRecipientUsername() async {
    if (widget.recipientId.trim().isEmpty) return;
    try {
      final canonical = await resolveCanonicalUsername(
        widget.recipientId.trim(),
        fallbackName: widget.recipientName,
      );
      if (canonical.isNotEmpty && mounted) {
        setState(() => _resolvedRecipientUsername = canonical);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _currentUserName() {
    final user = FirebaseAuth.instance.currentUser;
    return UserModel.normalizeUsername(
      user?.displayName,
      fallbackEmail: user?.email,
      fallbackUid: user?.uid,
    );
  }

  Future<void> _handleSend() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending || _currentUserId.isEmpty) return;

    setState(() => _isSending = true);
    _messageController.clear();
    try {
      await _firestoreService.sendDirectMessage(
        senderId: _currentUserId,
        senderName: _currentUserName(),
        recipientId: widget.recipientId,
        recipientName: _resolvedRecipientUsername,
        text: text,
      );
      if (_scrollController.hasClients) {
        await Future.delayed(const Duration(milliseconds: 80));
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.creamBackground,
      appBar: AppBar(
        backgroundColor: AppTheme.creamBackground,
        surfaceTintColor: Colors.transparent,
        title: StreamBuilder<DocumentSnapshot>(
          stream: _chatId.isEmpty
              ? null
              : FirebaseFirestore.instance
                  .collection('direct_chats')
                  .doc(_chatId)
                  .snapshots(),
          builder: (context, chatSnap) {
            String titleUsername = _resolvedRecipientUsername;
            final chatData = chatSnap.data?.data() as Map<String, dynamic>?;
            final namesMap =
                chatData?['participantNames'] as Map<String, dynamic>?;
            final mapName = namesMap?[widget.recipientId]?.toString().trim();
            if (mapName != null &&
                mapName.isNotEmpty &&
                mapName != 'İlan Sahibi') {
              titleUsername = UserModel.normalizeUsername(
                mapName,
                fallbackUid: widget.recipientId,
              );
            }

            return clickableUserName(
              context: context,
              userId: widget.recipientId,
              userName: titleUsername,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.deepPlum,
              ),
            );
          },
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _chatId.isEmpty
                ? const Center(child: Text('Sohbet başlatılamadı.'))
                : StreamBuilder<QuerySnapshot>(
                    stream: _firestoreService.getDirectMessagesStream(_chatId),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState ==
                              ConnectionState.waiting &&
                          !snapshot.hasData) {
                        return const Center(
                          child: CircularProgressIndicator(),
                        );
                      }
                      final docs = snapshot.data?.docs ?? const [];
                      if (docs.isEmpty) {
                        return Center(
                          child: Text(
                            'Henüz mesaj yok. İlk mesajı sen gönder!',
                            style: TextStyle(
                              color: AppTheme.deepPlum.withValues(alpha: 0.7),
                            ),
                          ),
                        );
                      }

                      return ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: docs.length,
                        itemBuilder: (context, index) {
                          final data =
                              docs[index].data() as Map<String, dynamic>;
                          final senderId =
                              (data['senderId'] ?? '').toString();
                          final isMe = senderId == _currentUserId;
                          final text = (data['text'] ?? '').toString();
                          final senderName = UserModel.normalizeUsername(
                            (data['senderName'] ?? '').toString(),
                            fallbackUid: senderId,
                          );

                          return Align(
                            alignment: isMe
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.of(context).size.width * 0.76,
                              ),
                              decoration: BoxDecoration(
                                color: isMe ? AppTheme.deepPlum : Colors.white,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (!isMe)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 4),
                                      child: clickableUserName(
                                        context: context,
                                        userId: senderId,
                                        userName: senderName,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: AppTheme.softLavender,
                                        ),
                                      ),
                                    ),
                                  Text(
                                    text,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      color: isMe
                                          ? Colors.white
                                          : AppTheme.deepPlum,
                                    ),
                                  ),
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
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _handleSend(),
                      decoration: InputDecoration(
                        hintText: 'Mesaj yaz...',
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppTheme.deepPlum,
                    child: IconButton(
                      onPressed: _isSending ? null : _handleSend,
                      icon: const Icon(
                        Icons.send,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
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

class DirectInboxScreen extends StatelessWidget {
  const DirectInboxScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    final firestoreService = FirestoreService();

    if (currentUserId.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Mesaj Kutusu (DM)'),
        ),
        body: const Center(
          child: Text('Mesaj kutusunu görmek için giriş yapmalısın.'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mesaj Kutusu (DM)'),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: firestoreService.getUserDirectChatsStream(currentUserId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text('Sohbetler yüklenemedi: ${snapshot.error}'),
              ),
            );
          }

          final docs = snapshot.data?.docs.toList() ?? [];
          if (docs.isEmpty) {
            return Center(
              child: Text(
                'Henüz mesajlaşman yok.',
                style: TextStyle(
                  color: AppTheme.deepPlum.withValues(alpha: 0.75),
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final data =
                  docs[index].data() as Map<String, dynamic>? ?? const {};
              final participants = (data['participants'] is List)
                  ? (data['participants'] as List)
                      .map((e) => e.toString())
                      .toList()
                  : const <String>[];
              final otherId = participants.firstWhere(
                (id) => id != currentUserId,
                orElse: () => '',
              );
              final namesMap = (data['participantNames'] is Map)
                  ? Map<String, dynamic>.from(data['participantNames'] as Map)
                  : const <String, dynamic>{};
              final rawOtherName = (namesMap[otherId] ??
                      data['otherUserName'] ??
                      '')
                  .toString();
              final normalizedOtherName = UserModel.normalizeUsername(
                rawOtherName,
                fallbackUid: otherId,
              );
              final lastMessage = (data['lastMessage'] ?? '').toString();
              final unreadList = (data['unreadBy'] is List)
                  ? (data['unreadBy'] as List)
                      .map((e) => e.toString())
                      .toList()
                  : const <String>[];
              final isUnread = unreadList.contains(currentUserId);

              return Card(
                color: isUnread
                    ? AppTheme.pastelPink.withValues(alpha: 0.16)
                    : null,
                child: ListTile(
                  leading: GestureDetector(
                    onTap: otherId.isEmpty
                        ? null
                        : () => openUserProfileScreen(
                              context,
                              targetUserId: otherId,
                              targetUserName: normalizedOtherName,
                            ),
                    child: CircleAvatar(
                      backgroundColor:
                          AppTheme.pastelPink.withValues(alpha: 0.35),
                      child: const Icon(
                        Icons.chat_bubble_outline,
                        color: AppTheme.deepPlum,
                      ),
                    ),
                  ),
                  title: otherId.isEmpty
                      ? Text(
                          normalizedOtherName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.deepPlum,
                          ),
                        )
                      : clickableUserName(
                          context: context,
                          userId: otherId,
                          userName: normalizedOtherName,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.deepPlum,
                          ),
                        ),
                  subtitle: lastMessage.isNotEmpty
                      ? Text(
                          lastMessage,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        )
                      : null,
                  trailing: isUnread
                      ? Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.deepPlum,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'Yeni',
                            style: TextStyle(color: Colors.white, fontSize: 11),
                          ),
                        )
                      : const Icon(Icons.chevron_right),
                  onTap: otherId.isEmpty
                      ? null
                      : () async {
                          final canonicalUsername =
                              await resolveCanonicalUsername(
                            otherId,
                            fallbackName: normalizedOtherName,
                          );
                          if (!context.mounted) return;
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => DirectChatScreen(
                                recipientId: otherId,
                                recipientName: canonicalUsername,
                              ),
                            ),
                          );
                        },
                ),
              );
            },
          );
        },
      ),
    );
  }
}