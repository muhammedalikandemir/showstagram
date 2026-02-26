import 'package:cloud_firestore/cloud_firestore.dart';

/// Post veri modeli
class PostModel {
  final String postId;
  final String userId;
  final String imageUrl;
  final String mediaType; // 'image' veya 'video'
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
    
    return PostModel(
      postId: data['postId'] ?? doc.id,
      userId: data['userId'] ?? '',
      imageUrl: data['imageUrl'] ?? '',
      mediaType: data['mediaType'] ?? 'image',
      caption: data['caption'] ?? '',
      likes: data['likes'] ?? 0,
      commentCount: data['commentCount'] ?? 0,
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
    return PostModel(
      postId: json['postId'] ?? '',
      userId: json['userId'] ?? '',
      imageUrl: json['imageUrl'] ?? '',
      mediaType: json['mediaType'] ?? 'image',
      caption: json['caption'] ?? '',
      likes: json['likes'] ?? 0,
      commentCount: json['commentCount'] ?? 0,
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
