import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../../../models/post_model.dart';
import '../../../../models/user_model.dart';
import '../../../../services/database_service.dart';
import '../../../../shared/widgets/adaptive_page_container.dart';
import '../../../../shared/widgets/story_aware_avatar.dart';
import '../../../../shared/widgets/user_role_badges.dart';
import '../../../../shared/widgets/video_cover_image.dart';
import '../../../dm/presentation/pages/dm_chat_page.dart';
import '../../../feed/presentation/pages/post_detail_page.dart';
import '../../../reels/presentation/pages/reels_page.dart';
import 'follow_list_page.dart';
import '../widgets/profile_stat.dart';

class UserProfilePage extends StatefulWidget {
  const UserProfilePage({
    super.key,
    required this.username,
    this.userId,
    this.avatarAsset,
    this.avatarUrl,
    this.returnToExistingDm = false,
    this.existingDmThreadId,
  });

  final String username;
  final String? userId;
  final String? avatarAsset;
  final String? avatarUrl;
  final bool returnToExistingDm;
  final String? existingDmThreadId;

  @override
  State<UserProfilePage> createState() => _UserProfilePageState();
}

class _UserProfilePageState extends State<UserProfilePage>
    with SingleTickerProviderStateMixin {
  final DatabaseService _databaseService = DatabaseService();
  bool _isFollowActionLoading = false;
  late final TabController _tabController;

  Future<void> _openShareProfileSheet({
    required String currentUserId,
    required String profileUserId,
    required String profileUsername,
    required String? profilePhotoUrl,
  }) async {
    String searchQuery = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              top: false,
              child: SizedBox(
                height: 480,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade400,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Profili Paylaş',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest
                              .withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: TextField(
                          onChanged: (value) {
                            setModalState(() {
                              searchQuery = value.trim().toLowerCase();
                            });
                          },
                          decoration: const InputDecoration(
                            hintText: 'Takip ettiklerinde ara',
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            suffixIcon: Icon(Icons.search),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: StreamBuilder<List<String>>(
                          stream: _databaseService.getFollowing(currentUserId),
                          builder: (context, followingSnapshot) {
                            if (followingSnapshot.connectionState ==
                                ConnectionState.waiting) {
                              return const Center(
                                child: CircularProgressIndicator(),
                              );
                            }

                            final followedIds =
                                followingSnapshot.data ?? <String>[];
                            if (followedIds.isEmpty) {
                              return const Center(
                                child: Text(
                                  'Profili paylaşmak için önce birini takip et',
                                ),
                              );
                            }

                            return FutureBuilder<List<UserModel>>(
                              future: _databaseService.getUsersByIds(
                                followedIds,
                              ),
                              builder: (context, usersSnapshot) {
                                if (usersSnapshot.connectionState ==
                                    ConnectionState.waiting) {
                                  return const Center(
                                    child: CircularProgressIndicator(),
                                  );
                                }

                                final users =
                                    (usersSnapshot.data ?? <UserModel>[])
                                        .where((u) => u.uid != currentUserId)
                                        .where((u) {
                                          if (searchQuery.isEmpty) return true;
                                          final username = u.username
                                              .toLowerCase();
                                          final displayName = u.displayName
                                              .toLowerCase();
                                          return username.contains(
                                                searchQuery,
                                              ) ||
                                              displayName.contains(searchQuery);
                                        })
                                        .toList();

                                if (users.isEmpty) {
                                  return const Center(
                                    child: Text(
                                      'Takip ettiklerin arasında sonuç yok',
                                    ),
                                  );
                                }

                                return ListView.builder(
                                  itemCount: users.length,
                                  itemBuilder: (context, index) {
                                    final user = users[index];
                                    final avatarUrl = user.photoUrl.isNotEmpty
                                        ? user.photoUrl
                                        : null;
                                    return ListTile(
                                      leading: CircleAvatar(
                                        backgroundColor: avatarUrl == null
                                            ? const Color(0xFFD81B3A)
                                            : null,
                                        backgroundImage: avatarUrl != null
                                            ? NetworkImage(avatarUrl)
                                            : null,
                                        child: avatarUrl == null
                                            ? const Icon(
                                                Icons.person_outline,
                                                color: Colors.white,
                                              )
                                            : null,
                                      ),
                                      title: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Flexible(
                                            child: Text(
                                              user.username,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          UserRoleBadges(
                                            user: user,
                                            iconSize: 14,
                                          ),
                                        ],
                                      ),
                                      subtitle: Text(user.displayName),
                                      onTap: () async {
                                        final navigator = Navigator.of(context);
                                        final threadId = await _databaseService
                                            .getOrCreateDmThread(
                                              currentUserId: currentUserId,
                                              otherUserId: user.uid,
                                            );

                                        await _databaseService
                                            .sendDmProfileMessage(
                                              threadId: threadId,
                                              senderId: currentUserId,
                                              profileUserId: profileUserId,
                                              profileUsername: profileUsername,
                                              profilePhotoUrl: profilePhotoUrl,
                                            );

                                        if (!mounted) return;
                                        navigator.pop();
                                        await navigator.push(
                                          MaterialPageRoute(
                                            builder: (_) => DmChatPage(
                                              threadId: threadId,
                                              otherUserId: user.uid,
                                            ),
                                          ),
                                        );
                                      },
                                    );
                                  },
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _toggleFollow({
    required String currentUserId,
    required String profileUserId,
    required bool isFollowing,
  }) async {
    if (_isFollowActionLoading) return;

    setState(() => _isFollowActionLoading = true);
    try {
      if (isFollowing) {
        await _databaseService.unfollowUser(currentUserId, profileUserId);
      } else {
        await _databaseService.followUser(currentUserId, profileUserId);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) {
        setState(() => _isFollowActionLoading = false);
      }
    }
  }

  Future<bool> _confirmUnfollow() async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Takibi bırakmak istiyor musun?',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      child: const Text('İptal'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(true),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFD81B3A),
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Takipten Çık'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    return result ?? false;
  }

  Future<void> _openFollowList({
    required String profileUserId,
    required FollowListType type,
  }) async {
    final selectedUser = await Navigator.of(context).push<FollowListSelection>(
      MaterialPageRoute(
        builder: (_) => FollowListPage(userId: profileUserId, type: type),
      ),
    );

    if (!mounted || selectedUser == null) return;
    if (selectedUser.userId == profileUserId) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => UserProfilePage(
          username: selectedUser.username,
          userId: selectedUser.userId,
          avatarUrl: selectedUser.avatarUrl,
        ),
      ),
    );
  }

  Future<UserModel?> _loadUser() async {
    if (widget.userId != null && widget.userId!.isNotEmpty) {
      return _databaseService.getUser(widget.userId!);
    }
    return _databaseService.getUserByUsername(widget.username);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<UserModel?>(
      future: _loadUser(),
      builder: (context, userSnapshot) {
        if (userSnapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final user = userSnapshot.data;
        if (user == null) {
          return Scaffold(
            appBar: AppBar(title: Text(widget.username)),
            body: const Center(child: Text('Kullanıcı bulunamadı')),
          );
        }

        return StreamBuilder<UserModel?>(
          stream: _databaseService.getUserStream(user.uid),
          builder: (context, liveSnapshot) {
            final liveUser = liveSnapshot.data ?? user;
            final profileUsername = liveUser.username.isNotEmpty
                ? liveUser.username
                : widget.username;
            final profileName = liveUser.displayName.isNotEmpty
                ? liveUser.displayName
                : profileUsername;
            final profileBio = liveUser.bio;
            final currentUserId = FirebaseAuth.instance.currentUser?.uid;
            final canMessage =
                currentUserId != null && currentUserId != liveUser.uid;
            final effectiveAvatarUrl = liveUser.photoUrl.isNotEmpty
                ? liveUser.photoUrl
                : (widget.avatarUrl ?? '');
            final theme = Theme.of(context);
            final colorScheme = theme.colorScheme;
            final isDark = theme.brightness == Brightness.dark;

            return Scaffold(
              appBar: AppBar(
                title: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        profileUsername,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    UserRoleBadges(user: liveUser, iconSize: 16),
                  ],
                ),
              ),
              body: SafeArea(
                child: AdaptivePageContainer(
                  builder: (context, viewportWidth) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          margin: const EdgeInsets.fromLTRB(
                            AppSizes.md,
                            AppSizes.md,
                            AppSizes.md,
                            AppSizes.sm,
                          ),
                          padding: const EdgeInsets.fromLTRB(
                            AppSizes.md,
                            AppSizes.md,
                            AppSizes.md,
                            AppSizes.md2,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            color: isDark
                                ? const Color(0xFF0A0A0A)
                                : const Color(0xFFF8F9FC),
                            border: Border.all(
                              color: const Color(
                                0xFFD81B3A,
                              ).withValues(alpha: 0.35),
                              width: 1.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(
                                  0xFFD81B3A,
                                ).withValues(alpha: 0.10),
                                blurRadius: 18,
                                spreadRadius: 0.4,
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  StoryAwareAvatar(
                                    userId: liveUser.uid,
                                    username: profileUsername,
                                    avatarUrl: effectiveAvatarUrl,
                                    radius: AppSizes.avatarLg,
                                  ),
                                  const SizedBox(width: AppSizes.lg),
                                  Expanded(
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceAround,
                                      children: [
                                        ProfileStat(
                                          count: liveUser.postCount.toString(),
                                          label: 'Posts',
                                        ),
                                        StreamBuilder<int>(
                                          stream: _databaseService
                                              .getFollowersCount(liveUser.uid),
                                          builder: (context, followerSnapshot) {
                                            final followerCount =
                                                followerSnapshot.data ??
                                                liveUser.followers;
                                            return InkWell(
                                              onTap: () => _openFollowList(
                                                profileUserId: liveUser.uid,
                                                type: FollowListType.followers,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 4,
                                                    ),
                                                child: ProfileStat(
                                                  count: followerCount
                                                      .toString(),
                                                  label: 'Followers',
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                        StreamBuilder<int>(
                                          stream: _databaseService
                                              .getFollowingCount(liveUser.uid),
                                          builder: (context, followingSnapshot) {
                                            final followingCount =
                                                followingSnapshot.data ??
                                                liveUser.following;
                                            return InkWell(
                                              onTap: () => _openFollowList(
                                                profileUserId: liveUser.uid,
                                                type: FollowListType.following,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 4,
                                                    ),
                                                child: ProfileStat(
                                                  count: followingCount
                                                      .toString(),
                                                  label: 'Following',
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  profileName,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.2,
                                  ),
                                ),
                              ),
                              if (profileBio.trim().isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    profileBio,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      height: 1.4,
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                              if (canMessage) ...[
                                const SizedBox(height: 12),
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    final isCompact = constraints.maxWidth < 460;
                                    return Row(
                                      children: [
                                        Expanded(
                                          flex: isCompact ? 5 : 1,
                                          child: StreamBuilder<bool>(
                                        stream: _databaseService.isFollowing(
                                          currentUserId,
                                          liveUser.uid,
                                        ),
                                        builder: (context, followSnapshot) {
                                          final isFollowing =
                                              followSnapshot.data ?? false;
                                          return FilledButton(
                                            onPressed: _isFollowActionLoading
                                                ? null
                                                : () async {
                                                    if (isFollowing) {
                                                      final confirm =
                                                          await _confirmUnfollow();
                                                      if (!confirm) return;
                                                    }
                                                    if (!context.mounted) {
                                                      return;
                                                    }
                                                    await _toggleFollow(
                                                      currentUserId:
                                                          currentUserId,
                                                      profileUserId:
                                                          liveUser.uid,
                                                      isFollowing: isFollowing,
                                                    );
                                                  },
                                            style: FilledButton.styleFrom(
                                              backgroundColor: isFollowing
                                                  ? const Color(0xFF141414)
                                                  : const Color(0xFFD81B3A),
                                              foregroundColor: Colors.white,
                                              minimumSize:
                                                  const Size.fromHeight(42),
                                              textStyle: TextStyle(
                                                fontSize: isCompact ? 13 : 14,
                                                fontWeight: FontWeight.w600,
                                              ),
                                              side: isFollowing
                                                  ? BorderSide(
                                                      color: const Color(
                                                        0xFFD81B3A,
                                                      ).withValues(alpha: 0.55),
                                                    )
                                                  : BorderSide.none,
                                            ),
                                            child: _isFollowActionLoading
                                                ? const SizedBox(
                                                    width: 16,
                                                    height: 16,
                                                    child:
                                                        CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                          color: Colors.white,
                                                        ),
                                                  )
                                                : isFollowing
                                                    ? (isCompact
                                                        ? const Text('Takipte')
                                                        : const Row(
                                                            mainAxisAlignment:
                                                                MainAxisAlignment.center,
                                                            children: [
                                                              Icon(
                                                                Icons.check,
                                                                size: 16,
                                                              ),
                                                              SizedBox(width: 6),
                                                              Text('Takipte'),
                                                            ],
                                                          ))
                                                    : const Text('Takip Et'),
                                          );
                                        },
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          flex: isCompact ? 4 : 1,
                                          child: OutlinedButton.icon(
                                        onPressed: () async {
                                          if (widget.returnToExistingDm &&
                                              widget.existingDmThreadId !=
                                                  null &&
                                              widget
                                                  .existingDmThreadId!
                                                  .isNotEmpty) {
                                            Navigator.of(context).pop();
                                            return;
                                          }

                                          final threadId =
                                              await _databaseService
                                                  .getOrCreateDmThread(
                                                    currentUserId:
                                                        currentUserId,
                                                    otherUserId: liveUser.uid,
                                                  );
                                          if (!context.mounted) return;
                                          await Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (_) => DmChatPage(
                                                threadId: threadId,
                                                otherUserId: liveUser.uid,
                                              ),
                                            ),
                                          );
                                        },
                                        style: OutlinedButton.styleFrom(
                                          side: BorderSide(
                                            color: const Color(
                                              0xFFD81B3A,
                                            ).withValues(alpha: 0.55),
                                          ),
                                          minimumSize: const Size.fromHeight(42),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                          ),
                                          textStyle: TextStyle(
                                            fontSize: isCompact ? 13 : 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.send_outlined,
                                          size: 16,
                                        ),
                                        label: Text(
                                          isCompact ? 'Mesaj' : 'Mesaj Gönder',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          flex: isCompact ? 3 : 1,
                                          child: OutlinedButton.icon(
                                      onPressed: () => _openShareProfileSheet(
                                        currentUserId: currentUserId,
                                        profileUserId: liveUser.uid,
                                        profileUsername: profileUsername,
                                        profilePhotoUrl:
                                            effectiveAvatarUrl.isNotEmpty
                                            ? effectiveAvatarUrl
                                            : null,
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size.fromHeight(42),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        side: BorderSide(
                                          color: const Color(
                                            0xFFD81B3A,
                                          ).withValues(alpha: 0.55),
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.ios_share_outlined,
                                        size: 16,
                                      ),
                                      label: const Text(
                                        'Paylaş',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSizes.md),
                        TabBar(
                          controller: _tabController,
                          indicatorColor: const Color(0xFFD81B3A),
                          indicatorWeight: 2.6,
                          labelColor: Theme.of(context).colorScheme.onSurface,
                          unselectedLabelColor: Theme.of(
                            context,
                          ).colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                          tabs: const [
                            Tab(icon: Icon(Icons.grid_on)),
                            Tab(icon: Icon(Icons.video_collection_outlined)),
                            Tab(icon: Icon(Icons.person_pin_outlined)),
                          ],
                        ),
                        Expanded(
                          child: TabBarView(
                            controller: _tabController,
                            children: [
                              _UserPostsGrid(
                                databaseService: _databaseService,
                                userId: liveUser.uid,
                                username: profileUsername,
                                currentUserId:
                                    FirebaseAuth.instance.currentUser?.uid,
                              ),
                              _UserVideoGrid(
                                databaseService: _databaseService,
                                userId: liveUser.uid,
                              ),
                              _UserTaggedGrid(
                                databaseService: _databaseService,
                                profileUserId: liveUser.uid,
                                currentUserId:
                                    FirebaseAuth.instance.currentUser?.uid,
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _UserPostsGrid extends StatelessWidget {
  const _UserPostsGrid({
    required this.databaseService,
    required this.userId,
    required this.username,
    this.currentUserId,
  });

  final DatabaseService databaseService;
  final String userId;
  final String username;
  final String? currentUserId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<PostModel>>(
      stream: databaseService.getUserPosts(userId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(child: Text('Postlar yüklenemedi: ${snapshot.error}'));
        }

        final posts = (snapshot.data ?? <PostModel>[])
            .where(
              (post) => post.imageUrl.isNotEmpty && post.mediaType == 'image',
            )
            .toList();

        if (posts.isEmpty) {
          return const Center(child: Text('Henüz paylaşım yok'));
        }

        return GridView.builder(
          itemCount: posts.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 2,
            mainAxisSpacing: 2,
          ),
          itemBuilder: (context, index) {
            final post = posts[index];
            final shareDate = post.createdAt != null
                ? DateFormat('dd MMM yyyy • HH:mm').format(post.createdAt!)
                : 'Tarih bilinmiyor';

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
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
                      currentUserId: currentUserId,
                      postOwnerId: userId,
                      posterUrl: post.effectivePosterUrl,
                      isMediaReadyForPlayback: post.isReadyForPlayback,
                      openedFromUserProfile: true,
                    ),
                  ),
                );
              },
              child: CachedNetworkImage(
                imageUrl: post.effectiveImageThumbUrl,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                placeholder: (context, url) => Container(
                  color: Colors.grey.shade200,
                  alignment: Alignment.center,
                  child: const CircularProgressIndicator(strokeWidth: 1.5),
                ),
                errorWidget: (context, url, error) => Container(
                  color: Colors.grey.shade300,
                  alignment: Alignment.center,
                  child: const Icon(Icons.broken_image_outlined),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _UserVideoGrid extends StatelessWidget {
  const _UserVideoGrid({required this.databaseService, required this.userId});

  final DatabaseService databaseService;
  final String userId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<PostModel>>(
      stream: databaseService.getUserPosts(userId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(child: Text('Videolar yüklenemedi: ${snapshot.error}'));
        }

        final videos = (snapshot.data ?? <PostModel>[])
            .where(
              (post) => post.imageUrl.isNotEmpty && post.mediaType == 'video',
            )
            .toList();

        if (videos.isEmpty) {
          return const Center(child: Text('Henüz video post yok'));
        }

        return GridView.builder(
          padding: const EdgeInsets.only(top: 2),
          itemCount: videos.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 2,
            mainAxisSpacing: 2,
          ),
          itemBuilder: (context, index) {
            final post = videos[index];
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ReelsPage(
                      initialReels: videos,
                      initialIndex: index,
                      openedFromUserProfile: true,
                      sourceProfileUserId: userId,
                    ),
                  ),
                );
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  VideoCoverImage(
                    videoUrl: post.effectivePlaybackUrl.isNotEmpty
                        ? post.effectivePlaybackUrl
                        : post.imageUrl,
                    thumbnailUrl: post.effectivePosterUrl,
                    fit: BoxFit.cover,
                  ),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.25),
                        ],
                      ),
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
              ),
            );
          },
        );
      },
    );
  }
}

class _UserTaggedGrid extends StatelessWidget {
  const _UserTaggedGrid({
    required this.databaseService,
    required this.profileUserId,
    this.currentUserId,
  });

  final DatabaseService databaseService;
  final String profileUserId;
  final String? currentUserId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<PostModel>>(
      stream: databaseService.getTaggedPosts(profileUserId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Text('Etiketlenen postlar yüklenemedi: ${snapshot.error}'),
          );
        }

        final posts = snapshot.data ?? <PostModel>[];
        if (posts.isEmpty) {
          return const Center(child: Text('Henüz etiketlenen post yok'));
        }

        return GridView.builder(
          itemCount: posts.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 2,
            mainAxisSpacing: 2,
          ),
          itemBuilder: (context, index) {
            final post = posts[index];
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () async {
                final owner = await databaseService.getUser(post.userId);
                if (!context.mounted) return;

                final ownerUsername = (owner?.username.isNotEmpty ?? false)
                    ? owner!.username
                    : (owner?.displayName.isNotEmpty ?? false)
                    ? owner!.displayName
                    : 'user';
                final shareDate = post.createdAt != null
                    ? DateFormat('dd MMM yyyy • HH:mm').format(post.createdAt!)
                    : 'Tarih bilinmiyor';

                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PostDetailPage(
                      username: ownerUsername,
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
                      currentUserId: currentUserId,
                      postOwnerId: post.userId,
                      posterUrl: post.effectivePosterUrl,
                      isMediaReadyForPlayback: post.isReadyForPlayback,
                    ),
                  ),
                );
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
                    imageUrl: post.isVideo
                        ? post.effectivePosterUrl
                        : post.effectiveImageThumbUrl,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                    placeholder: (context, url) => Container(
                      color: Colors.grey.shade200,
                      alignment: Alignment.center,
                      child: const CircularProgressIndicator(strokeWidth: 1.5),
                    ),
                    errorWidget: (context, url, error) => Container(
                      color: Colors.grey.shade300,
                      alignment: Alignment.center,
                      child: const Icon(Icons.broken_image_outlined),
                    ),
                  ),
                  if (post.mediaType == 'video')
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
              ),
            );
          },
        );
      },
    );
  }
}
