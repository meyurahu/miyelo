import 'package:cloud_firestore/cloud_firestore.dart';

Map<String, dynamic> _extractData(DocumentSnapshot doc) {
  final raw = doc.data();
  if (raw is Map<String, dynamic>) {
    return raw;
  }
  return const <String, dynamic>{};
}

class PostCommentModel {
  final String id;
  final String authorId;
  final String authorName;
  final String text;
  final String replyToAuthorId;
  final String replyToAuthorName;
  final List<String> likedBy;
  final DateTime createdAt;

  const PostCommentModel({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.text,
    this.replyToAuthorId = '',
    this.replyToAuthorName = '',
    this.likedBy = const [],
    required this.createdAt,
  });

  factory PostCommentModel.fromDoc(DocumentSnapshot doc) {
    final data = _extractData(doc);
    final ts = data['createdAt'];
    final rawLikes = data['likedBy'];

    return PostCommentModel(
      id: doc.id,
      authorId: (data['authorId'] ?? '').toString(),
      authorName: (data['authorName'] ?? 'Miyelo Üyesi').toString(),
      text: (data['text'] ?? '').toString(),
      replyToAuthorId: (data['replyToAuthorId'] ?? '').toString(),
      replyToAuthorName: (data['replyToAuthorName'] ?? '').toString(),
      likedBy: rawLikes is List
          ? rawLikes.map((e) => e.toString()).toList()
          : const <String>[],
      createdAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'authorId': authorId,
      'authorName': authorName,
      'text': text,
      'replyToAuthorId': replyToAuthorId,
      'replyToAuthorName': replyToAuthorName,
      'likedBy': likedBy,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}

class PostModel {
  final String id;
  final String authorId;
  final String authorName;
  final String caption;
  final String photoUrl;
  final List<String> likedBy;
  final int commentCount;
  final bool isEdited;
  final DateTime createdAt;

  const PostModel({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.caption,
    required this.photoUrl,
    required this.likedBy,
    required this.commentCount,
    this.isEdited = false,
    required this.createdAt,
  });

  factory PostModel.fromDoc(DocumentSnapshot doc) {
    final data = _extractData(doc);
    final ts = data['createdAt'];
    final rawLikes = data['likedBy'];

    return PostModel(
      id: doc.id,
      authorId: (data['authorId'] ?? '').toString(),
      authorName: (data['authorName'] ?? 'Miyelo Üyesi').toString(),
      caption: (data['caption'] ?? '').toString(),
      photoUrl: (data['photoUrl'] ?? '').toString(),
      likedBy: rawLikes is List
          ? rawLikes.map((e) => e.toString()).toList()
          : const <String>[],
      commentCount: (data['commentCount'] is num)
          ? (data['commentCount'] as num).toInt()
          : 0,
      isEdited: data['isEdited'] == true,
      createdAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'authorId': authorId,
      'authorName': authorName,
      'caption': caption,
      'photoUrl': photoUrl,
      'likedBy': likedBy,
      'commentCount': commentCount,
      'isEdited': isEdited,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }
}