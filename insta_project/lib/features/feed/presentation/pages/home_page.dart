import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:insta_project/l10n/app_strings.dart';
import 'dart:math' as math;

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../services/database_service.dart';
import '../../../../models/post_model.dart';
import '../../../../models/user_model.dart';
import '../../../../shared/widgets/adaptive_page_container.dart';
import '../../../dm/presentation/pages/dm_inbox_page.dart';
import '../../../profile/presentation/pages/profile_page.dart';
import '../../../profile/presentation/pages/user_profile_page.dart';
import '../../../reels/presentation/pages/reels_page.dart';
import 'post_detail_page.dart';
import '../widgets/post_card.dart';
import '../widgets/story_bubble.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with SingleTickerProviderStateMixin {
  static final DatabaseService _databaseService = DatabaseService();
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  final Set<String> _hiddenPostIds = <String>{};
  final Set<String> _trackedImpressionPostIds = <String>{};
  late final AnimationController _clockTickController;

  @override
  void initState() {
    super.initState();
    _clockTickController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat();
  }

  @override
  void dispose() {
    _clockTickController.dispose();
    super.dispose();
  }

  Future<void> _trackImpressions(
    String currentUserId,
    List<PostModel> posts,
  ) async {
    for (final post in posts) {
      if (_trackedImpressionPostIds.contains(post.postId)) continue;
      _trackedImpressionPostIds.add(post.postId);
      try {
        await _databaseService.trackFeedEvent(
          userId: currentUserId,
          eventType: 'impression',
          postId: post.postId,
          targetUserId: post.userId,
          source: 'home_feed',
        );
      } catch (e) {
        // Feed event tracking must never crash UI.
        debugPrint('[HomeFeed] track impression skipped: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final currentUser = _auth.currentUser;

    Future<void> openUserProfile(
      String username, {
      String? userId,
      String? avatarAsset,
      String? avatarUrl,
    }) async {
      if (currentUser != null && userId != null && userId == currentUser.uid) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const Scaffold(
              body: SafeArea(
                child: ProfilePage(),
              ),
            ),
          ),
        );
        return;
      }

      if (currentUser != null && userId != null && userId.isNotEmpty) {
        try {
          await _databaseService.trackFeedEvent(
            userId: currentUser.uid,
            eventType: 'open_profile',
            targetUserId: userId,
            source: 'home_feed',
          );
        } catch (e) {
          debugPrint('[HomeFeed] track open_profile skipped: $e');
        }
        if (!context.mounted) return;
      }

      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              UserProfilePage(
                username: username,
                userId: userId,
                avatarAsset: avatarAsset,
                avatarUrl: avatarUrl,
              ),
        ),
      );
    }

    void openPostDetail({
      required String username,
      required String caption,
      required int likeCount,
      required int commentCount,
      required String timeAgo,
      required List<String> imagePaths,
      List<String> imageUrls = const [],
      String mediaType = 'image',
      String? postId,
      String? currentUserId,
      String? postOwnerId,
      String? location,
      String? posterUrl,
      bool isMediaReadyForPlayback = true,
    }) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PostDetailPage(
            username: username,
            caption: caption,
            likeCount: likeCount,
            commentCount: commentCount,
            timeAgo: timeAgo,
            imagePaths: imagePaths,
            imageUrls: imageUrls,
            mediaType: mediaType,
            postId: postId,
            currentUserId: currentUserId,
            postOwnerId: postOwnerId,
            location: location,
            posterUrl: posterUrl,
            isMediaReadyForPlayback: isMediaReadyForPlayback,
          ),
        ),
      );
    }

    String formatTimeAgo(DateTime? createdAt) {
      if (createdAt == null) return context.tr('date_unknown');
      return DateFormat('dd MMM yyyy • HH:mm').format(createdAt);
    }

    return SafeArea(
      child: AdaptivePageContainer(
        builder: (context, viewportWidth) {
          final storyHeight = Responsive.isMedium(viewportWidth) ? 108.0 : 94.0;

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSizes.md,
                    vertical: AppSizes.md2 - 2,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Showstagram',
                            style: textTheme.headlineSmall?.copyWith(
                              fontSize: 33,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          IconButton(
                            tooltip: context.tr('messages'),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const DmInboxPage(),
                                ),
                              );
                            },
                            icon: AnimatedBuilder(
                              animation: _clockTickController,
                              builder: (context, _) {
                                final now = DateTime.now();
                                return SizedBox(
                                  width: 28,
                                  height: 28,
                                  child: CustomPaint(
                                    painter: _BrokenClockPainter(
                                      color:
                                          Theme.of(context).iconTheme.color ??
                                          Colors.black,
                                      now: now,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: storyHeight,
                  child: Semantics(
                    label: context.tr('stories_list'),
                    child: currentUser == null
                        ? Center(
                            child: Text(context.tr('see_stories_login')),
                          )
                        : StreamBuilder<List<String>>(
                            stream: _databaseService.getFollowing(currentUser.uid),
                            builder: (context, followingSnapshot) {
                              if (followingSnapshot.connectionState ==
                                  ConnectionState.waiting) {
                                return const Center(
                                  child: SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  ),
                                );
                              }

                              final followingIds =
                                  followingSnapshot.data ?? <String>[];
                              if (followingIds.isEmpty) {
                                return Center(
                                  child: Text(context.tr('follow_none')),
                                );
                              }

                              return FutureBuilder<List<UserModel>>(
                                future: _databaseService.getUsersByIds(followingIds),
                                builder: (context, usersSnapshot) {
                                  if (usersSnapshot.connectionState ==
                                      ConnectionState.waiting) {
                                    return const Center(
                                      child: SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    );
                                  }

                                  final followedUsers =
                                      usersSnapshot.data ?? <UserModel>[];
                                  if (followedUsers.isEmpty) {
                                    return Center(
                                      child: Text(
                                        context.tr('followed_users_not_found'),
                                      ),
                                    );
                                  }

                                  return ListView.separated(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSizes.md2,
                                    ),
                                    scrollDirection: Axis.horizontal,
                                    itemCount: followedUsers.length,
                                    separatorBuilder: (context, index) =>
                                        const SizedBox(
                                          width: AppSizes.sm + AppSizes.sm2,
                                        ),
                                    itemBuilder: (context, index) {
                                      final user = followedUsers[index];
                                      final profileName = user.username.isNotEmpty
                                          ? user.username
                                          : user.displayName;
                                      final avatarUrl = user.photoUrl.isNotEmpty
                                          ? user.photoUrl
                                          : null;

                                      return StoryBubble(
                                        userId: user.uid,
                                        username: profileName,
                                        imageUrl: avatarUrl,
                                        onTapNoStory: () => openUserProfile(
                                          profileName,
                                          userId: user.uid,
                                          avatarUrl: avatarUrl,
                                        ),
                                      );
                                    },
                                  );
                                },
                              );
                            },
                          ),
                  ),
                ),
              ),
              const SliverToBoxAdapter(
                child: Divider(height: 20),
              ),
              if (currentUser == null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSizes.lg),
                    child: Center(
                      child: Text(context.tr('feed_login_required')),
                    ),
                  ),
                )
              else
                StreamBuilder<List<PostModel>>(
                  stream: _databaseService.getFeedPosts(currentUser.uid),
                  builder: (context, feedSnapshot) {
                    if (feedSnapshot.connectionState == ConnectionState.waiting) {
                      return const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: AppSizes.lg),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      );
                    }

                    final rawFeedPosts = feedSnapshot.data ?? <PostModel>[];
                    final feedPosts = rawFeedPosts
                        .where((post) => !_hiddenPostIds.contains(post.postId))
                        .toList();
                    final reelFeedPosts = feedPosts
                        .where(
                          (post) =>
                              post.mediaType == 'video' &&
                              post.isReadyForPlayback &&
                              post.effectivePlaybackUrl.trim().isNotEmpty,
                        )
                        .toList();

                    if (feedPosts.isEmpty) {
                      return SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: AppSizes.lg),
                          child: Center(
                            child: Text(context.tr('feed_empty')),
                          ),
                        ),
                      );
                    }

                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!mounted) return;
                      _trackImpressions(
                        currentUser.uid,
                        feedPosts.take(5).toList(),
                      );
                    });

                    return SliverList.builder(
                      itemCount: feedPosts.length,
                      itemBuilder: (context, index) {
                        final post = feedPosts[index];
                        final username = post.authorUsername.trim().isNotEmpty
                            ? post.authorUsername.trim()
                            : 'user';
                        final avatarUrl = post.authorPhotoUrl.trim().isNotEmpty
                            ? post.authorPhotoUrl.trim()
                            : null;
                        final detailMediaUrl = post.isVideo
                            ? post.effectivePlaybackUrl
                            : post.effectiveImageFullUrl;
                        final previewMediaUrl = post.isVideo
                            ? post.effectivePosterUrl
                            : post.effectiveImageThumbUrl;
                        final imageUrls = detailMediaUrl.isNotEmpty
                            ? <String>[detailMediaUrl]
                            : const <String>[];
                        final previewImageUrls = previewMediaUrl.isNotEmpty
                            ? <String>[previewMediaUrl]
                            : const <String>[];

                        return PostCard(
                          postId: post.postId,
                          currentUserId: currentUser.uid,
                          postOwnerId: post.userId,
                          username: username,
                          caption: post.caption,
                          likeCount: post.likes,
                          commentCount: post.commentCount,
                          timeAgo: formatTimeAgo(post.createdAt),
                          imagePaths: const [],
                          imageUrls: imageUrls,
                          previewImageUrls: previewImageUrls,
                          mediaType: post.mediaType,
                          thumbnailUrl: post.effectivePosterUrl,
                          avatarUrl: avatarUrl,
                          onOpenUserProfile: () => openUserProfile(
                            username,
                            userId: post.userId,
                            avatarUrl: avatarUrl,
                          ),
                          onOpenPost: () async {
                            await _databaseService.trackFeedEvent(
                              userId: currentUser.uid,
                              eventType: 'open_post',
                              postId: post.postId,
                              targetUserId: post.userId,
                              source: 'home_feed',
                            );
                            if (!mounted) return;
                            openPostDetail(
                              username: username,
                              caption: post.caption,
                              likeCount: post.likes,
                              commentCount: post.commentCount,
                              timeAgo: formatTimeAgo(post.createdAt),
                              imagePaths: const [],
                              imageUrls: imageUrls,
                              mediaType: post.mediaType,
                              postId: post.postId,
                              currentUserId: currentUser.uid,
                              postOwnerId: post.userId,
                              posterUrl: post.effectivePosterUrl,
                              isMediaReadyForPlayback: post.isReadyForPlayback,
                            );
                          },
                          onOpenReel: () {
                            if (post.mediaType != 'video') return;
                            if (!post.isReadyForPlayback) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Video işleniyor. Birazdan izlenebilir olacak.',
                                  ),
                                ),
                              );
                              return;
                            }
                            _databaseService.trackFeedEvent(
                              userId: currentUser.uid,
                              eventType: 'open_reel',
                              postId: post.postId,
                              targetUserId: post.userId,
                              source: 'home_feed',
                            );
                            final initialReelIndex = reelFeedPosts.indexWhere(
                              (item) => item.postId == post.postId,
                            );
                            final reelsToOpen = reelFeedPosts.isNotEmpty
                                ? reelFeedPosts
                                : <PostModel>[post];
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ReelsPage(
                                  initialReels: reelsToOpen,
                                  initialIndex:
                                      initialReelIndex >= 0
                                          ? initialReelIndex
                                          : 0,
                                ),
                              ),
                            );
                          },
                          onNotInterested: () {
                            setState(() => _hiddenPostIds.add(post.postId));
                          },
                        );
                      },
                    );
                  },
                ),
            ],
          );
        },
      ),
    );
  }
}

