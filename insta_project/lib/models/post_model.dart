import 'package:cloud_firestore/cloud_firestore.dart';

/// Post veri modeli
class PostModel {
  final String postId;
  final String userId;
  final String imageUrl;
  final String imageFullUrl;
  final String imageThumbUrl;
  final String mediaType; // 'image' veya 'video'
  final String thumbnailUrl;
  final String posterUrl;
  final String processingStatus; // processing | ready | failed
  final String playbackType; // none | hls | mp4
  final String playbackUrl;
  final Map<String, String> variants; // 360p/480p/720p -> URL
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
    this.imageFullUrl = '',
    this.imageThumbUrl = '',
    required this.mediaType,
    this.thumbnailUrl = '',
    this.posterUrl = '',
    this.processingStatus = 'ready',
    this.playbackType = 'none',
    this.playbackUrl = '',
    this.variants = const <String, String>{},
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
    final rawPostId = (data['postId'] ?? '').toString().trim();
    final rawLikes = data['likes'];
    final rawCommentCount = data['commentCount'];
    final likes = rawLikes is int ? rawLikes : 0;
    final commentCount = rawCommentCount is int ? rawCommentCount : 0;
    
    final mediaType = (data['mediaType'] ?? 'image').toString();
    final imageUrl = (data['imageUrl'] ?? '').toString();
    final imageFullUrl = (data['imageFullUrl'] ?? '').toString();
    final imageThumbUrl = (data['imageThumbUrl'] ?? '').toString();
    final thumbnailUrl = (data['thumbnailUrl'] ?? '').toString();
    final posterUrlRaw = (data['posterUrl'] ?? '').toString();
    final playbackRaw = data['playback'] as Map<String, dynamic>? ?? const {};
    final playbackType = (playbackRaw['type'] ?? 'none').toString().trim();
    final playbackUrl = (playbackRaw['url'] ?? '').toString().trim();
    final variantsRaw = data['variants'] as Map<String, dynamic>? ?? const {};
    final processingStatusRaw = (data['processingStatus'] ?? '').toString().trim();
    final processingStatus = processingStatusRaw.isNotEmpty
        ? processingStatusRaw
        : mediaType == 'video'
            ? 'ready'
            : 'ready';

    return PostModel(
      postId: rawPostId.isNotEmpty ? rawPostId : doc.id,
      userId: data['userId'] ?? '',
      imageUrl: imageUrl,
      imageFullUrl: imageFullUrl,
      imageThumbUrl: imageThumbUrl,
      mediaType: mediaType,
      thumbnailUrl: thumbnailUrl,
      posterUrl: posterUrlRaw.isNotEmpty ? posterUrlRaw : thumbnailUrl,
      processingStatus: processingStatus,
      playbackType: playbackType,
      playbackUrl: playbackUrl,
      variants: variantsRaw.map(
        (key, value) => MapEntry(key, value.toString()),
      ),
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

    final mediaType = (json['mediaType'] ?? 'image').toString();
    final imageUrl = (json['imageUrl'] ?? '').toString();
    final imageFullUrl = (json['imageFullUrl'] ?? '').toString();
    final imageThumbUrl = (json['imageThumbUrl'] ?? '').toString();
    final thumbnailUrl = (json['thumbnailUrl'] ?? '').toString();
    final posterUrlRaw = (json['posterUrl'] ?? '').toString();
    final playbackRaw = json['playback'] as Map<String, dynamic>? ?? const {};
    final playbackType = (playbackRaw['type'] ?? 'none').toString().trim();
    final playbackUrl = (playbackRaw['url'] ?? '').toString().trim();
    final variantsRaw = json['variants'] as Map<String, dynamic>? ?? const {};
    final processingStatusRaw = (json['processingStatus'] ?? '').toString().trim();
    final processingStatus = processingStatusRaw.isNotEmpty
        ? processingStatusRaw
        : mediaType == 'video'
            ? 'ready'
            : 'ready';

    return PostModel(
      postId: json['postId'] ?? '',
      userId: json['userId'] ?? '',
      imageUrl: imageUrl,
      imageFullUrl: imageFullUrl,
      imageThumbUrl: imageThumbUrl,
      mediaType: mediaType,
      thumbnailUrl: thumbnailUrl,
      posterUrl: posterUrlRaw.isNotEmpty ? posterUrlRaw : thumbnailUrl,
      processingStatus: processingStatus,
      playbackType: playbackType,
      playbackUrl: playbackUrl,
      variants: variantsRaw.map(
        (key, value) => MapEntry(key, value.toString()),
      ),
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
      'imageFullUrl': imageFullUrl,
      'imageThumbUrl': imageThumbUrl,
      'mediaType': mediaType,
      'thumbnailUrl': thumbnailUrl,
      'posterUrl': posterUrl,
      'processingStatus': processingStatus,
      'playback': {
        'type': playbackType,
        'url': playbackUrl,
      },
      'variants': variants,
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
      'imageFullUrl': imageFullUrl,
      'imageThumbUrl': imageThumbUrl,
      'mediaType': mediaType,
      'thumbnailUrl': thumbnailUrl,
      'posterUrl': posterUrl,
      'processingStatus': processingStatus,
      'playback': {
        'type': playbackType,
        'url': playbackUrl,
      },
      'variants': variants,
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
    String? imageFullUrl,
    String? imageThumbUrl,
    String? mediaType,
    String? thumbnailUrl,
    String? posterUrl,
    String? processingStatus,
    String? playbackType,
    String? playbackUrl,
    Map<String, String>? variants,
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
      imageFullUrl: imageFullUrl ?? this.imageFullUrl,
      imageThumbUrl: imageThumbUrl ?? this.imageThumbUrl,
      mediaType: mediaType ?? this.mediaType,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      posterUrl: posterUrl ?? this.posterUrl,
      processingStatus: processingStatus ?? this.processingStatus,
      playbackType: playbackType ?? this.playbackType,
      playbackUrl: playbackUrl ?? this.playbackUrl,
      variants: variants ?? this.variants,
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

  bool get isReadyForPlayback => !isVideo || processingStatus == 'ready';

  String get effectivePosterUrl =>
      posterUrl.trim().isNotEmpty ? posterUrl.trim() : thumbnailUrl.trim();

  String get effectivePlaybackUrl {
    if (playbackUrl.trim().isNotEmpty) return playbackUrl.trim();
    return imageUrl.trim();
  }

  String get effectiveImageFullUrl {
    if (imageFullUrl.trim().isNotEmpty) return imageFullUrl.trim();
    return imageUrl.trim();
  }

  String get effectiveImageThumbUrl {
    if (imageThumbUrl.trim().isNotEmpty) return imageThumbUrl.trim();
    if (imageFullUrl.trim().isNotEmpty) return imageFullUrl.trim();
    return imageUrl.trim();
  }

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
