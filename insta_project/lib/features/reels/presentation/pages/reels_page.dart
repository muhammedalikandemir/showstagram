import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../models/post_model.dart';
import '../../../../models/user_model.dart';
import '../../../../services/database_service.dart';
import '../../../../shared/widgets/network_video_player.dart';
import '../../../feed/presentation/widgets/comments_bottom_sheet.dart';

class ReelsPage extends StatefulWidget {
  const ReelsPage({
    super.key,
    this.initialReels,
    this.initialIndex = 0,
  });

  final List<PostModel>? initialReels;
  final int initialIndex;

  @override
  State<ReelsPage> createState() => _ReelsPageState();
}

class _ReelsPageState extends State<ReelsPage> {
  late final PageController _pageController;
  bool _isMuted = false;

  static final DatabaseService _databaseService = DatabaseService();

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: widget.initialIndex);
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
            ? _buildReelsView(widget.initialReels!)
            : StreamBuilder<List<PostModel>>(
                stream: _databaseService.getReelPosts(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        'Reels yüklenemedi: ${snapshot.error}',
                        style: const TextStyle(color: Colors.white),
                        textAlign: TextAlign.center,
                      ),
                    );
                  }

                  final reels = snapshot.data ?? <PostModel>[];
                  return _buildReelsView(reels);
                },
              ),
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
      itemCount: reels.length,
      itemBuilder: (context, index) {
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
                              Text(
                                '@$username',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                              if (reel.caption.trim().isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  reel.caption,
                                  style: const TextStyle(color: Colors.white),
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
}
