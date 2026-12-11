import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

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
  String _resolvedRecipientName = '';
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    _resolvedRecipientName = widget.recipientName.trim().isEmpty
        ? 'Miyelo Üyesi'
        : widget.recipientName.trim();
    _chatId = _currentUserId.isNotEmpty
        ? _firestoreService.buildDirectChatId(_currentUserId, widget.recipientId)
        : '';

    _resolveRecipientName();
    if (_currentUserId.isNotEmpty && _chatId.isNotEmpty) {
      _firestoreService.markChatRead(
        collectionName: 'direct_chats',
        chatId: _chatId,
        userId: _currentUserId,
      );
    }
  }

  Future<void> _resolveRecipientName() async {
    if (widget.recipientId.trim().isEmpty) return;
    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.recipientId.trim())
          .get();
      final data = userDoc.data();
      final fetchedName = (data?['fullName'] ??
              data?['name'] ??
              data?['displayName'] ??
              '')
          .toString()
          .trim();
      if (fetchedName.isNotEmpty && mounted) {
        setState(() => _resolvedRecipientName = fetchedName);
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
    final displayName = (user?.displayName ?? '').trim();
    if (displayName.isNotEmpty) return displayName;
    final email = (user?.email ?? '').trim();
    if (email.contains('@')) return email.split('@').first;
    return 'Miyelo Üyesi';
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
        recipientName: _resolvedRecipientName,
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
            String titleName = _resolvedRecipientName;
            final chatData = chatSnap.data?.data() as Map<String, dynamic>?;
            final namesMap =
                chatData?['participantNames'] as Map<String, dynamic>?;
            final mapName = namesMap?[widget.recipientId]?.toString().trim();
            if (mapName != null &&
                mapName.isNotEmpty &&
                mapName != 'İlan Sahibi') {
              titleName = mapName;
            }

            return clickableUserName(
              context: context,
              userId: widget.recipientId,
              userName: titleName,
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
                          final senderName =
                              (data['senderName'] ?? 'Miyelo Üyesi')
                                  .toString();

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
                                color: isMe
                                    ? AppTheme.deepPlum
                                    : Colors.white,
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
                      icon: const Icon(Icons.send, color: Colors.white, size: 20),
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