import 'package:cloud_firestore/cloud_firestore.dart';

/// Post veri modeli
class PostModel {
  final String postId;
  final String userId;
  final String imageUrl;
  final String mediaType; // 'image' veya 'video'
  final String thumbnailUrl;
  final String authorUsername;
  final String authorPhotoUrl;
  final String caption;
  final int likes;
  final int commentCount;
  final List<String> taggedUserIds;
  final List<String> hashtags;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  PostModel({
    required this.postId,
    required this.userId,
    required this.imageUrl,
    required this.mediaType,
    this.thumbnailUrl = '',
    this.authorUsername = '',
    this.authorPhotoUrl = '',
    this.caption = '',
    this.likes = 0,
    this.commentCount = 0,
    this.taggedUserIds = const [],
    this.hashtags = const [],
    this.createdAt,
    this.updatedAt,
  });

  /// Firestore document'ten PostModel oluştur
  factory PostModel.fromDocument(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final rawLikes = data['likes'];
    final rawCommentCount = data['commentCount'];
    final likes = rawLikes is int ? rawLikes : 0;
    final commentCount = rawCommentCount is int ? rawCommentCount : 0;
    
    return PostModel(
      postId: data['postId'] ?? doc.id,
      userId: data['userId'] ?? '',
      imageUrl: data['imageUrl'] ?? '',
      mediaType: data['mediaType'] ?? 'image',
      thumbnailUrl: data['thumbnailUrl'] ?? '',
      authorUsername: data['authorUsername'] ?? '',
      authorPhotoUrl: data['authorPhotoUrl'] ?? '',
      caption: data['caption'] ?? '',
      likes: likes < 0 ? 0 : likes,
      commentCount: commentCount < 0 ? 0 : commentCount,
      taggedUserIds: (data['taggedUserIds'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(),
      hashtags: (data['hashtags'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  /// JSON'dan PostModel oluştur
  factory PostModel.fromJson(Map<String, dynamic> json) {
    final rawLikes = json['likes'];
    final rawCommentCount = json['commentCount'];
    final likes = rawLikes is int ? rawLikes : 0;
    final commentCount = rawCommentCount is int ? rawCommentCount : 0;

    return PostModel(
      postId: json['postId'] ?? '',
      userId: json['userId'] ?? '',
      imageUrl: json['imageUrl'] ?? '',
      mediaType: json['mediaType'] ?? 'image',
      thumbnailUrl: json['thumbnailUrl'] ?? '',
      authorUsername: json['authorUsername'] ?? '',
      authorPhotoUrl: json['authorPhotoUrl'] ?? '',
      caption: json['caption'] ?? '',
      likes: likes < 0 ? 0 : likes,
      commentCount: commentCount < 0 ? 0 : commentCount,
      taggedUserIds: (json['taggedUserIds'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(),
      hashtags: (json['hashtags'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(),
      createdAt: json['createdAt'] != null 
          ? DateTime.parse(json['createdAt'])
          : null,
      updatedAt: json['updatedAt'] != null 
          ? DateTime.parse(json['updatedAt'])
          : null,
    );
  }

  /// PostModel'i Map'e çevir
  Map<String, dynamic> toJson() {
    return {
      'postId': postId,
      'userId': userId,
      'imageUrl': imageUrl,
      'mediaType': mediaType,
      'thumbnailUrl': thumbnailUrl,
      'authorUsername': authorUsername,
      'authorPhotoUrl': authorPhotoUrl,
      'caption': caption,
      'likes': likes,
      'commentCount': commentCount,
      'taggedUserIds': taggedUserIds,
      'hashtags': hashtags,
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  /// Firestore'a kaydetmek için Map oluştur
  Map<String, dynamic> toFirestore() {
    return {
      'postId': postId,
      'userId': userId,
      'imageUrl': imageUrl,
      'mediaType': mediaType,
      'thumbnailUrl': thumbnailUrl,
      'authorUsername': authorUsername,
      'authorPhotoUrl': authorPhotoUrl,
      'caption': caption,
      'likes': likes,
      'commentCount': commentCount,
      'taggedUserIds': taggedUserIds,
      'hashtags': hashtags,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// PostModel kopyası oluştur
  PostModel copyWith({
    String? postId,
    String? userId,
    String? imageUrl,
    String? mediaType,
    String? thumbnailUrl,
    String? authorUsername,
    String? authorPhotoUrl,
    String? caption,
    int? likes,
    int? commentCount,
    List<String>? taggedUserIds,
    List<String>? hashtags,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PostModel(
      postId: postId ?? this.postId,
      userId: userId ?? this.userId,
      imageUrl: imageUrl ?? this.imageUrl,
      mediaType: mediaType ?? this.mediaType,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      authorUsername: authorUsername ?? this.authorUsername,
      authorPhotoUrl: authorPhotoUrl ?? this.authorPhotoUrl,
      caption: caption ?? this.caption,
      likes: likes ?? this.likes,
      commentCount: commentCount ?? this.commentCount,
      taggedUserIds: taggedUserIds ?? this.taggedUserIds,
      hashtags: hashtags ?? this.hashtags,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Video mu kontrol et
  bool get isVideo => mediaType == 'video';

  /// Image mı kontrol et
  bool get isImage => mediaType == 'image';

  @override
  String toString() {
    return 'PostModel(postId: $postId, userId: $userId, mediaType: $mediaType)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PostModel && other.postId == postId;
  }

  @override
  int get hashCode => postId.hashCode;
}
