import 'package:cloud_firestore/cloud_firestore.dart';

class DmThreadModel {
  DmThreadModel({
    required this.threadId,
    required this.participants,
    required this.lastMessage,
    required this.lastSenderId,
    required this.unreadCount,
    required this.lastMessageAt,
    required this.createdAt,
    required this.deletedFor,
  });

  final String threadId;
  final List<String> participants;
  final String lastMessage;
  final String lastSenderId;
  final Map<String, int> unreadCount;
  final DateTime? lastMessageAt;
  final DateTime? createdAt;
  final Map<String, bool> deletedFor;

  factory DmThreadModel.fromDocument(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? <String, dynamic>{};
    final participantsRaw = data['participants'] as List<dynamic>? ?? <dynamic>[];
    final deletedForRaw =
        data['deletedFor'] as Map<String, dynamic>? ?? <String, dynamic>{};
    final unreadRaw = data['unreadCount'] as Map<String, dynamic>? ?? <String, dynamic>{};

    return DmThreadModel(
      threadId: doc.id,
      participants: participantsRaw.map((e) => e.toString()).toList(),
      lastMessage: (data['lastMessage'] ?? '').toString(),
      lastSenderId: (data['lastSenderId'] ?? '').toString(),
      unreadCount: unreadRaw.map(
        (key, value) => MapEntry(key, (value is int) ? value : int.tryParse('$value') ?? 0),
      ),
      lastMessageAt: (data['lastMessageAt'] as Timestamp?)?.toDate(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      deletedFor: deletedForRaw.map(
        (key, value) => MapEntry(key, value == true),
      ),
    );
  }

  String otherParticipant(String currentUserId) {
    return participants.firstWhere(
      (id) => id != currentUserId,
      orElse: () => '',
    );
  }

  bool isDeletedFor(String userId) => deletedFor[userId] == true;

  int unreadFor(String userId) => unreadCount[userId] ?? 0;
}
