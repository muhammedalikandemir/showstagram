import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../models/user_model.dart';
import '../../../../services/database_service.dart';

class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  final DatabaseService _db = DatabaseService();
  final _userCache = <String, UserModel>{};

  Future<UserModel?> _getCachedUser(String userId) async {
    if (_userCache.containsKey(userId)) return _userCache[userId];
    final user = await _db.getUser(userId);
    if (user != null) _userCache[userId] = user;
    return user;
  }

  /// Basit zaman geçmişi formatlayıcı (timeago paketi olmadan)
  String _formatTimeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return '${diff.inSeconds}s önce';
    if (diff.inMinutes < 60) return '${diff.inMinutes}d önce';
    if (diff.inHours < 24) return '${diff.inHours}sa önce';
    if (diff.inDays < 7) return '${diff.inDays}g önce';
    if (diff.inDays < 30) return '${(diff.inDays / 7).floor()}hf önce';
    if (diff.inDays < 365) return '${(diff.inDays / 30).floor()}ay önce';
    return '${(diff.inDays / 365).floor()}y önce';
  }

  /// Bildirim tipine göre ikon döndür
  IconData _iconFor(String type) {
    switch (type) {
      case 'like':
        return Icons.favorite;
      case 'follow':
        return Icons.person_add;
      case 'comment':
        return Icons.chat_bubble;
      case 'mention':
        return Icons.alternate_email;
      default:
        return Icons.notifications;
    }
  }

  /// Bildirim tipine göre renk döndür
  Color _colorFor(String type) {
    switch (type) {
      case 'like':
        return Colors.redAccent;
      case 'follow':
        return Colors.blueAccent;
      case 'comment':
        return Colors.green;
      case 'mention':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  /// Bildirim metni
  String _textFor(Map<String, dynamic> notif) {
    final type = (notif['type'] ?? '') as String;
    switch (type) {
      case 'like':
        return 'gönderini beğendi';
      case 'follow':
        return 'seni takip etmeye başladı';
      case 'comment':
        final text = (notif['commentText'] ?? '') as String;
        return text.isNotEmpty ? 'yorum yaptı: "$text"' : 'yorumunda senden bahsetti';
      case 'mention':
        return 'bir yorumda senden bahsetti';
      default:
        return 'bildirim gönderdi';
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      return const Center(
        child: Text('Bildirimleri görmek için giriş yapın'),
      );
    }

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _db.getNotifications(currentUser.uid),
      builder: (context, snapshot) {
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Bildirimler',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            actions: [
              if ((snapshot.data ?? []).any((n) => n['isRead'] == false))
                TextButton(
                  onPressed: () async {
                    await _db.markAllNotificationsRead(currentUser.uid);
                  },
                  child: const Text('Tümünü Okundu Say'),
                ),
            ],
          ),
          body: _buildBody(snapshot, currentUser.uid),
        );
      },
    );
  }

  Widget _buildBody(
    AsyncSnapshot<List<Map<String, dynamic>>> snapshot,
    String currentUserId,
  ) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Center(child: CircularProgressIndicator());
    }

    if (snapshot.hasError) {
      return Center(
        child: Text('Bildirimler yüklenemedi: ${snapshot.error}'),
      );
    }

    final notifications = snapshot.data ?? [];

    if (notifications.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.notifications_none_outlined, size: 64, color: Colors.grey),
            SizedBox(height: 12),
            Text(
              'Henüz bildirim yok',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      itemCount: notifications.length,
      separatorBuilder: (context, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final notif = notifications[index];
        final senderId = (notif['senderId'] ?? '') as String;
        final isRead = (notif['isRead'] ?? true) as bool;
        final type = (notif['type'] ?? '') as String;
        final notifId = (notif['id'] ?? '') as String;

        // createdAt zaman
        String timeAgoStr = '';
        final createdAt = notif['createdAt'];
        if (createdAt != null) {
          try {
            final ts = createdAt as dynamic;
            final dt = ts.toDate() as DateTime;
            timeAgoStr = _formatTimeAgo(dt);
          } catch (_) {}
        }

        return FutureBuilder<UserModel?>(
          future: _getCachedUser(senderId),
          builder: (context, userSnap) {
            final senderUser = userSnap.data;
            final username = senderUser?.username.isNotEmpty == true
                ? '@${senderUser!.username}'
                : '@kullanıcı';
            final avatarUrl =
                senderUser?.photoUrl.isNotEmpty == true ? senderUser!.photoUrl : null;

            return InkWell(
              onTap: () async {
                if (notifId.isNotEmpty && !isRead) {
                  await _db.markNotificationRead(notifId);
                }
                // TODO: postId varsa PostDetailPage'e git
              },
              child: Container(
                color: isRead ? null : Theme.of(context).colorScheme.primary.withValues(alpha: 0.06),
                child: ListTile(
                  leading: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      CircleAvatar(
                        backgroundImage: avatarUrl != null
                            ? CachedNetworkImageProvider(avatarUrl)
                            : null,
                        child: avatarUrl == null
                            ? const Icon(Icons.person)
                            : null,
                      ),
                      Positioned(
                        right: -4,
                        bottom: -4,
                        child: CircleAvatar(
                          radius: 10,
                          backgroundColor: _colorFor(type),
                          child: Icon(
                            _iconFor(type),
                            color: Colors.white,
                            size: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                  title: RichText(
                    text: TextSpan(
                      style: Theme.of(context).textTheme.bodyMedium,
                      children: [
                        TextSpan(
                          text: '$username ',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        TextSpan(text: _textFor(notif)),
                      ],
                    ),
                  ),
                  subtitle: timeAgoStr.isNotEmpty ? Text(timeAgoStr) : null,
                  trailing: !isRead
                      ? const CircleAvatar(
                          radius: 5,
                          backgroundColor: Colors.blueAccent,
                        )
                      : null,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

