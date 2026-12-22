import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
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
            hintText: 'Kullanıcı ara...',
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
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('users').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data!.docs.where((doc) {
            final data = doc.data() as Map<String, dynamic>? ?? const {};
            final name = (data['fullName'] ??
                    data['name'] ??
                    data['displayName'] ??
                    '')
                .toString()
                .toLowerCase();
            final username = (data['username'] ?? '').toString().toLowerCase();
            if (_query.isEmpty) return true;
            return name.contains(_query) || username.contains(_query);
          }).toList();

          if (docs.isEmpty) {
            return const Center(child: Text('Kullanıcı bulunamadı.'));
          }

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>? ?? const {};
              final uid = docs[index].id;
              final username = (data['username'] ?? '').toString().trim();
              final name = (data['fullName'] ??
                      data['name'] ??
                      data['displayName'] ??
                      (username.isNotEmpty ? '@$username' : 'Kullanıcı'))
                  .toString();
              final bio = (data['bio'] ?? '').toString().trim();
              final photoUrl = (data['photoUrl'] ?? '').toString().trim();

              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppTheme.pastelPink.withValues(alpha: 0.35),
                  backgroundImage:
                      photoUrl.startsWith('http') ? NetworkImage(photoUrl) : null,
                  child: !photoUrl.startsWith('http')
                      ? const Icon(Icons.person, color: AppTheme.deepPlum)
                      : null,
                ),
                title: Text(
                  name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppTheme.deepPlum,
                  ),
                ),
                subtitle: bio.isNotEmpty
                    ? Text(bio, maxLines: 1, overflow: TextOverflow.ellipsis)
                    : (username.isNotEmpty ? Text('@$username') : null),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => UserProfileScreen(
                        targetUserId: uid,
                        targetUserName: username.isNotEmpty ? username : name,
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