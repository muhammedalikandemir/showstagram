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
    );
  }
}
