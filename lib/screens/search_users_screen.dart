import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/living_score_badge.dart';
import 'user_profile_screen.dart';

class SearchUsersScreen extends StatefulWidget {
  const SearchUsersScreen({super.key});

  @override
  State<SearchUsersScreen> createState() => _SearchUsersScreenState();
}

class _SearchUsersScreenState extends State<SearchUsersScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'Kullanıcı adı ara...',
            border: InputBorder.none,
          ),
          onChanged: (val) => setState(
            () => _query = val.trim().toLowerCase().replaceFirst('@', ''),
          ),
        ),
        actions: [
          if (_query.isNotEmpty)
            IconButton(
              onPressed: () {
                _searchController.clear();
                setState(() => _query = '');
              },
              icon: const Icon(Icons.close),
            ),
        ],
      ),
      body: _query.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.search_rounded,
                      size: 48,
                      color: AppTheme.deepPlum.withValues(alpha: 0.35),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Kullanıcı adı yazarak arama yapabilirsin.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14.5,
                        color: AppTheme.deepPlum.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : StreamBuilder<QuerySnapshot>(
              stream:
                  FirebaseFirestore.instance.collection('users').snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting ||
                    !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = snapshot.data!.docs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>? ?? const {};
                  final username =
                      (data['username'] ?? '').toString().trim().toLowerCase();
                  return username.isNotEmpty && username.contains(_query);
                }).toList();

                if (docs.isEmpty) {
                  return Center(
                    child: Text(
                      'Bu kullanıcı adına uygun kişi bulunamadı.',
                      style: TextStyle(
                        color: AppTheme.deepPlum.withValues(alpha: 0.75),
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final data =
                        docs[index].data() as Map<String, dynamic>? ?? const {};
                    final uid = docs[index].id;
                    final username = (data['username'] ?? '').toString().trim();
                    final fullName = (data['fullName'] ??
                            data['name'] ??
                            data['displayName'] ??
                            '')
                        .toString()
                        .trim();
                    final photoUrl = (data['photoUrl'] ?? '').toString().trim();
                    final livingScore = (data['livingScore'] is num)
                        ? (data['livingScore'] as num).toInt()
                        : 0;
                    final livingQuizCompleted =
                        (data['livingQuizCompleted'] as bool?) ?? false;

                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor:
                            AppTheme.pastelPink.withValues(alpha: 0.35),
                        backgroundImage: photoUrl.startsWith('http')
                            ? NetworkImage(photoUrl)
                            : null,
                        child: !photoUrl.startsWith('http')
                            ? const Icon(Icons.person, color: AppTheme.deepPlum)
                            : null,
                      ),
                      title: Row(
                        children: [
                          Flexible(
                            child: Text(
                              '@$username',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppTheme.deepPlum,
                              ),
                            ),
                          ),
                          if (livingQuizCompleted) ...[
                            const SizedBox(width: 6),
                            LivingScoreBadge(
                              score: livingScore,
                              isCompleted: true,
                              compact: true,
                            ),
                          ],
                        ],
                      ),
                      subtitle: fullName.isNotEmpty ? Text(fullName) : null,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => UserProfileScreen(
                              targetUserId: uid,
                              targetUserName: username,
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
    );
  }
}