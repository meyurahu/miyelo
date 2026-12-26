import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/adoption_request_model.dart';
import '../models/cat_model.dart';
import '../models/followup_check_model.dart';
import '../models/post_model.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String buildDirectChatId(String userA, String userB) {
    final sorted = [userA.trim(), userB.trim()]..sort();
    return '${sorted[0]}_${sorted[1]}';
  }

  String buildAdoptionChatId({
    required String catId,
    required String adopterId,
  }) {
    return '${catId}_$adopterId';
  }

  Stream<QuerySnapshot> getUserDirectChatsStream(String userId) {
    return _firestore
        .collection('direct_chats')
        .where('participants', arrayContains: userId)
        .snapshots();
  }

  Stream<QuerySnapshot> getAdoptionChatsByOwnerStream(String ownerId) {
    return _firestore
        .collection('direct_chats')
        .where('participants', arrayContains: ownerId)
        .snapshots();
  }

  Stream<QuerySnapshot> getAdoptionChatsByAdopterStream(String adopterId) {
    return _firestore
        .collection('direct_chats')
        .where('participants', arrayContains: adopterId)
        .snapshots();
  }

  Stream<QuerySnapshot> getDirectMessagesStream(String chatId) {
    return _firestore
        .collection('direct_chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .snapshots();
  }

  Stream<QuerySnapshot> getChatMessagesStream(String chatId) {
    return getDirectMessagesStream(chatId);
  }

  Future<void> markChatRead({
    required String collectionName,
    required String chatId,
    required String userId,
  }) async {
    if (chatId.trim().isEmpty || userId.trim().isEmpty) return;
    await _firestore.collection('direct_chats').doc(chatId).set(
      {
        'unreadBy': FieldValue.arrayRemove([userId]),
      },
      SetOptions(merge: true),
    );
  }

  Future<void> sendDirectMessage({
    required String senderId,
    required String senderName,
    required String recipientId,
    required String recipientName,
    required String text,
  }) async {
    final trimmedText = text.trim();
    if (senderId.isEmpty || recipientId.isEmpty || trimmedText.isEmpty) return;

    final chatId = buildDirectChatId(senderId, recipientId);
    final now = DateTime.now();
    final chatRef = _firestore.collection('direct_chats').doc(chatId);
    final cleanSenderName =
        senderName.trim().isEmpty ? 'Miyelo Üyesi' : senderName.trim();
    final cleanRecipientName =
        recipientName.trim().isEmpty ? 'Miyelo Üyesi' : recipientName.trim();

    await chatRef.set(
      {
        'participants': [senderId, recipientId],
        'participantNames': {
          senderId: cleanSenderName,
          recipientId: cleanRecipientName,
        },
        'lastMessage': trimmedText,
        'lastSenderId': senderId,
        'unreadBy': recipientId != senderId ? [recipientId] : <String>[],
        'updatedAt': Timestamp.fromDate(now),
      },
      SetOptions(merge: true),
    );

    await chatRef.collection('messages').add({
      'senderId': senderId,
      'senderName': cleanSenderName,
      'text': trimmedText,
      'createdAt': Timestamp.fromDate(now),
    });

    if (recipientId != senderId) {
      await _firestore
          .collection('users')
          .doc(recipientId)
          .collection('notifications')
          .add({
        'type': 'direct_message',
        'chatId': chatId,
        'fromUserId': senderId,
        'fromUserName': cleanSenderName,
        'commentText': trimmedText,
        'isRead': false,
        'createdAt': Timestamp.fromDate(now),
      });
    }
  }

  Future<void> sendChatMessage({
    required String chatId,
    required String senderId,
    required String senderName,
    required String text,
    String? recipientUserId,
    String? catName,
  }) async {
    final trimmed = text.trim();
    if (chatId.isEmpty || senderId.isEmpty || trimmed.isEmpty) return;

    String targetUserId = (recipientUserId ?? '').trim();
    if (targetUserId.isEmpty && chatId.contains('_')) {
      final parts = chatId.split('_');
      for (final p in parts) {
        if (p.isNotEmpty && p != senderId) {
          targetUserId = p;
          break;
        }
      }
    }

    if (targetUserId.isNotEmpty) {
      await sendDirectMessage(
        senderId: senderId,
        senderName: senderName,
        recipientId: targetUserId,
        recipientName: 'Miyelo Üyesi',
        text: trimmed,
      );
      return;
    }

    final now = DateTime.now();
    final chatRef = _firestore.collection('direct_chats').doc(chatId);
    await chatRef.set(
      {
        'lastMessage': trimmed,
        'lastSenderId': senderId,
        'updatedAt': Timestamp.fromDate(now),
      },
      SetOptions(merge: true),
    );

    await chatRef.collection('messages').add({
      'senderId': senderId,
      'senderName':
          senderName.trim().isEmpty ? 'Miyelo Üyesi' : senderName.trim(),
      'text': trimmed,
      'createdAt': Timestamp.fromDate(now),
    });
  }

  Stream<List<CatModel>> getAvailableCats({String? city}) {
    var query = _firestore
        .collection('cats')
        .where('status', isEqualTo: 'available')
        .orderBy('createdAt', descending: true);

    if (city != null && city.trim().isNotEmpty) {
      query = _firestore
          .collection('cats')
          .where('status', isEqualTo: 'available')
          .where('city', isEqualTo: city.trim())
          .orderBy('createdAt', descending: true);
    }

    return query.snapshots().map(
          (snapshot) =>
              snapshot.docs.map((doc) => CatModel.fromFirestore(doc)).toList(),
        );
  }

  Stream<List<CatModel>> getCatsByOwner(String ownerId) {
    return _firestore
        .collection('cats')
        .where('ownerId', isEqualTo: ownerId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => CatModel.fromFirestore(doc)).toList(),
        );
  }

  Future<String> addCat(CatModel cat) async {
    final docRef = await _firestore.collection('cats').add(cat.toMap());
    return docRef.id;
  }

  Future<void> updateCatStatus(String catId, String status) {
    return _firestore.collection('cats').doc(catId).update({'status': status});
  }

  Future<void> updateCatListing({
    required String catId,
    required String name,
    required String breed,
    required String gender,
    required int ageMonths,
    required String city,
    required String district,
    required String description,
    required List<String> temperament,
    required bool isVaccinated,
    required bool isNeutered,
  }) {
    return _firestore.collection('cats').doc(catId).update({
      'name': name.trim(),
      'breed': breed.trim(),
      'gender': gender.trim(),
      'ageMonths': ageMonths,
      'city': city.trim(),
      'district': district.trim(),
      'description': description.trim(),
      'temperament': temperament,
      'isVaccinated': isVaccinated,
      'isNeutered': isNeutered,
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  Future<void> deleteCatListing(String catId) async {
    if (catId.trim().isEmpty) return;
    final batch = _firestore.batch();
    final catRef = _firestore.collection('cats').doc(catId.trim());
    batch.delete(catRef);

    // Bu ilana ait bekleyen başvuruları "İlandan Kalktı" olarak işaretle
    final requestsSnap = await _firestore
        .collection('adoption_requests')
        .where('catId', isEqualTo: catId.trim())
        .where('status', isEqualTo: 'pending')
        .get();

    final now = Timestamp.fromDate(DateTime.now());
    for (final doc in requestsSnap.docs) {
      batch.update(doc.reference, {
        'status': 'listing_deleted',
        'updatedAt': now,
      });
    }

    await batch.commit();
  }

  // --- FAVORİ İLANLAR ---
  Stream<Set<String>> getFavoriteCatIdsStream(String userId) {
    if (userId.trim().isEmpty) {
      return Stream.value(<String>{});
    }
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('favorite_cats')
        .snapshots()
        .map((snap) => snap.docs.map((doc) => doc.id).toSet());
  }

  Future<void> toggleFavoriteCat({
    required String userId,
    required CatModel cat,
    required bool isCurrentlyFavorite,
  }) async {
    if (userId.trim().isEmpty || cat.id.trim().isEmpty) return;
    final favRef = _firestore
        .collection('users')
        .doc(userId)
        .collection('favorite_cats')
        .doc(cat.id);

    if (isCurrentlyFavorite) {
      await favRef.delete();
    } else {
      await favRef.set({
        'catId': cat.id,
        'catName': cat.name,
        'city': cat.city,
        'district': cat.district,
        'createdAt': Timestamp.fromDate(DateTime.now()),
      });
    }
  }

  Stream<List<CatModel>> getFavoriteCatsStream(String userId) {
    if (userId.trim().isEmpty) {
      return Stream.value(const <CatModel>[]);
    }
    return getFavoriteCatIdsStream(userId).asyncMap((favIds) async {
      if (favIds.isEmpty) return const <CatModel>[];

      final cats = <CatModel>[];
      final idList = favIds.toList();

      for (var i = 0; i < idList.length; i += 10) {
        final chunk = idList.sublist(
          i,
          i + 10 > idList.length ? idList.length : i + 10,
        );
        final snap = await _firestore
            .collection('cats')
            .where(FieldPath.documentId, whereIn: chunk)
            .get();
        for (final doc in snap.docs) {
          cats.add(CatModel.fromFirestore(doc));
        }
      }

      cats.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return cats;
    });
  }

  Future<String> submitAdoptionRequest(AdoptionRequestModel request) async {
    if (request.ownerId.isNotEmpty && request.ownerId == request.adopterId) {
      throw Exception('Kendi ilanına sahiplenme başvurusu yapamazsın.');
    }

    // Kalıcı spam engeli: aynı kullanıcı aynı ilana zaten başvurduysa engelle
    final existingSnap = await _firestore
        .collection('adoption_requests')
        .where('catId', isEqualTo: request.catId)
        .where('adopterId', isEqualTo: request.adopterId)
        .get();

    final hasActiveRequest = existingSnap.docs.any((doc) {
      final status = (doc.data()['status'] ?? '').toString().trim().toLowerCase();
      return status == 'pending' || status == 'approved';
    });

    if (hasActiveRequest) {
      throw Exception('${request.catName} için zaten aktif bir başvurun var.');
    }

    final requestRef = _firestore.collection('adoption_requests').doc();
    final now = DateTime.now();
    final adopterName = request.adopterName.trim().isEmpty
        ? 'Miyelo Üyesi'
        : request.adopterName.trim();
    const defaultOwnerName = 'Miyelo Üyesi';

    await requestRef.set(request.toMap());

    if (request.ownerId.isNotEmpty && request.ownerId != request.adopterId) {
      final chatId = buildDirectChatId(request.adopterId, request.ownerId);
      final chatRef = _firestore.collection('direct_chats').doc(chatId);
      final previewText = request.message.trim().isEmpty
          ? '${request.catName} ilanı için sahiplenme talebi gönderdi.'
          : '${request.catName}: ${request.message.trim()}';

      await chatRef.set(
        {
          'participants': [request.adopterId, request.ownerId],
          'participantNames': {
            request.adopterId: adopterName,
            request.ownerId: defaultOwnerName,
          },
          'lastMessage': previewText,
          'lastSenderId': request.adopterId,
          'unreadBy': [request.ownerId],
          'updatedAt': Timestamp.fromDate(now),
        },
        SetOptions(merge: true),
      );

      await chatRef.collection('messages').add({
        'senderId': request.adopterId,
        'senderName': adopterName,
        'text': previewText,
        'createdAt': Timestamp.fromDate(now),
      });

      await _firestore
          .collection('users')
          .doc(request.ownerId)
          .collection('notifications')
          .add({
        'type': 'adoption_request',
        'requestId': requestRef.id,
        'chatId': chatId,
        'catId': request.catId,
        'catName': request.catName,
        'fromUserId': request.adopterId,
        'fromUserName': adopterName,
        'commentText': previewText,
        'isRead': false,
        'createdAt': Timestamp.fromDate(now),
      });
    }

    return requestRef.id;
  }

  Stream<List<AdoptionRequestModel>> getIncomingRequestsForOwner(
    String ownerId,
  ) {
    return _firestore
        .collection('adoption_requests')
        .where('ownerId', isEqualTo: ownerId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => AdoptionRequestModel.fromFirestore(doc))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Stream<List<AdoptionRequestModel>> getMyAdoptionRequests(String adopterId) {
    return _firestore
        .collection('adoption_requests')
        .where('adopterId', isEqualTo: adopterId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => AdoptionRequestModel.fromFirestore(doc))
          .toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Future<void> approveAdoptionRequest(AdoptionRequestModel request) async {
    final batch = _firestore.batch();
    final now = DateTime.now();

    final requestRef =
        _firestore.collection('adoption_requests').doc(request.id);
    final catRef = _firestore.collection('cats').doc(request.catId);

    batch.update(requestRef, {
      'status': 'approved',
      'updatedAt': Timestamp.fromDate(now),
    });
    batch.update(catRef, {'status': 'adopted'});

    final otherRequestsSnap = await _firestore
        .collection('adoption_requests')
        .where('catId', isEqualTo: request.catId)
        .where('status', isEqualTo: 'pending')
        .get();
    for (final doc in otherRequestsSnap.docs) {
      if (doc.id != request.id) {
        batch.update(doc.reference, {
          'status': 'rejected',
          'updatedAt': Timestamp.fromDate(now),
        });
      }
    }

    for (final days in [7, 30, 90]) {
      final followupRef = _firestore.collection('followup_checks').doc();
      final followup = FollowupCheckModel(
        id: followupRef.id,
        adoptionRequestId: request.id,
        catId: request.catId,
        adopterId: request.adopterId,
        ownerId: request.ownerId,
        dayMilestone: days,
        dueDate: now.add(Duration(days: days)),
      );
      batch.set(followupRef, followup.toMap());
    }

    await batch.commit();

    if (request.adopterId.isNotEmpty) {
      final chatId = buildDirectChatId(request.ownerId, request.adopterId);
      await _firestore
          .collection('users')
          .doc(request.adopterId)
          .collection('notifications')
          .add({
        'type': 'adoption_approved',
        'requestId': request.id,
        'chatId': chatId,
        'catId': request.catId,
        'catName': request.catName,
        'fromUserId': request.ownerId,
        'fromUserName': 'Miyelo Üyesi',
        'commentText':
            '${request.catName} için sahiplendirme talebin onaylandı! 7/30/90. gün takip planı açıldı.',
        'isRead': false,
        'createdAt': Timestamp.fromDate(now),
      });
    }
  }

  Future<void> rejectAdoptionRequest(AdoptionRequestModel request) async {
    final batch = _firestore.batch();
    final requestRef =
        _firestore.collection('adoption_requests').doc(request.id);

    batch.update(requestRef, {
      'status': 'rejected',
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });

    final remainingSnap = await _firestore
        .collection('adoption_requests')
        .where('catId', isEqualTo: request.catId)
        .where('status', isEqualTo: 'pending')
        .get();
    final otherPending =
        remainingSnap.docs.where((d) => d.id != request.id).isNotEmpty;
    if (!otherPending) {
      batch.update(
        _firestore.collection('cats').doc(request.catId),
        {'status': 'available'},
      );
    }

    await batch.commit();
  }

  Stream<List<FollowupCheckModel>> getFollowupsForAdopter(String adopterId) {
    return _firestore
        .collection('followup_checks')
        .where('adopterId', isEqualTo: adopterId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs
          .map((doc) => FollowupCheckModel.fromFirestore(doc))
          .toList();
      list.sort((a, b) => a.dueDate.compareTo(b.dueDate));
      return list;
    });
  }

  Future<void> submitFollowupReport({
    required String followupId,
    required String healthNote,
    String? photoUrl,
  }) {
    return _firestore.collection('followup_checks').doc(followupId).update({
      'status': 'submitted',
      'healthNote': healthNote.trim(),
      'photoUrl': photoUrl,
      'submittedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  Stream<List<PostModel>> getPostsStream() {
    return _firestore
        .collection('posts')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => PostModel.fromDoc(doc)).toList(),
        );
  }

  Stream<List<PostModel>> getPostsByAuthor(String authorId) {
    return _firestore
        .collection('posts')
        .where('authorId', isEqualTo: authorId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map((doc) => PostModel.fromDoc(doc)).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Future<void> createPost(PostModel post) async {
    await _firestore.collection('posts').add(post.toMap());
  }

  Future<void> updatePostCaption(String postId, String newCaption) async {
    await _firestore.collection('posts').doc(postId).update({
      'caption': newCaption.trim(),
      'isEdited': true,
    });
  }

  Future<void> deletePost(String postId) async {
    if (postId.trim().isEmpty) return;
    final postRef = _firestore.collection('posts').doc(postId);

    // Önce ana gönderiyi sil
    await postRef.delete();

    // Alt yorumları temizlemeyi dene (yetki hatası verirse gönderi silinmiş kalır)
    try {
      final commentsSnap = await postRef.collection('comments').get();
      if (commentsSnap.docs.isNotEmpty) {
        final batch = _firestore.batch();
        for (final doc in commentsSnap.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    } catch (_) {
      // Yorum silme kuralı engellerse sessizce geç
    }
  }

  Future<void> deleteComment(String postId, String commentId) async {
    if (postId.trim().isEmpty || commentId.trim().isEmpty) return;

    final postRef = _firestore.collection('posts').doc(postId);
    final commentRef = postRef.collection('comments').doc(commentId);

    await _firestore.runTransaction((tx) async {
      final postSnap = await tx.get(postRef);
      if (!postSnap.exists) return;

      final data = postSnap.data() ?? const {};
      final currentCount = (data['commentCount'] is num)
          ? (data['commentCount'] as num).toInt()
          : 0;

      tx.delete(commentRef);
      tx.update(postRef, {
        'commentCount': currentCount > 0 ? currentCount - 1 : 0,
      });
    });
  }

  Future<void> toggleLike(
    String postId,
    String userId, {
    String? actorName,
    String? postOwnerId,
    String? postCaption,
  }) async {
    final postDoc = _firestore.collection('posts').doc(postId);
    bool addedLike = false;

    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(postDoc);
      if (!snap.exists) return;
      final data = snap.data() ?? const {};
      final likes = (data['likedBy'] is List)
          ? (data['likedBy'] as List).map((e) => e.toString()).toList()
          : <String>[];

      if (likes.contains(userId)) {
        likes.remove(userId);
        addedLike = false;
      } else {
        likes.add(userId);
        addedLike = true;
      }
      tx.update(postDoc, {'likedBy': likes});
    });

    if (addedLike &&
        postOwnerId != null &&
        postOwnerId.isNotEmpty &&
        postOwnerId != userId) {
      await _firestore
          .collection('users')
          .doc(postOwnerId)
          .collection('notifications')
          .add({
        'type': 'like',
        'postId': postId,
        'postCaption': (postCaption ?? '').trim(),
        'fromUserId': userId,
        'fromUserName': (actorName ?? 'Miyelo Üyesi').trim(),
        'commentText': '',
        'isRead': false,
        'createdAt': Timestamp.fromDate(DateTime.now()),
      });
    }
  }

  Stream<List<PostCommentModel>> getCommentsStream(String postId) {
    return _firestore
        .collection('posts')
        .doc(postId)
        .collection('comments')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => PostCommentModel.fromDoc(doc))
              .toList(),
        );
  }

  Future<void> addComment(
    String postId,
    PostCommentModel comment, {
    String? postOwnerId,
    String? postCaption,
  }) async {
    final postDoc = _firestore.collection('posts').doc(postId);
    final commentDoc = postDoc.collection('comments').doc();

    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(postDoc);
      final data = snap.data() ?? const {};
      final currentCount = (data['commentCount'] is num)
          ? (data['commentCount'] as num).toInt()
          : 0;
      tx.set(commentDoc, comment.toMap());
      tx.update(postDoc, {'commentCount': currentCount + 1});
    });

    if (postOwnerId != null &&
        postOwnerId.isNotEmpty &&
        postOwnerId != comment.authorId) {
      await _firestore
          .collection('users')
          .doc(postOwnerId)
          .collection('notifications')
          .add({
        'type': 'comment',
        'postId': postId,
        'postCaption': (postCaption ?? '').trim(),
        'fromUserId': comment.authorId,
        'fromUserName': comment.authorName,
        'commentText': comment.text,
        'isRead': false,
        'createdAt': Timestamp.fromDate(comment.createdAt),
      });
    }

    final targetCommentAuthorId = comment.replyToAuthorId.trim();
    if (targetCommentAuthorId.isNotEmpty &&
        targetCommentAuthorId != comment.authorId &&
        targetCommentAuthorId != postOwnerId) {
      await _firestore
          .collection('users')
          .doc(targetCommentAuthorId)
          .collection('notifications')
          .add({
        'type': 'comment_reply',
        'postId': postId,
        'postCaption': (postCaption ?? '').trim(),
        'fromUserId': comment.authorId,
        'fromUserName': comment.authorName,
        'commentText': comment.text,
        'isRead': false,
        'createdAt': Timestamp.fromDate(comment.createdAt),
      });
    }
  }

  Future<void> toggleCommentLike(
    String postId,
    PostCommentModel comment,
    String userId, {
    String? actorName,
  }) async {
    if (userId.isEmpty || comment.id.isEmpty) return;
    final commentRef = _firestore
        .collection('posts')
        .doc(postId)
        .collection('comments')
        .doc(comment.id);

    bool addedLike = false;

    await _firestore.runTransaction((tx) async {
      final snap = await tx.get(commentRef);
      if (!snap.exists) return;
      final data = snap.data() ?? const {};
      final likes = (data['likedBy'] is List)
          ? (data['likedBy'] as List).map((e) => e.toString()).toList()
          : <String>[];

      if (likes.contains(userId)) {
        likes.remove(userId);
        addedLike = false;
      } else {
        likes.add(userId);
        addedLike = true;
      }
      tx.update(commentRef, {'likedBy': likes});
    });

    if (addedLike &&
        comment.authorId.isNotEmpty &&
        comment.authorId != userId) {
      await _firestore
          .collection('users')
          .doc(comment.authorId)
          .collection('notifications')
          .add({
        'type': 'comment_like',
        'postId': postId,
        'postCaption': '',
        'fromUserId': userId,
        'fromUserName': (actorName ?? 'Miyelo Üyesi').trim(),
        'commentText': comment.text,
        'isRead': false,
        'createdAt': Timestamp.fromDate(DateTime.now()),
      });
    }
  }

  Stream<QuerySnapshot> getNotificationsStream(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications')
        .snapshots();
  }

  Future<void> markNotificationRead(String userId, String notificationId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications')
        .doc(notificationId)
        .update({'isRead': true});
  }

  Stream<List<String>> getFollowingIds(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('following')
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toList());
  }

  Stream<List<String>> getFollowersIds(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('followers')
        .snapshots()
        .map((snap) => snap.docs.map((d) => d.id).toList());
  }

  Future<void> toggleFollow({
    required String currentUserId,
    required String currentUserName,
    required String targetUserId,
    required String targetUserName,
    required bool currentlyFollowing,
  }) async {
    if (currentUserId.isEmpty ||
        targetUserId.isEmpty ||
        currentUserId == targetUserId) {
      return;
    }

    final followingRef = _firestore
        .collection('users')
        .doc(currentUserId)
        .collection('following')
        .doc(targetUserId);

    final followerRef = _firestore
        .collection('users')
        .doc(targetUserId)
        .collection('followers')
        .doc(currentUserId);

    if (currentlyFollowing) {
      await followingRef.delete();
      await followerRef.delete();
    } else {
      await followingRef.set({
        'userId': targetUserId,
        'name': targetUserName,
        'createdAt': Timestamp.fromDate(DateTime.now()),
      });
      await followerRef.set({
        'userId': currentUserId,
        'name': currentUserName,
        'createdAt': Timestamp.fromDate(DateTime.now()),
      });
    }
  }
}