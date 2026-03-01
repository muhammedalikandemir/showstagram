import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/input_limits.dart';
import '../../../../models/dm_message_model.dart';
import '../../../../models/user_model.dart';
import '../../../../services/database_service.dart';
import '../../../../shared/widgets/user_role_badges.dart';
import '../../../feed/presentation/pages/post_detail_page.dart';
import '../../../profile/presentation/pages/user_profile_page.dart';
import '../../../reels/presentation/pages/reels_page.dart';

class DmChatPage extends StatefulWidget {
  const DmChatPage({
    super.key,
    required this.threadId,
    required this.otherUserId,
  });

  final String threadId;
  final String otherUserId;

  @override
  State<DmChatPage> createState() => _DmChatPageState();
}

class _DmChatPageState extends State<DmChatPage> {
  final DatabaseService _databaseService = DatabaseService();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId != null) {
      _databaseService.markDmAsRead(
        threadId: widget.threadId,
        currentUserId: currentUserId,
      );
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) return;

    final text = _messageController.text;
    if (text.trim().isEmpty) return;
    if (text.trim().length > InputLimits.dmMessageMax) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Mesaj en fazla ${InputLimits.dmMessageMax} karakter olabilir',
          ),
        ),
      );
      return;
    }

    _messageController.clear();
    await _databaseService.sendDmMessage(
      threadId: widget.threadId,
      senderId: currentUserId,
      text: text,
    );

    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  Widget _buildProfileShareContent({
    required DmMessageModel message,
    required bool isMine,
    required ColorScheme colorScheme,
  }) {
    final sharedUsername = (message.sharedProfileUsername ?? '').trim();
    final sharedUserId = (message.sharedProfileUserId ?? '').trim();
    final sharedPhotoUrl = (message.sharedProfilePhotoUrl ?? '').trim();
    final canOpenProfile = sharedUsername.isNotEmpty;

    return InkWell(
      onTap: canOpenProfile
          ? () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => UserProfilePage(
                    username: sharedUsername,
                    userId: sharedUserId.isNotEmpty ? sharedUserId : null,
                    avatarUrl: sharedPhotoUrl.isNotEmpty
                        ? sharedPhotoUrl
                        : null,
                  ),
                ),
              );
            }
          : null,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: sharedPhotoUrl.isEmpty
                  ? const Color(0xFF5C0002)
                  : null,
              backgroundImage: sharedPhotoUrl.isNotEmpty
                  ? NetworkImage(sharedPhotoUrl)
                  : null,
              child: sharedPhotoUrl.isEmpty
                  ? const Icon(Icons.person, size: 18, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Paylaşılan profil',
                    style: TextStyle(
                      fontSize: 11,
                      color: isMine
                          ? colorScheme.onPrimary.withValues(alpha: 0.75)
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    sharedUsername.isNotEmpty ? '@$sharedUsername' : 'Profil',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: isMine
                          ? colorScheme.onPrimary
                          : colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openSharedPost(DmMessageModel message) async {
    final postId = (message.sharedPostId ?? '').trim();
    if (postId.isEmpty) return;

    final post = await _databaseService.getPostById(postId);
    if (!mounted) return;
    if (post == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Paylaşılan post bulunamadı')),
      );
      return;
    }

    final author = await _databaseService.getUser(post.userId);
    if (!mounted) return;
    final authorUsername = (author?.username.isNotEmpty ?? false)
        ? author!.username
        : (author?.displayName.isNotEmpty ?? false)
        ? author!.displayName
        : 'user';
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;

    if (post.mediaType == 'video') {
      if (!post.isReadyForPlayback) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Video işleniyor. Birazdan izlenebilir olacak.'),
          ),
        );
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ReelsPage(initialReels: [post], initialIndex: 0),
        ),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PostDetailPage(
          username: authorUsername,
          caption: post.caption,
          likeCount: post.likes,
          commentCount: post.commentCount,
          timeAgo: post.createdAt != null
              ? DateFormat('dd MMM yyyy • HH:mm').format(post.createdAt!)
              : 'now',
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
        ),
      ),
    );
  }

  Widget _buildPostShareContent({
    required DmMessageModel message,
    required bool isMine,
    required ColorScheme colorScheme,
  }) {
    final ownerUsername = (message.sharedPostOwnerUsername ?? '').trim();
    final mediaType = (message.sharedPostMediaType ?? '').trim();
    final mediaUrl = (message.sharedPostMediaUrl ?? '').trim();
    final thumbUrl = (message.sharedPostThumbnailUrl ?? '').trim();
    final previewUrl = mediaType == 'video'
        ? (thumbUrl.isNotEmpty ? thumbUrl : mediaUrl)
        : mediaUrl;
    final caption = (message.sharedPostCaption ?? '').trim();

    return InkWell(
      onTap: () => _openSharedPost(message),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 56,
                height: 56,
                child: previewUrl.isNotEmpty
                    ? Image.network(previewUrl, fit: BoxFit.cover)
                    : Container(
                        color: colorScheme.surfaceContainerHighest,
                        alignment: Alignment.center,
                        child: Icon(
                          mediaType == 'video'
                              ? Icons.play_circle_outline_rounded
                              : Icons.image_outlined,
                          size: 20,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    mediaType == 'video'
                        ? 'Paylaşılan video'
                        : 'Paylaşılan post',
                    style: TextStyle(
                      fontSize: 11,
                      color: isMine
                          ? colorScheme.onPrimary.withValues(alpha: 0.75)
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    ownerUsername.isNotEmpty ? '@$ownerUsername' : 'Post',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: isMine
                          ? colorScheme.onPrimary
                          : colorScheme.onSurface,
                    ),
                  ),
                  if (caption.isNotEmpty)
                    Text(
                      caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isMine
                            ? colorScheme.onPrimary.withValues(alpha: 0.85)
                            : colorScheme.onSurface,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final scaffoldBg = isDark ? Colors.black : Colors.white;
    final appBarBg = isDark ? const Color(0xFF0F0F0F) : Colors.white;
    final chatTop = isDark ? Colors.black : const Color(0xFFFFFFFF);
    final chatBottom = isDark
        ? const Color(0xFF0A0A0A)
        : const Color(0xFFF5F6FA);
    final incomingBubble = isDark
        ? const Color(0xFF1A1A1A)
        : const Color(0xFFF1F3F8);
    final incomingText = isDark
        ? const Color(0xFFE9ECF2)
        : const Color(0xFF1A1C20);
    final inputBg = isDark ? const Color(0xFF0F0F0F) : const Color(0xFFFFFFFF);
    final inputBorder = isDark
        ? const Color(0xFF5C0002).withValues(alpha: 0.28)
        : const Color(0xFF5C0002).withValues(alpha: 0.32);

    if (currentUserId == null) {
      return const Scaffold(
        body: Center(child: Text('Mesajlaşmak için giriş yapmalısın')),
      );
    }

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: appBarBg,
        elevation: 0,
        titleSpacing: 0,
        title: StreamBuilder<UserModel?>(
          stream: _databaseService.getUserStream(widget.otherUserId),
          builder: (context, snapshot) {
            final user = snapshot.data;
            final username = (user?.username.isNotEmpty ?? false)
                ? user!.username
                : 'Mesaj';
            final avatarUrl = (user?.photoUrl.isNotEmpty ?? false)
                ? user!.photoUrl
                : null;
            final isOnline = user?.isOnline ?? false;

            return Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => UserProfilePage(
                          username: username,
                          userId: widget.otherUserId,
                          avatarUrl: avatarUrl,
                          returnToExistingDm: true,
                          existingDmThreadId: widget.threadId,
                        ),
                      ),
                    );
                  },
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: avatarUrl == null
                            ? const Color(0xFF5C0002)
                            : null,
                        backgroundImage: avatarUrl != null
                            ? NetworkImage(avatarUrl)
                            : null,
                        child: avatarUrl == null
                            ? const Icon(
                                Icons.person,
                                size: 16,
                                color: Colors.white,
                              )
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                username,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 4),
                              UserRoleBadges(user: user, iconSize: 14),
                            ],
                          ),
                          Text(
                            isOnline ? 'Aktif' : 'Aktif değil',
                            style: TextStyle(
                              fontSize: 12,
                              color: isOnline
                                  ? const Color(0xFF5C0002)
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [chatTop, chatBottom],
                ),
              ),
              child: StreamBuilder<List<DmMessageModel>>(
                stream: _databaseService.getDmMessages(widget.threadId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final messages = snapshot.data ?? <DmMessageModel>[];
                  if (messages.isEmpty) {
                    return const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.mark_chat_unread_outlined, size: 42),
                          SizedBox(height: 10),
                          Text('Henüz mesaj yok. İlk mesajı gönder.'),
                        ],
                      ),
                    );
                  }

                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (_scrollController.hasClients) {
                      _scrollController.jumpTo(
                        _scrollController.position.maxScrollExtent,
                      );
                    }
                  });

                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final message = messages[index];
                      final isMine = message.senderId == currentUserId;
                      final timeLabel = message.createdAt != null
                          ? DateFormat('HH:mm').format(message.createdAt!)
                          : '';

                      return Align(
                        alignment: isMine
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          constraints: const BoxConstraints(maxWidth: 290),
                          decoration: BoxDecoration(
                            color: isMine
                                ? const Color(0xFF5C0002)
                                : incomingBubble,
                            border: Border.all(
                              color: isMine
                                  ? const Color(
                                      0xFFFF4A66,
                                    ).withValues(alpha: 0.45)
                                  : (isDark
                                        ? Colors.white.withValues(alpha: 0.10)
                                        : Colors.black.withValues(alpha: 0.10)),
                            ),
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(16),
                              topRight: const Radius.circular(16),
                              bottomLeft: Radius.circular(isMine ? 16 : 4),
                              bottomRight: Radius.circular(isMine ? 4 : 16),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.06),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (message.type == 'profile')
                                _buildProfileShareContent(
                                  message: message,
                                  isMine: isMine,
                                  colorScheme: colorScheme,
                                )
                              else if (message.type == 'post')
                                _buildPostShareContent(
                                  message: message,
                                  isMine: isMine,
                                  colorScheme: colorScheme,
                                )
                              else
                                Text(
                                  message.text,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: isMine
                                        ? colorScheme.onPrimary
                                        : incomingText,
                                  ),
                                ),
                              if (timeLabel.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    timeLabel,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: isMine
                                          ? colorScheme.onPrimary.withValues(
                                              alpha: 0.7,
                                            )
                                          : (isDark
                                                ? Colors.white.withValues(
                                                    alpha: 0.55,
                                                  )
                                                : colorScheme.onSurfaceVariant),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: inputBg,
                        border: Border.all(color: inputBorder),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: TextField(
                        controller: _messageController,
                        maxLength: InputLimits.dmMessageMax,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendMessage(),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurface,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Mesaj yaz...',
                          hintStyle: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          counterText: '',
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: _sendMessage,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF5C0002),
                      foregroundColor: Colors.white,
                      shape: const CircleBorder(),
                      padding: const EdgeInsets.all(12),
                    ),
                    child: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
