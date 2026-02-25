import 'package:cloud_firestore/cloud_firestore.dart';

class DmThreadModel {
  DmThreadModel({
    required this.threadId,
    required this.participants,
    required this.lastMessage,
    required this.lastSenderId,
    required this.lastMessageAt,
    required this.createdAt,
  });

  final String threadId;
  final List<String> participants;
  final String lastMessage;
  final String lastSenderId;
  final DateTime? lastMessageAt;
  final DateTime? createdAt;

  factory DmThreadModel.fromDocument(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? <String, dynamic>{};
    final participantsRaw = data['participants'] as List<dynamic>? ?? <dynamic>[];

    return DmThreadModel(
      threadId: doc.id,
      participants: participantsRaw.map((e) => e.toString()).toList(),
      lastMessage: (data['lastMessage'] ?? '').toString(),
      lastSenderId: (data['lastSenderId'] ?? '').toString(),
      lastMessageAt: (data['lastMessageAt'] as Timestamp?)?.toDate(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  String otherParticipant(String currentUserId) {
    return participants.firstWhere(
      (id) => id != currentUserId,
      orElse: () => '',
    );
  }
}