class _BrokenClockPainter extends CustomPainter {
  const _BrokenClockPainter({required this.color, required this.now});

  final Color color;
  final DateTime now;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w * 0.5, h * 0.53);
    final radius = w * 0.38;

    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    final face = Paint()
      ..style = PaintingStyle.fill
      ..color = color.withValues(alpha: 0.10);

    canvas.drawCircle(center, radius, face);
    canvas.drawCircle(center, radius, ring);

    // Clock marks
    final mark = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = color;
    for (var i = 0; i < 12; i++) {
      final angle = -1.5708 + (i * 0.523599); // -pi/2 + i*(pi/6)
      final outer = Offset(
        center.dx + (radius - 1.2) * math.cos(angle),
        center.dy + (radius - 1.2) * math.sin(angle),
      );
      final inner = Offset(
        center.dx + (radius - (i % 3 == 0 ? 7 : 5)) * math.cos(angle),
        center.dy + (radius - (i % 3 == 0 ? 7 : 5)) * math.sin(angle),
      );
      canvas.drawLine(inner, outer, mark);
    }

    final secondFraction = now.second + (now.millisecond / 1000.0);
    final minuteFraction = now.minute + (secondFraction / 60.0);
    final hourFraction = (now.hour % 12) + (minuteFraction / 60.0);

    final minuteAngle = -1.5708 + (minuteFraction / 60.0) * 6.2831853;
    final hourAngle = -1.5708 + (hourFraction / 12.0) * 6.2831853;

    final minuteHand = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..color = color;
    final hourHand = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = color;

    canvas.drawLine(
      center,
      Offset(
        center.dx + radius * 0.67 * math.cos(minuteAngle),
        center.dy + radius * 0.67 * math.sin(minuteAngle),
      ),
      minuteHand,
    );
    canvas.drawLine(
      center,
      Offset(
        center.dx + radius * 0.47 * math.cos(hourAngle),
        center.dy + radius * 0.47 * math.sin(hourAngle),
      ),
      hourHand,
    );
    canvas.drawCircle(center, 2.4, Paint()..style = PaintingStyle.fill..color = color);

    // Broken crack
    final crack = Path()
      ..moveTo(center.dx - radius * 0.78, center.dy - radius * 0.20)
      ..lineTo(center.dx - radius * 0.38, center.dy - radius * 0.05)
      ..lineTo(center.dx - radius * 0.18, center.dy + radius * 0.14)
      ..lineTo(center.dx + radius * 0.10, center.dy + radius * 0.08)
      ..lineTo(center.dx + radius * 0.24, center.dy + radius * 0.30);
    canvas.drawPath(
      crack,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color.withValues(alpha: 0.95),
    );

    // Small broken edge segment
    final shard = Path()
      ..moveTo(center.dx + radius * 0.72, center.dy - radius * 0.42)
      ..lineTo(center.dx + radius * 0.90, center.dy - radius * 0.56)
      ..lineTo(center.dx + radius * 0.83, center.dy - radius * 0.29)
      ..close();
    canvas.drawPath(
      shard,
      Paint()..style = PaintingStyle.fill..color = color.withValues(alpha: 0.20),
    );
    canvas.drawPath(shard, ring);
  }

  @override
  bool shouldRepaint(covariant _BrokenClockPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.now.second != now.second;
  }
}
