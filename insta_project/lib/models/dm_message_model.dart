import 'package:cloud_firestore/cloud_firestore.dart';

class DmMessageModel {
  DmMessageModel({
    required this.messageId,
    required this.senderId,
    required this.text,
    required this.type,
    required this.createdAt,
    required this.readBy,
    this.sharedProfileUserId,
    this.sharedProfileUsername,
    this.sharedProfilePhotoUrl,
    this.sharedPostId,
    this.sharedPostOwnerId,
    this.sharedPostOwnerUsername,
    this.sharedPostMediaType,
    this.sharedPostMediaUrl,
    this.sharedPostThumbnailUrl,
    this.sharedPostCaption,
  });

  final String messageId;
  final String senderId;
  final String text;
  final String type;
  final DateTime? createdAt;
  final List<String> readBy;
  final String? sharedProfileUserId;
  final String? sharedProfileUsername;
  final String? sharedProfilePhotoUrl;
  final String? sharedPostId;
  final String? sharedPostOwnerId;
  final String? sharedPostOwnerUsername;
  final String? sharedPostMediaType;
  final String? sharedPostMediaUrl;
  final String? sharedPostThumbnailUrl;
  final String? sharedPostCaption;

  factory DmMessageModel.fromDocument(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? <String, dynamic>{};
    final readByRaw = data['readBy'] as List<dynamic>? ?? <dynamic>[];

    return DmMessageModel(
      messageId: doc.id,
      senderId: (data['senderId'] ?? '').toString(),
      text: (data['text'] ?? '').toString(),
      type: (data['type'] ?? 'text').toString(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      readBy: readByRaw.map((e) => e.toString()).toList(),
      sharedProfileUserId: (data['sharedProfileUserId'] ?? '').toString().isEmpty
          ? null
          : (data['sharedProfileUserId'] ?? '').toString(),
      sharedProfileUsername:
          (data['sharedProfileUsername'] ?? '').toString().isEmpty
              ? null
              : (data['sharedProfileUsername'] ?? '').toString(),
      sharedProfilePhotoUrl:
          (data['sharedProfilePhotoUrl'] ?? '').toString().isEmpty
              ? null
              : (data['sharedProfilePhotoUrl'] ?? '').toString(),
      sharedPostId: (data['sharedPostId'] ?? '').toString().isEmpty
          ? null
          : (data['sharedPostId'] ?? '').toString(),
      sharedPostOwnerId: (data['sharedPostOwnerId'] ?? '').toString().isEmpty
          ? null
          : (data['sharedPostOwnerId'] ?? '').toString(),
      sharedPostOwnerUsername:
          (data['sharedPostOwnerUsername'] ?? '').toString().isEmpty
              ? null
              : (data['sharedPostOwnerUsername'] ?? '').toString(),
      sharedPostMediaType:
          (data['sharedPostMediaType'] ?? '').toString().isEmpty
              ? null
              : (data['sharedPostMediaType'] ?? '').toString(),
      sharedPostMediaUrl: (data['sharedPostMediaUrl'] ?? '').toString().isEmpty
          ? null
          : (data['sharedPostMediaUrl'] ?? '').toString(),
      sharedPostThumbnailUrl:
          (data['sharedPostThumbnailUrl'] ?? '').toString().isEmpty
              ? null
              : (data['sharedPostThumbnailUrl'] ?? '').toString(),
      sharedPostCaption: (data['sharedPostCaption'] ?? '').toString().isEmpty
          ? null
          : (data['sharedPostCaption'] ?? '').toString(),
    );
  }
}
