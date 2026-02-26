import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../models/post_model.dart';
import '../../../../models/user_model.dart';
import '../../../../services/database_service.dart';
import '../../../../shared/widgets/network_video_player.dart';
import '../../../feed/presentation/widgets/comments_bottom_sheet.dart';
import '../../../feed/presentation/widgets/mention_text.dart';
import '../../../profile/presentation/pages/user_profile_page.dart';

class ReelsPage extends StatefulWidget {
  const ReelsPage({
    super.key,
    this.initialReels,
    this.initialIndex = 0,
    this.openedFromUserProfile = false,
    this.sourceProfileUserId,
  });

  final List<PostModel>? initialReels;
  final int initialIndex;
  final bool openedFromUserProfile;
  final String? sourceProfileUserId;

  @override
  State<ReelsPage> createState() => _ReelsPageState();
}

class _ReelsPageState extends State<ReelsPage> {
  late final PageController _pageController;
  bool _isMuted = false;

  // Pagination state
  List<PostModel> _reels = [];
  bool _loading = false;
  bool _hasMore = true;

  static final DatabaseService _databaseService = DatabaseService();

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: widget.initialIndex);
    if (widget.initialReels != null) {
      _reels = List.from(widget.initialReels!);
    } else {
      _loadReels();
    }
  }

  Future<void> _loadReels() async {
    if (_loading || !_hasMore) return;
    setState(() => _loading = true);
    try {
      final posts = await _databaseService.getReelPosts(limit: 10);
      if (!mounted) return;
      setState(() {
        final existingIds = _reels.map((p) => p.postId).toSet();
        for (final p in posts) {
          if (!existingIds.contains(p.postId)) _reels.add(p);
        }
        _hasMore = posts.length >= 10;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: widget.initialReels != null
            ? _buildReelsView(_reels)
            : _reels.isEmpty && _loading
                ? const Center(child: CircularProgressIndicator())
                : _buildReelsView(_reels),
      ),
    );
  }

  Widget _buildReelsView(List<PostModel> reels) {
    if (reels.isEmpty) {
      return const Center(
        child: Text(
          'Henüz video post yok',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),
      );
    }

    return PageView.builder(
      controller: _pageController,
      scrollDirection: Axis.vertical,
      itemCount: reels.length + (_loading ? 1 : 0),
      onPageChanged: (index) {
        // Sona yaklaşınca yeni reels yükle
        if (index >= reels.length - 2 && _hasMore && !_loading) {
          _loadReels();
        }
      },
      itemBuilder: (context, index) {
        if (index >= reels.length) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        }
        final reel = reels[index];
        final currentUserId = FirebaseAuth.instance.currentUser?.uid;
        return Stack(
          fit: StackFit.expand,
          children: [
            NetworkVideoPlayer(
              videoUrl: reel.imageUrl,
              autoPlay: true,
              looping: true,
              fit: BoxFit.contain,
              muted: _isMuted,
              tapBehavior: NetworkVideoTapBehavior.toggleMute,
              showMuteBadge: true,
              onMuteChanged: (value) {
                if (!mounted) return;
                setState(() => _isMuted = value);
              },
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: FutureBuilder<UserModel?>(
                future: _databaseService.getUser(reel.userId),
                builder: (context, userSnapshot) {
                  final username = userSnapshot.data?.username.isNotEmpty == true
                      ? userSnapshot.data!.username
                      : 'user';
                  return Container(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.70),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(24),
                                onTap: () {
                                  _openReelOwnerProfile(
                                    userId: reel.userId,
                                    username: username,
                                    avatarUrl: userSnapshot.data?.photoUrl,
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4,
                                    horizontal: 2,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      CircleAvatar(
                                        radius: 14,
                                        backgroundImage:
                                            (userSnapshot.data?.photoUrl.isNotEmpty ??
                                                    false)
                                                ? NetworkImage(
                                                    userSnapshot.data!.photoUrl,
                                                  )
                                                : null,
                                        child: (userSnapshot.data?.photoUrl
                                                        .isNotEmpty ??
                                                    false)
                                            ? null
                                            : const Icon(
                                                Icons.person,
                                                size: 16,
                                              ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '@$username',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (reel.caption.trim().isNotEmpty) ...[
                                const SizedBox(height: 6),
                                MentionText(
                                  text: reel.caption,
                                  currentUserId: currentUserId,
                                  sourcePostId: reel.postId,
                                  style: const TextStyle(color: Colors.white),
                                  mentionStyle: const TextStyle(
                                    color: Color(0xFF90CAF9),
                                    fontWeight: FontWeight.w700,
                                  ),
                                  hashtagStyle: const TextStyle(
                                    color: Color(0xFFFFE082),
                                    fontWeight: FontWeight.w700,
                                  ),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (currentUserId != null)
                              StreamBuilder<bool>(
                                stream: _databaseService.isPostLiked(
                                  reel.postId,
                                  currentUserId,
                                ),
                                builder: (context, likedSnapshot) {
                                  final isLiked = likedSnapshot.data ?? false;
                                  return IconButton(
                                    onPressed: () async {
                                      final messenger = ScaffoldMessenger.of(context);
                                      try {
                                        if (isLiked) {
                                          await _databaseService.unlikePost(
                                            reel.postId,
                                            currentUserId,
                                          );
                                        } else {
                                          await _databaseService.likePost(
                                            reel.postId,
                                            currentUserId,
                                          );
                                        }
                                      } catch (e) {
                                        if (!mounted) return;
                                        messenger.showSnackBar(
                                          SnackBar(content: Text(e.toString())),
                                        );
                                      }
                                    },
                                    icon: Icon(
                                      isLiked
                                          ? Icons.favorite
                                          : Icons.favorite_border,
                                      color: isLiked ? Colors.redAccent : Colors.white,
                                    ),
                                  );
                                },
                              )
                            else
                              const Icon(Icons.favorite_border, color: Colors.white),
                            StreamBuilder<int>(
                              stream: _databaseService.getPostLikeCount(reel.postId),
                              builder: (context, likeSnapshot) {
                                final likeCount = likeSnapshot.data ?? reel.likes;
                                return Text(
                                  '$likeCount',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 8),
                            IconButton(
                              onPressed: currentUserId == null
                                  ? null
                                  : () async {
                                      await showModalBottomSheet<void>(
                                        context: context,
                                        isScrollControlled: true,
                                        builder: (_) => SizedBox(
                                          height:
                                              MediaQuery.of(context).size.height * 0.78,
                                          child: CommentsBottomSheet(
                                            postId: reel.postId,
                                            currentUserId: currentUserId,
                                            initialCount: reel.commentCount,
                                          ),
                                        ),
                                      );
                                    },
                              icon: const Icon(
                                Icons.chat_bubble_outline,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              '${reel.commentCount}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            IconButton(
                              onPressed: () => setState(() => _isMuted = !_isMuted),
                              icon: Icon(
                                _isMuted ? Icons.volume_off : Icons.volume_up,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Positioned(
              right: 16,
              top: 16,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: 1,
                  duration: const Duration(milliseconds: 150),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black45,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _isMuted ? Icons.volume_off : Icons.volume_up,
                          color: Colors.white,
                          size: 16,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _isMuted ? 'Sessiz' : 'Ses Açık',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _openReelOwnerProfile({
    required String userId,
    required String username,
    String? avatarUrl,
  }) {
    if (widget.openedFromUserProfile &&
        widget.sourceProfileUserId != null &&
        widget.sourceProfileUserId == userId) {
      Navigator.of(context).maybePop();
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => UserProfilePage(
          username: username,
          userId: userId,
          avatarUrl: avatarUrl,
        ),
      ),
    );
  }
}
