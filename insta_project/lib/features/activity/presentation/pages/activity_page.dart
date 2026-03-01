import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../models/user_model.dart';
import '../../../../services/database_service.dart';
import '../../../../shared/widgets/network_video_player.dart';
import '../../../feed/presentation/pages/post_detail_page.dart';
import '../../../profile/presentation/pages/profile_page.dart';
import '../../../profile/presentation/pages/user_profile_page.dart';
import '../../../reels/presentation/pages/reels_page.dart';

class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  final DatabaseService _db = DatabaseService();
  final _userCache = <String, UserModel>{};

  Future<UserModel?> _getCachedUser(String userId) async {
    final normalizedUserId = userId.trim();
    if (normalizedUserId.isEmpty) return null;
    if (_userCache.containsKey(normalizedUserId)) {
      return _userCache[normalizedUserId];
    }
    final user = await _db.getUser(normalizedUserId);
    if (user != null) _userCache[normalizedUserId] = user;
    return user;
  }

  /// Basit zaman geçmişi formatlayıcı (timeago paketi olmadan)
  String _formatTimeAgo(DateTime dt) {
    return DateFormat('dd MMM yyyy • HH:mm').format(dt);
  }

  /// Bildirim tipine göre ikon döndür
  IconData _iconFor(String type) {
    switch (type) {
      case 'like':
        return CupertinoIcons.heart_fill;
      case 'follow':
        return Icons.person_add;
      case 'unfollow':
        return Icons.person_remove;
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
        return const Color(0xFFD81B3A);
      case 'follow':
        return const Color(0xFFB71C2F);
      case 'unfollow':
        return const Color(0xFF6E2B35);
      case 'comment':
        return const Color(0xFFD81B3A);
      case 'mention':
        return const Color(0xFFD81B3A);
      default:
        return const Color(0xFF8B2E3B);
    }
  }

  Widget _eventBadge(String type) {
    return Icon(
      _iconFor(type),
      color: Colors.white,
      size: 11,
    );
  }

  /// Bildirim metni
  String _textFor(Map<String, dynamic> notif) {
    final type = (notif['type'] ?? '') as String;
    switch (type) {
      case 'like':
        return 'gönderini beğendi';
      case 'follow':
        return 'seni takip etmeye başladı';
      case 'unfollow':
        return 'seni takipten çıktı';
      case 'comment':
        final text = (notif['commentText'] ?? '') as String;
        return text.isNotEmpty
            ? 'yorum yaptı: "$text"'
            : 'yorumunda senden bahsetti';
      case 'mention':
        final source = (notif['mentionSource'] ?? '').toString();
        if (source == 'caption') return 'açıklamada senden bahsetti';
        return 'bir yorumda senden bahsetti';
      default:
        return 'bildirim gönderdi';
    }
  }

  Future<void> _markReadIfNeeded({
    required String notificationId,
    required bool isRead,
  }) async {
    if (notificationId.isEmpty || isRead) return;
    await _db.markNotificationRead(notificationId);
  }

  Future<void> _confirmAndDeleteNotification(String notificationId) async {
    if (notificationId.isEmpty) return;
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Bildirimi sil'),
        content: const Text('Bu bildirimi silmek istiyor musun?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );

    if (shouldDelete != true || !mounted) return;

    try {
      await _db.deleteNotification(notificationId);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Bildirim silindi')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Bildirim silinemedi: $e')),
      );
    }
  }

  Future<void> _openSenderProfile({
    required String currentUserId,
    required String senderId,
    required String username,
    String? avatarUrl,
    required String notificationId,
    required bool isRead,
  }) async {
    if (senderId.trim().isEmpty) return;
    await _markReadIfNeeded(notificationId: notificationId, isRead: isRead);
    if (!mounted) return;

    if (senderId == currentUserId) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => Scaffold(appBar: AppBar(), body: const ProfilePage()),
        ),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => UserProfilePage(
          username: username,
          userId: senderId,
          avatarUrl: avatarUrl,
        ),
      ),
    );
  }

  Future<void> _openNotificationContent({
    required Map<String, dynamic> notif,
    required String currentUserId,
    required String notificationId,
    required bool isRead,
  }) async {
    unawaited(
      _markReadIfNeeded(notificationId: notificationId, isRead: isRead),
    );
    if (!mounted) return;

    final type = (notif['type'] ?? '') as String;
    if (type != 'like' && type != 'comment' && type != 'mention') return;

    final postId = (notif['postId'] ?? '').toString();
    if (postId.isEmpty) return;

    final post = await _db.getPostById(postId);
    if (!mounted || post == null) return;

    if (post.isVideo) {
      final playbackUrl = post.effectivePlaybackUrl.trim();
      if (playbackUrl.isNotEmpty) {
        unawaited(
          NetworkVideoPlayer.prefetch(playbackUrl).timeout(
            const Duration(milliseconds: 220),
            onTimeout: () {},
          ),
        );
      }
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ReelsPage(
            initialReels: [post],
            initialIndex: 0,
          ),
        ),
      );
      return;
    }

    final author = await _db.getUser(post.userId);
    if (!mounted) return;

    final username = (author?.username.isNotEmpty ?? false)
        ? author!.username
        : (author?.displayName.isNotEmpty ?? false)
        ? author!.displayName
        : 'user';

    final timeAgo = post.createdAt != null
        ? _formatTimeAgo(post.createdAt!)
        : 'now';

    if (post.isVideo) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ReelsPage(
            initialReels: [post],
            initialIndex: 0,
          ),
        ),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PostDetailPage(
          username: username,
          caption: post.caption,
          likeCount: post.likes,
          commentCount: post.commentCount,
          timeAgo: timeAgo,
          imagePaths: const [],
          imageUrls: <String>[
            post.isVideo
                ? post.effectivePlaybackUrl
                : post.effectiveImageFullUrl,
          ],
          mediaType: post.mediaType,
          postId: post.postId,
          currentUserId: currentUserId,
          postOwnerId: post.userId,
          posterUrl: post.effectivePosterUrl,
          isMediaReadyForPlayback: post.isReadyForPlayback,
          openCommentsOnOpen:
              type == 'comment' ||
              (type == 'mention' &&
                  (notif['mentionSource'] ?? '').toString() == 'comment'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      return const Center(child: Text('Bildirimleri görmek için giriş yapın'));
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
      return Center(child: Text('Bildirimler yüklenemedi: ${snapshot.error}'));
    }

    final notifications = snapshot.data ?? [];

    if (notifications.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.notifications_none_outlined,
              size: 64,
              color: Colors.grey,
            ),
            SizedBox(height: 12),
            Text('Henüz bildirim yok', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    return ListView.separated(
      itemCount: notifications.length,
      separatorBuilder: (context, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final notif = notifications[index];
        final senderId = (notif['senderId'] ?? '').toString().trim();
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
          future: senderId.isEmpty
              ? Future<UserModel?>.value(null)
              : _getCachedUser(senderId),
          builder: (context, userSnap) {
            final senderUser = userSnap.data;
            final isSenderActive = senderId.isNotEmpty && senderUser != null;
            final username = senderUser?.username.isNotEmpty == true
                ? '@${senderUser!.username}'
                : '@silinmis_kullanici';
            final avatarUrl = senderUser?.photoUrl.isNotEmpty == true
                ? senderUser!.photoUrl
                : null;
            final rawUsername = senderUser?.username.isNotEmpty == true
                ? senderUser!.username
                : senderUser?.displayName.isNotEmpty == true
                ? senderUser!.displayName
                : '';

            final canOpenContent =
                (notif['postId'] ?? '').toString().trim().isNotEmpty &&
                (type == 'like' || type == 'comment' || type == 'mention');
            return Container(
              color: isRead
                  ? null
                  : Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.06),
              child: ListTile(
                onTap: canOpenContent
                    ? () => _openNotificationContent(
                          notif: notif,
                          currentUserId: currentUserId,
                          notificationId: notifId,
                          isRead: isRead,
                        )
                    : null,
                onLongPress: () => _confirmAndDeleteNotification(notifId),
                leading: GestureDetector(
                  onTap: !isSenderActive
                      ? null
                      : () => _openSenderProfile(
                          currentUserId: currentUserId,
                          senderId: senderId,
                          username: rawUsername,
                          avatarUrl: avatarUrl,
                          notificationId: notifId,
                          isRead: isRead,
                        ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      CircleAvatar(
                        backgroundColor: avatarUrl == null
                            ? const Color(0xFFD81B3A)
                            : null,
                        backgroundImage: avatarUrl != null
                            ? CachedNetworkImageProvider(avatarUrl)
                            : null,
                        child: avatarUrl == null
                            ? const Icon(Icons.person, color: Colors.white)
                            : null,
                      ),
                      Positioned(
                        right: -4,
                        bottom: -4,
                        child: CircleAvatar(
                          radius: 10,
                          backgroundColor: _colorFor(type),
                          child: _eventBadge(type),
                        ),
                      ),
                    ],
                  ),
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
            );
          },
        );
      },
    );
  }
}
