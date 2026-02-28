import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:insta_project/l10n/app_strings.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../services/database_service.dart';
import '../../../../models/post_model.dart';
import '../../../../models/user_model.dart';
import '../../../../shared/widgets/adaptive_page_container.dart';
import '../../../dm/presentation/pages/dm_inbox_page.dart';
import '../../../activity/presentation/pages/activity_page.dart';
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

class _HomePageState extends State<HomePage> {
  static final DatabaseService _databaseService = DatabaseService();
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  final Set<String> _hiddenPostIds = <String>{};
  final Set<String> _trackedImpressionPostIds = <String>{};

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
                          Container(
                            margin: const EdgeInsets.only(right: 6),
                            decoration: BoxDecoration(
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? AppColors.glassDark
                                  : Colors.black.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color:
                                    Theme.of(context).brightness == Brightness.dark
                                    ? AppColors.glassStroke.withValues(alpha: 0.32)
                                    : Colors.black.withValues(alpha: 0.08),
                              ),
                            ),
                            child: IconButton(
                              tooltip: context.tr('likes'),
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const ActivityPage(),
                                  ),
                                );
                              },
                              icon: currentUser == null
                                  ? const Icon(CupertinoIcons.heart)
                                  : StreamBuilder<int>(
                                      stream:
                                          _databaseService.getUnreadNotificationCount(
                                        currentUser.uid,
                                      ),
                                      builder: (context, snapshot) {
                                        final unreadCount = snapshot.data ?? 0;
                                        return Badge(
                                          isLabelVisible: unreadCount > 0,
                                          label: Text(
                                            unreadCount > 99
                                                ? '99+'
                                                : '$unreadCount',
                                            style: const TextStyle(fontSize: 10),
                                          ),
                                          child: const Icon(CupertinoIcons.heart),
                                        );
                                      },
                                    ),
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: Theme.of(context).brightness == Brightness.dark
                                  ? AppColors.glassDark
                                  : Colors.black.withValues(alpha: 0.04),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color:
                                    Theme.of(context).brightness == Brightness.dark
                                    ? AppColors.glassStroke.withValues(alpha: 0.32)
                                    : Colors.black.withValues(alpha: 0.08),
                              ),
                            ),
                            child: IconButton(
                              tooltip: context.tr('messages'),
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const DmInboxPage(),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.send_outlined),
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
