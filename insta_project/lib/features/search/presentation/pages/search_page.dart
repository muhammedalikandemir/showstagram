import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../../../models/post_model.dart';
import '../../../../models/user_model.dart';
import '../../../../services/database_service.dart';
import '../../../../shared/widgets/story_aware_avatar.dart';
import '../../../../shared/widgets/video_cover_image.dart';
import '../../../../shared/widgets/adaptive_page_container.dart';
import '../../../feed/presentation/pages/post_detail_page.dart';
import '../../../profile/presentation/pages/user_profile_page.dart';
import '../../../reels/presentation/pages/reels_page.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _searchController = TextEditingController();
  final DatabaseService _databaseService = DatabaseService();
  final Set<String> _followLoadingUserIds = <String>{};
  final ScrollController _exploreScrollController = ScrollController();

  String _searchQuery = '';

  // Explore pagination state
  List<PostModel> _explorePosts = [];
  bool _exploreLoading = false;
  bool _exploreHasMore = true;

  @override
  void initState() {
    super.initState();
    _loadExplorePosts();
    _exploreScrollController.addListener(() {
      if (_exploreScrollController.position.pixels >=
          _exploreScrollController.position.maxScrollExtent - 200) {
        _loadExplorePosts();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _exploreScrollController.dispose();
    super.dispose();
  }

  Future<void> _loadExplorePosts({bool refresh = false}) async {
    if (_exploreLoading) return;
    if (!_exploreHasMore && !refresh) return;
    setState(() => _exploreLoading = true);
    try {
      final posts = await _databaseService.getExplorePosts(limit: 30);
      if (!mounted) return;
      setState(() {
        if (refresh) _explorePosts = [];
        final existingIds = _explorePosts.map((p) => p.postId).toSet();
        for (final p in posts) {
          if (!existingIds.contains(p.postId)) _explorePosts.add(p);
        }
        _exploreHasMore = posts.length >= 30;
        _exploreLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _exploreLoading = false);
    }
  }

  Future<void> _toggleFollow({
    required String currentUserId,
    required String targetUserId,
    required bool isFollowing,
  }) async {
    setState(() => _followLoadingUserIds.add(targetUserId));

    try {
      if (isFollowing) {
        await _databaseService.unfollowUser(currentUserId, targetUserId);
      } else {
        await _databaseService.followUser(currentUserId, targetUserId);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _followLoadingUserIds.remove(targetUserId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    final trimmedQuery = _searchQuery.trim();

    return SafeArea(
      child: AdaptivePageContainer(
        builder: (context, viewportWidth) {
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(AppSizes.md2),
                child: Semantics(
                  textField: true,
                  label: 'Search input',
                  hint: 'Type to search accounts or posts',
                  child: TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _searchQuery = value),
                    decoration: InputDecoration(
                      hintText: 'Search',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: trimmedQuery.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: trimmedQuery.isEmpty
                    ? _buildExploreGrid(currentUser)
                    : trimmedQuery.startsWith('#')
                        ? _buildHashtagResults(currentUser, trimmedQuery)
                    : StreamBuilder<List<UserModel>>(
                        stream: _databaseService.searchUsers(trimmedQuery),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: CircularProgressIndicator());
                          }

                          if (snapshot.hasError) {
                            return Center(
                              child: Text(
                                'Arama hatası: ${snapshot.error}',
                                textAlign: TextAlign.center,
                              ),
                            );
                          }

                          final users = (snapshot.data ?? <UserModel>[])
                              .where((user) => user.uid != currentUser?.uid)
                              .toList();

                          if (users.isEmpty) {
                            return const Center(
                              child: Text('Kullanıcı bulunamadı'),
                            );
                          }

                          return ListView.separated(
                            itemCount: users.length,
                            separatorBuilder: (context, index) =>
                                const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final user = users[index];
                              final username = user.username.isNotEmpty
                                  ? user.username
                                  : user.displayName;
                              return ListTile(
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => UserProfilePage(
                                        username: username,
                                        userId: user.uid,
                                        avatarUrl: user.photoUrl,
                                      ),
                                    ),
                                  );
                                },
                                leading: StoryAwareAvatar(
                                  userId: user.uid,
                                  username: username,
                                  avatarUrl: user.photoUrl,
                                  radius: 20,
                                  onTapNoStory: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => UserProfilePage(
                                          username: username,
                                          userId: user.uid,
                                          avatarUrl: user.photoUrl,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                title: Text('@$username'),
                                subtitle: user.displayName.isNotEmpty
                                    ? Text(user.displayName)
                                    : null,
                                trailing: currentUser == null
                                    ? const SizedBox.shrink()
                                    : StreamBuilder<bool>(
                                        stream: _databaseService.isFollowing(
                                          currentUser.uid,
                                          user.uid,
                                        ),
                                        builder: (context, followSnapshot) {
                                          final isFollowing =
                                              followSnapshot.data ?? false;
                                          final isLoading =
                                              _followLoadingUserIds.contains(
                                            user.uid,
                                          );

                                          return SizedBox(
                                            width: 104,
                                            child: ElevatedButton(
                                              onPressed: isLoading
                                                  ? null
                                                  : () => _toggleFollow(
                                                        currentUserId:
                                                            currentUser.uid,
                                                        targetUserId: user.uid,
                                                        isFollowing: isFollowing,
                                                      ),
                                              style: ElevatedButton.styleFrom(
                                                elevation: 0,
                                                backgroundColor: isFollowing
                                                    ? Colors.grey.shade300
                                                    : Theme.of(context)
                                                        .colorScheme
                                                        .primary,
                                                foregroundColor: isFollowing
                                                    ? Colors.black87
                                                    : Colors.white,
                                              ),
                                              child: isLoading
                                                  ? const SizedBox(
                                                      width: 14,
                                                      height: 14,
                                                      child:
                                                          CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                        color: Colors.white,
                                                      ),
                                                    )
                                                  : Text(
                                                      isFollowing
                                                          ? 'Takibi Bırak'
                                                          : 'Takip Et',
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                            ),
                                          );
                                        },
                                      ),
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildExploreGrid(User? currentUser) {
    if (currentUser == null) {
      return const Center(child: Text('Keşfet için giriş yapın'));
    }

    if (_explorePosts.isEmpty && _exploreLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_explorePosts.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Keşfette gösterilecek post yok'),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => _loadExplorePosts(refresh: true),
              child: const Text('Yenile'),
            ),
          ],
        ),
      );
    }

    return StreamBuilder<List<String>>(
      stream: _databaseService.getFollowing(currentUser.uid),
      builder: (context, followingSnapshot) {
        final followingIds = (followingSnapshot.data ?? <String>[]).toSet();

        final posts = _explorePosts
            .where((post) => post.imageUrl.isNotEmpty)
            .toList();
        return FutureBuilder<List<PostModel>>(
          future: _databaseService.rankPostsForUser(
            userId: currentUser.uid,
            posts: posts,
            followingIds: followingIds,
          ),
          builder: (context, rankedSnapshot) {
            final sortedPosts = rankedSnapshot.data ?? posts;
            final reelPosts = sortedPosts
                .where((post) => post.mediaType == 'video' && post.isReadyForPlayback)
                .toList();
            final authorIds =
                sortedPosts.map((post) => post.userId).toSet().toList();

            return FutureBuilder<List<UserModel>>(
              future: _databaseService.getUsersByIds(authorIds),
              builder: (context, usersSnapshot) {
                final userMap = <String, UserModel>{
                  for (final user in (usersSnapshot.data ?? <UserModel>[]))
                    user.uid: user,
                };

                return RefreshIndicator(
                  onRefresh: () => _loadExplorePosts(refresh: true),
                  child: GridView.builder(
                    controller: _exploreScrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: sortedPosts.length + (_exploreLoading ? 1 : 0),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 2,
                      mainAxisSpacing: 2,
                    ),
                    itemBuilder: (context, index) {
                      if (index >= sortedPosts.length) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(8),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        );
                      }

                      final post = sortedPosts[index];
                      final author = userMap[post.userId];
                      final username = (author?.username.isNotEmpty ?? false)
                          ? author!.username
                          : (author?.displayName.isNotEmpty ?? false)
                              ? author!.displayName
                              : 'user';
                      final shareDate = post.createdAt != null
                          ? _formatTimeAgo(post.createdAt!)
                          : 'Tarih bilinmiyor';

                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (post.mediaType == 'video') {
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
                            final initialIndex = reelPosts.indexWhere(
                              (reel) => reel.postId == post.postId,
                            );
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ReelsPage(
                                  initialReels: reelPosts,
                                  initialIndex:
                                      initialIndex >= 0 ? initialIndex : 0,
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
                                timeAgo: shareDate,
                                imagePaths: const [],
                                imageUrls: <String>[
                                  post.isVideo
                                      ? post.effectivePlaybackUrl
                                      : post.effectiveImageFullUrl,
                                ],
                                mediaType: post.mediaType,
                                postId: post.postId,
                                currentUserId: currentUser.uid,
                                postOwnerId: post.userId,
                                posterUrl: post.effectivePosterUrl,
                                isMediaReadyForPlayback: post.isReadyForPlayback,
                              ),
                            ),
                          );
                        },
                              child: post.mediaType == 'video'
                            ? Stack(
                                fit: StackFit.expand,
                                children: [
                                  VideoCoverImage(
                                    videoUrl: post.effectivePlaybackUrl.isNotEmpty
                                        ? post.effectivePlaybackUrl
                                        : post.imageUrl,
                                    thumbnailUrl: post.effectivePosterUrl,
                                    fit: BoxFit.cover,
                                  ),
                                  Positioned.fill(
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () {
                                        final initialIndex =
                                            reelPosts.indexWhere(
                                          (reel) => reel.postId == post.postId,
                                        );
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) => ReelsPage(
                                              initialReels: reelPosts,
                                              initialIndex: initialIndex >= 0
                                                  ? initialIndex
                                                  : 0,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                  const Positioned(
                                    right: 6,
                                    top: 6,
                                    child: Icon(
                                      Icons.movie_creation_outlined,
                                      color: Colors.white,
                                      size: 16,
                                    ),
                                  ),
                                ],
                              )
                            : Image.network(
                                post.effectiveImageThumbUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    color: Colors.grey.shade300,
                                    alignment: Alignment.center,
                                    child:
                                        const Icon(Icons.broken_image_outlined),
                                  );
                                },
                              ),
                      );
                    },
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildHashtagResults(User? currentUser, String query) {
    if (currentUser == null) {
      return const Center(child: Text('Hashtag araması için giriş yapın'));
    }

    final hashtag = query.replaceFirst('#', '').trim().toLowerCase();
    if (hashtag.isEmpty) {
      return const Center(child: Text('Hashtag yazın. Örnek: #flutter'));
    }

    return StreamBuilder<List<PostModel>>(
      stream: _databaseService.getPostsByHashtag(hashtag),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Text('Hashtag sonuçları yüklenemedi: ${snapshot.error}'),
          );
        }

        final posts = snapshot.data ?? <PostModel>[];
        if (posts.isEmpty) {
          return Center(
            child: Text('#$hashtag için gönderi bulunamadı'),
          );
        }

        final reelPosts = posts
            .where((p) => p.mediaType == 'video' && p.isReadyForPlayback)
            .toList();
        final userIds = posts.map((post) => post.userId).toSet().toList();
        return FutureBuilder<List<UserModel>>(
          future: _databaseService.getUsersByIds(userIds),
          builder: (context, usersSnapshot) {
            final userMap = <String, UserModel>{
              for (final user in (usersSnapshot.data ?? <UserModel>[]))
                user.uid: user,
            };

            return GridView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: posts.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 2,
                mainAxisSpacing: 2,
              ),
              itemBuilder: (context, index) {
                final post = posts[index];
                final author = userMap[post.userId];
                final username = (author?.username.isNotEmpty ?? false)
                    ? author!.username
                    : (author?.displayName.isNotEmpty ?? false)
                        ? author!.displayName
                        : 'user';
                void openPost() {
                  if (post.mediaType == 'video') {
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
                    final initialIndex =
                        reelPosts.indexWhere((r) => r.postId == post.postId);
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ReelsPage(
                          initialReels: reelPosts,
                          initialIndex: initialIndex >= 0 ? initialIndex : 0,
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
                        timeAgo: post.createdAt != null
                            ? _formatTimeAgo(post.createdAt!)
                            : 'Tarih bilinmiyor',
                        imagePaths: const [],
                        imageUrls: <String>[
                          post.isVideo
                              ? post.effectivePlaybackUrl
                              : post.effectiveImageFullUrl,
                        ],
                        mediaType: post.mediaType,
                        postId: post.postId,
                        currentUserId: currentUser.uid,
                        postOwnerId: post.userId,
                        posterUrl: post.effectivePosterUrl,
                        isMediaReadyForPlayback: post.isReadyForPlayback,
                      ),
                    ),
                  );
                }

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: openPost,
                  child: post.mediaType == 'video'
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            VideoCoverImage(
                              videoUrl: post.effectivePlaybackUrl.isNotEmpty
                                  ? post.effectivePlaybackUrl
                                  : post.imageUrl,
                              thumbnailUrl: post.effectivePosterUrl,
                              fit: BoxFit.cover,
                            ),
                            Positioned.fill(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: openPost,
                              ),
                            ),
                            const Positioned(
                              right: 6,
                              top: 6,
                              child: Icon(
                                Icons.movie_creation_outlined,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                          ],
                        )
                      : Image.network(
                          post.effectiveImageThumbUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(
                              color: Colors.grey.shade300,
                              alignment: Alignment.center,
                              child: const Icon(Icons.broken_image_outlined),
                            );
                          },
                        ),
                );
              },
            );
          },
        );
      },
    );
  }

  String _formatTimeAgo(DateTime createdAt) {
    return DateFormat('dd MMM yyyy • HH:mm').format(createdAt);
  }
}
