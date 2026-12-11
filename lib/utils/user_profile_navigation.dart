import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/user_model.dart';
import '../screens/profile_screen.dart';
import '../screens/user_profile_screen.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';

final Map<String, String> _resolvedUsernameCache = <String, String>{};

void invalidateResolvedUsername(String userId) {
  final cleanId = userId.trim();
  if (cleanId.isNotEmpty) {
    _resolvedUsernameCache.remove(cleanId);
  }
}

void setResolvedUsernameCache(String userId, String username) {
  final cleanId = userId.trim();
  if (cleanId.isNotEmpty && username.trim().isNotEmpty) {
    _resolvedUsernameCache[cleanId] = username.trim();
  }
}

String _sanitizeUsername(
  String? rawName, {
  String? fallbackUid,
}) {
  final normalized = UserModel.normalizeUsername(
    rawName,
    fallbackUid: fallbackUid,
  );
  if (normalized.isNotEmpty) return normalized;
  return 'miyelo_uye';
}

Future<String> resolveCanonicalUsername(
  String userId, {
  String? fallbackName,
}) async {
  final cleanId = userId.trim();
  final fallback = _sanitizeUsername(fallbackName, fallbackUid: cleanId);
  if (cleanId.isEmpty) return fallback;

  if (_resolvedUsernameCache.containsKey(cleanId)) {
    return _resolvedUsernameCache[cleanId]!;
  }

  try {
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(cleanId)
        .get();
    final data = doc.data();
    final fetchedUsername = (data?['username'] ?? '').toString().trim();
    final fetchedFullName = (data?['fullName'] ?? '').toString().trim();
    final email = (data?['email'] ?? '').toString().trim();

    final resolved = fetchedUsername.isNotEmpty
        ? UserModel.normalizeUsername(
            fetchedUsername,
            fallbackFullName: fetchedFullName,
            fallbackEmail: email,
            fallbackUid: cleanId,
          )
        : UserModel.normalizeUsername(
            fallbackName,
            fallbackFullName: fetchedFullName,
            fallbackEmail: email,
            fallbackUid: cleanId,
          );

    _resolvedUsernameCache[cleanId] = resolved;
    return resolved;
  } catch (_) {
    return fallback;
  }
}

Future<void> openUserProfileScreen(
  BuildContext context, {
  required String targetUserId,
  String? targetUserName,
}) async {
  final cleanUserId = targetUserId.trim();
  if (cleanUserId.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Kullanıcı bilgisi bulunamadı.')),
    );
    return;
  }

  final authService = AuthService();
  final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
  if (currentUserId.isNotEmpty && cleanUserId == currentUserId) {
    final UserModel? currentProfile = await authService.getCurrentUserProfile();
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProfileScreen(
          profile: currentProfile,
          onOpenQuiz: () async {
            bool hasBalconyNet = currentProfile?.hasBalconyNet ?? false;
            bool hasOtherPets = currentProfile?.hasOtherPets ?? false;
            bool hasDedicatedBudget = true;
            bool staysAloneLongHours = false;

            await showDialog<int>(
              context: context,
              builder: (dialogContext) {
                return StatefulBuilder(
                  builder: (dialogContext, setDialogState) {
                    return AlertDialog(
                      title: const Text('Yuva Uyum & Puanlama Testi'),
                      content: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text(
                                'Balkon ve camlarda kedi filesi var',
                              ),
                              value: hasBalconyNet,
                              activeTrackColor: AppTheme.pastelPink,
                              onChanged: (val) =>
                                  setDialogState(() => hasBalconyNet = val),
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text(
                                'Düzenli mama ve veteriner bütçem hazır',
                              ),
                              value: hasDedicatedBudget,
                              activeTrackColor: AppTheme.pastelPink,
                              onChanged: (val) => setDialogState(
                                () => hasDedicatedBudget = val,
                              ),
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text(
                                'Evde gün boyu uzun süre yalnız kalmaz',
                              ),
                              value: !staysAloneLongHours,
                              activeTrackColor: AppTheme.softLavender,
                              onChanged: (val) => setDialogState(
                                () => staysAloneLongHours = !val,
                              ),
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text(
                                'Evde başka evcil hayvan yaşıyor',
                              ),
                              value: hasOtherPets,
                              activeTrackColor: AppTheme.softLavender,
                              onChanged: (val) =>
                                  setDialogState(() => hasOtherPets = val),
                            ),
                          ],
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Vazgeç'),
                        ),
                        ElevatedButton(
                          onPressed: () async {
                            final score =
                                await authService.saveLivingConditionsQuiz(
                              hasBalconyNet: hasBalconyNet,
                              hasOtherPets: hasOtherPets,
                              hasDedicatedBudget: hasDedicatedBudget,
                              staysAloneLongHours: staysAloneLongHours,
                            );
                            if (!dialogContext.mounted) return;
                            Navigator.pop(dialogContext, score);
                          },
                          child: const Text('Puanı Kaydet'),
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
    );
    return;
  }

  final canonicalUsername = await resolveCanonicalUsername(
    cleanUserId,
    fallbackName: targetUserName,
  );
  if (!context.mounted) return;

  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => UserProfileScreen(
        targetUserId: cleanUserId,
        targetUserName: canonicalUsername,
      ),
    ),
  );
}

Widget clickableUserName({
  required BuildContext context,
  required String userId,
  required String userName,
  TextStyle? style,
  int maxLines = 1,
  TextOverflow overflow = TextOverflow.ellipsis,
}) {
  final initialName = _sanitizeUsername(userName, fallbackUid: userId);

  return FutureBuilder<String>(
    future: resolveCanonicalUsername(userId, fallbackName: initialName),
    initialData: _resolvedUsernameCache[userId.trim()] ?? initialName,
    builder: (context, snapshot) {
      final displayName =
          _sanitizeUsername(snapshot.data ?? initialName, fallbackUid: userId);

      return InkWell(
        onTap: () => openUserProfileScreen(
          context,
          targetUserId: userId,
          targetUserName: displayName,
        ),
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text(
            displayName,
            maxLines: maxLines,
            overflow: overflow,
            style: style,
          ),
        ),
      );
    },
  );
}