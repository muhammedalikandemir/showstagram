import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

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
      await _databaseService.trackFeedEvent(
        userId: currentUserId,
        eventType: 'impression',
        postId: post.postId,
        targetUserId: post.userId,
        source: 'home_feed',
      );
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
        await _databaseService.trackFeedEvent(
          userId: currentUser.uid,
          eventType: 'open_profile',
          targetUserId: userId,
          source: 'home_feed',
        );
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
          ),
        ),
      );
    }

    String formatTimeAgo(DateTime? createdAt) {
      if (createdAt == null) return 'now';
      final diff = DateTime.now().difference(createdAt);
      if (diff.inMinutes < 1) return 'now';
      if (diff.inHours < 1) return '${diff.inMinutes}m';
      if (diff.inDays < 1) return '${diff.inHours}h';
      return '${diff.inDays}d';
    }

    return SafeArea(
      child: AdaptivePageContainer(
        builder: (context, viewportWidth) {
          final storyHeight = Responsive.isMedium(viewportWidth) ? 108.0 : 94.0;

          return ListView(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSizes.md,
                  vertical: AppSizes.md2 - 2,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Showstagram', style: textTheme.headlineSmall),
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Likes',
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ActivityPage(),
                              ),
                            );
                          },
                          icon: currentUser == null
                              ? const Icon(Icons.favorite_border)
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
                                      child: const Icon(Icons.favorite_border),
                                    );
                                  },
                                ),
                        ),
                        IconButton(
                          tooltip: 'Messages',
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const DmInboxPage(),
                              ),
                            );
                          },
                          icon: const Icon(Icons.send_outlined),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: storyHeight,
                child: Semantics(
                  label: 'Stories list',
                  child: currentUser == null
                      ? const Center(
                          child: Text('Storyleri görmek için giriş yapın'),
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

                            final followingIds = followingSnapshot.data ?? <String>[];
                            if (followingIds.isEmpty) {
                              return const Center(
                                child: Text('Henüz kimseyi takip etmiyorsun'),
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
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    ),
                                  );
                                }

                                final followedUsers = usersSnapshot.data ?? <UserModel>[];
                                if (followedUsers.isEmpty) {
                                  return const Center(
                                    child: Text('Takip edilen kullanıcı bulunamadı'),
                                  );
                                }

                                return ListView.separated(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSizes.md2,
                                  ),
                                  scrollDirection: Axis.horizontal,
                                  itemCount: followedUsers.length,
                                  separatorBuilder: (context, index) =>
                                      const SizedBox(width: AppSizes.sm + AppSizes.sm2),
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
              const Divider(height: 20),
              if (currentUser == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSizes.lg),
                  child: Center(
                    child: Text('Feed görmek için giriş yapın'),
                  ),
                )
              else
                StreamBuilder<List<PostModel>>(
                  stream: _databaseService.getFeedPosts(currentUser.uid),
                  builder: (context, feedSnapshot) {
                    if (feedSnapshot.connectionState == ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: AppSizes.lg),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }

                    final rawFeedPosts = feedSnapshot.data ?? <PostModel>[];
                    final feedPosts = rawFeedPosts
                        .where((post) => !_hiddenPostIds.contains(post.postId))
                        .toList();
                    if (feedPosts.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: AppSizes.lg),
                        child: Center(
                          child: Text(
                            'Feed boş. Takip ettiğin hesapların postları burada görünecek.',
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

                    final missingAuthorUserIds = feedPosts
                        .where((post) => post.authorUsername.trim().isEmpty)
                        .map((post) => post.userId)
                        .toSet()
                        .toList();
                    return FutureBuilder<List<UserModel>>(
                      future: missingAuthorUserIds.isEmpty
                          ? Future.value(const <UserModel>[])
                          : _databaseService.getUsersByIds(missingAuthorUserIds),
                      builder: (context, usersSnapshot) {
                        final userMap = <String, UserModel>{
                          for (final user in (usersSnapshot.data ?? <UserModel>[]))
                            user.uid: user,
                        };

                        return Column(
                          children: feedPosts.map((post) {
                            final author = userMap[post.userId];
                            final username = post.authorUsername.trim().isNotEmpty
                                ? post.authorUsername.trim()
                                : (author?.username.isNotEmpty ?? false)
                                ? author!.username
                                : (author?.displayName.isNotEmpty ?? false)
                                    ? author!.displayName
                                    : 'user';
                            final avatarUrl = post.authorPhotoUrl.trim().isNotEmpty
                                ? post.authorPhotoUrl.trim()
                                : (author?.photoUrl.isNotEmpty ?? false)
                                ? author!.photoUrl
                                : null;
                            final imageUrls = post.imageUrl.isNotEmpty
                                ? <String>[post.imageUrl]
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
                              mediaType: post.mediaType,
                              thumbnailUrl: post.thumbnailUrl,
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
                                );
                              },
                              onOpenReel: () {
                                if (post.mediaType != 'video') return;
                                _databaseService.trackFeedEvent(
                                  userId: currentUser.uid,
                                  eventType: 'open_reel',
                                  postId: post.postId,
                                  targetUserId: post.userId,
                                  source: 'home_feed',
                                );
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => ReelsPage(
                                      initialReels: [post],
                                      initialIndex: 0,
                                    ),
                                  ),
                                );
                              },
                              onNotInterested: () {
                                setState(() => _hiddenPostIds.add(post.postId));
                              },
                            );
                          }).toList(),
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
