import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:insta_project/features/feed/presentation/pages/post_detail_page.dart';

import '../../../../core/constants/app_sizes.dart';
import '../../../../models/post_model.dart';
import '../../../../models/user_model.dart';
import '../../../../screens/admin/admin_panel_screen.dart';
import '../../../../services/admin_service.dart';
import '../../../../services/database_service.dart';
import '../../../../services/storage_service.dart';
import '../../../../shared/widgets/adaptive_page_container.dart';
import '../../../../shared/widgets/user_role_badges.dart';
import '../../../../shared/widgets/video_cover_image.dart';
import '../../../dm/presentation/pages/dm_chat_page.dart';
import '../../../reels/presentation/pages/reels_page.dart';
import '../../../../l10n/app_strings.dart';
import 'create_post_page.dart';
import 'edit_profile_page.dart';
import 'follow_list_page.dart';
import 'story_viewer_page.dart';
import 'user_profile_page.dart';
import '../widgets/profile_stat.dart';
import 'settings/account_settings_page.dart';
import 'settings/saved_posts_page.dart';
import 'settings/liked_posts_page.dart';
import 'settings/blocked_users_page.dart';
import 'settings/commented_posts_page.dart';
import 'settings/app_preferences_page.dart';
import 'settings/onboarding_interests_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final DatabaseService _databaseService = DatabaseService();
  final AdminService _adminService = AdminService();
  final StorageService _storageService = StorageService();
  final ImagePicker _imagePicker = ImagePicker();
  bool _isStoryUploading = false;
  final Set<String> _suggestFollowLoadingUserIds = <String>{};
  bool _showPeopleYouMayKnow = true;

  void _openSettingsMenu(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        void go(Widget page) {
          Navigator.of(ctx).push(MaterialPageRoute(builder: (_) => page));
        }

        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewPadding.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: Text(context.tr('account_settings')),
                  onTap: () => go(const AccountSettingsPage()),
                ),
                ListTile(
                  leading: const Icon(Icons.bookmark_outline),
                  title: Text(context.tr('saved_posts')),
                  onTap: () => go(const SavedPostsPage()),
                ),
                ListTile(
                  leading: const Icon(CupertinoIcons.heart),
                  title: Text(context.tr('liked_posts')),
                  onTap: () => go(const LikedPostsPage()),
                ),
                ListTile(
                  leading: const Icon(Icons.block),
                  title: Text(context.tr('blocked_users')),
                  onTap: () => go(const BlockedUsersPage()),
                ),
                ListTile(
                  leading: const Icon(Icons.chat_bubble_outline),
                  title: Text(context.tr('commented_posts')),
                  onTap: () => go(const CommentedPostsPage()),
                ),
                ListTile(
                  leading: const Icon(Icons.local_offer_outlined),
                  title: Text(context.tr('interests')),
                  onTap: () => go(const OnboardingInterestsPage()),
                ),
                ListTile(
                  leading: const Icon(Icons.palette_outlined),
                  title: Text(context.tr('appearance_and_language')),
                  onTap: () => go(const AppPreferencesPage()),
                ),
                FutureBuilder<bool>(
                  future: _adminService.isAdmin(),
                  builder: (context, snapshot) {
                    final isAdmin = snapshot.data ?? false;
                    if (!isAdmin) return const SizedBox.shrink();
                    return ListTile(
                      leading: const Icon(Icons.admin_panel_settings_outlined),
                      title: const Text('Admin Panel'),
                      onTap: () => go(const AdminPanelScreen()),
                    );
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.logout, color: const Color(0xFFD81B3A)),
                  title: Text(
                    context.tr('sign_out'),
                    style: TextStyle(color: const Color(0xFFD81B3A)),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _confirmSignOut(context);
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmSignOut(BuildContext ctx) async {
    final confirm = await showDialog<bool>(
      context: ctx,
      builder: (dialogCtx) => AlertDialog(
        title: Text(ctx.tr('sign_out')),
        content: Text(ctx.tr('sign_out_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(ctx.tr('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(
              ctx.tr('sign_out'),
              style: TextStyle(color: const Color(0xFFD81B3A)),
            ),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await FirebaseAuth.instance.signOut();
    }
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

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => UserProfilePage(
          username: selectedUser.username,
          userId: selectedUser.userId,
          avatarUrl: selectedUser.avatarUrl,
        ),
      ),
    );
  }

  Future<void> _followSuggestedUser({
    required String currentUserId,
    required String targetUserId,
  }) async {
    if (_suggestFollowLoadingUserIds.contains(targetUserId)) return;

    setState(() => _suggestFollowLoadingUserIds.add(targetUserId));
    try {
      await _databaseService.followUser(currentUserId, targetUserId);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: const Color(0xFFD81B3A)),
      );
    } finally {
      if (mounted) {
        setState(() => _suggestFollowLoadingUserIds.remove(targetUserId));
      }
    }
  }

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

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentUser = FirebaseAuth.instance.currentUser;

    return SafeArea(
      child: AdaptivePageContainer(
        builder: (context, viewportWidth) {
          if (currentUser == null) {
            return const Center(child: Text('Profili görmek için giriş yapın'));
          }

          return StreamBuilder<UserModel?>(
            stream: _databaseService.getUserStream(currentUser.uid),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              final user = snapshot.data;
              final username = (user?.username.isNotEmpty ?? false)
                  ? user!.username
                  : (currentUser.email?.split('@').first ?? 'profile');
              final displayName = (user?.displayName.isNotEmpty ?? false)
                  ? user!.displayName
                  : username;
              final bio = (user?.bio.isNotEmpty ?? false)
                  ? user!.bio
                  : 'Bio henüz eklenmedi';
              final avatarImage = (user?.photoUrl.isNotEmpty ?? false)
                  ? NetworkImage(user!.photoUrl)
                  : null;

              Future<void> createStoryFromCamera({
                required ImageSource source,
                required bool isVideo,
              }) async {
                if (_isStoryUploading) return;
                final messenger = ScaffoldMessenger.of(context);

                XFile? mediaFile;
                if (isVideo) {
                  mediaFile = await _imagePicker.pickVideo(source: source);
                } else {
                  mediaFile = await _imagePicker.pickImage(source: source);
                }

                if (mediaFile == null) return;

                if (!mounted) return;
                setState(() => _isStoryUploading = true);

                try {
                  final String draftStoryId = DateTime.now()
                      .millisecondsSinceEpoch
                      .toString();
                  final String mediaUrl = await _storageService
                      .uploadStoryMedia(
                        file: mediaFile,
                        userId: currentUser.uid,
                        storyId: draftStoryId,
                      );

                  await _databaseService.createStory(
                    userId: currentUser.uid,
                    mediaUrl: mediaUrl,
                    mediaType: isVideo ? 'video' : 'image',
                  );

                  if (!mounted) return;
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('Story paylaşıldı'),
                      backgroundColor: Colors.green,
                    ),
                  );
                } catch (e) {
                  if (!mounted) return;
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(e.toString()),
                      backgroundColor: const Color(0xFFD81B3A),
                    ),
                  );
                } finally {
                  if (mounted) {
                    setState(() => _isStoryUploading = false);
                  }
                }
              }

              void openStoryCaptureMenu() {
                showModalBottomSheet<void>(
                  context: context,
                  builder: (context) {
                    return SafeArea(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ListTile(
                            leading: const Icon(Icons.photo_camera),
                            title: const Text('Fotoğraf Story'),
                            onTap: () {
                              Navigator.of(context).pop();
                              createStoryFromCamera(
                                source: ImageSource.camera,
                                isVideo: false,
                              );
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.videocam),
                            title: const Text('Video Story'),
                            onTap: () {
                              Navigator.of(context).pop();
                              createStoryFromCamera(
                                source: ImageSource.camera,
                                isVideo: true,
                              );
                            },
                          ),
                        ],
                      ),
                    );
                  },
                );
              }

              Future<void> openOwnStoryIfExists() async {
                final navigator = Navigator.of(context);
                final messenger = ScaffoldMessenger.of(context);
                try {
                  final stories = await _databaseService.getActiveStoriesOnce(
                    currentUser.uid,
                  );
                  if (!mounted) return;

                  if (stories.isNotEmpty) {
                    await navigator.push(
                      MaterialPageRoute(
                        builder: (_) => StoryViewerPage(
                          username: username,
                          stories: stories,
                          canDeleteStories: true,
                          onDeleteStory: (story) async {
                            final storyId = (story['id'] ?? '').toString();
                            final mediaUrl = (story['mediaUrl'] ?? '')
                                .toString();
                            await _databaseService.deleteStory(
                              storyId: storyId,
                              userId: currentUser.uid,
                            );
                            if (mediaUrl.isNotEmpty) {
                              try {
                                await _storageService.deleteFileByUrl(mediaUrl);
                              } catch (_) {}
                            }
                          },
                        ),
                      ),
                    );
                    return;
                  }

                  openStoryCaptureMenu();
                } catch (e) {
                  if (!mounted) return;
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(e.toString()),
                      backgroundColor: const Color(0xFFD81B3A),
                    ),
                  );
                }
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    margin: const EdgeInsets.fromLTRB(
                      AppSizes.md,
                      AppSizes.md2 - 2,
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
                        color: const Color(0xFFD81B3A).withValues(alpha: 0.35),
                        width: 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(
                            0xFFD81B3A,
                          ).withValues(alpha: 0.12),
                          blurRadius: 20,
                          spreadRadius: 0.5,
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      username,
                                      style: textTheme.titleLarge?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.2,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  UserRoleBadges(user: user, iconSize: 16),
                                ],
                              ),
                            ),
                            Row(
                              children: [
                                IconButton(
                                  tooltip: 'Create',
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => CreatePostPage(
                                          userId: currentUser.uid,
                                        ),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.add_box_outlined),
                                ),
                                IconButton(
                                  tooltip: 'Menu',
                                  onPressed: () => _openSettingsMenu(context),
                                  icon: const Icon(Icons.menu),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Semantics(
                              label: 'Your profile picture',
                              child: StreamBuilder<List<Map<String, dynamic>>>(
                                stream: _databaseService.getActiveStories(
                                  currentUser.uid,
                                ),
                                builder: (context, storySnapshot) {
                                  final hasActiveStory =
                                      (storySnapshot.data?.isNotEmpty ?? false);

                                  return Stack(
                                    children: [
                                      GestureDetector(
                                        onTap: _isStoryUploading
                                            ? null
                                            : openOwnStoryIfExists,
                                        child: Container(
                                          padding: const EdgeInsets.all(2.5),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: hasActiveStory
                                                  ? const Color(0xFFD81B3A)
                                                  : colorScheme.outline
                                                        .withValues(
                                                          alpha: 0.24,
                                                        ),
                                              width: 2.8,
                                            ),
                                          ),
                                          child: CircleAvatar(
                                            radius: AppSizes.avatarLg,
                                            backgroundColor: avatarImage == null
                                                ? const Color(0xFFD81B3A)
                                                : null,
                                            backgroundImage: avatarImage,
                                            child: avatarImage == null
                                                ? const Icon(
                                                    Icons.person,
                                                    size: 28,
                                                    color: Colors.white,
                                                  )
                                                : null,
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        right: 0,
                                        bottom: 0,
                                        child: GestureDetector(
                                          onTap: _isStoryUploading
                                              ? null
                                              : openStoryCaptureMenu,
                                          child: Container(
                                            width: 24,
                                            height: 24,
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFD81B3A),
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: isDark
                                                    ? const Color(0xFF0A0A0A)
                                                    : Colors.white,
                                                width: 2,
                                              ),
                                            ),
                                            child: _isStoryUploading
                                                ? const Padding(
                                                    padding: EdgeInsets.all(4),
                                                    child:
                                                        CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                          color: Colors.white,
                                                        ),
                                                  )
                                                : const Icon(
                                                    Icons.add,
                                                    size: 14,
                                                    color: Colors.white,
                                                  ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: AppSizes.lg),
                            Expanded(
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceAround,
                                children: [
                                  ProfileStat(
                                    count: (user?.postCount ?? 0).toString(),
                                    label: 'Posts',
                                  ),
                                  InkWell(
                                    onTap: () => _openFollowList(
                                      profileUserId: currentUser.uid,
                                      type: FollowListType.followers,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 4,
                                      ),
                                      child: StreamBuilder<int>(
                                        stream: _databaseService
                                            .getFollowersCount(currentUser.uid),
                                        builder: (context, snapshot) {
                                          final count =
                                              snapshot.data ??
                                              (user?.followers ?? 0);
                                          return ProfileStat(
                                            count: count.toString(),
                                            label: 'Followers',
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () => _openFollowList(
                                      profileUserId: currentUser.uid,
                                      type: FollowListType.following,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 4,
                                      ),
                                      child: StreamBuilder<int>(
                                        stream: _databaseService
                                            .getFollowingCount(currentUser.uid),
                                        builder: (context, snapshot) {
                                          final count =
                                              snapshot.data ??
                                              (user?.following ?? 0);
                                          return ProfileStat(
                                            count: count.toString(),
                                            label: 'Following',
                                          );
                                        },
                                      ),
                                    ),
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
                            displayName,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                        if (bio.trim().isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              bio,
                              style: textTheme.bodyMedium?.copyWith(
                                height: 1.4,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => EditProfilePage(
                                        userId: currentUser.uid,
                                        initialUsername: username,
                                        initialDisplayName:
                                            user?.displayName ?? '',
                                        initialBio: user?.bio ?? '',
                                        initialPhotoUrl: user?.photoUrl ?? '',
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
                                ),
                                child: const Text('Edit Profile'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _openShareProfileSheet(
                                  currentUserId: currentUser.uid,
                                  profileUserId: currentUser.uid,
                                  profileUsername: username,
                                  profilePhotoUrl:
                                      user?.photoUrl.isNotEmpty ?? false
                                      ? user!.photoUrl
                                      : null,
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(
                                    color: const Color(
                                      0xFFD81B3A,
                                    ).withValues(alpha: 0.55),
                                  ),
                                  minimumSize: const Size.fromHeight(42),
                                ),
                                child: const Text('Share Profile'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: () {
                                setState(() {
                                  _showPeopleYouMayKnow =
                                      !_showPeopleYouMayKnow;
                                });
                              },
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(44, 42),
                                padding: EdgeInsets.zero,
                                side: BorderSide(
                                  color: const Color(
                                    0xFFD81B3A,
                                  ).withValues(alpha: 0.55),
                                ),
                              ),
                              child: Icon(
                                _showPeopleYouMayKnow
                                    ? Icons.person_remove_alt_1
                                    : Icons.person_add_alt_1,
                                size: 18,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (_showPeopleYouMayKnow)
                    _buildPeopleYouMayKnowSection(currentUser.uid),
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
                        _buildUserPostsGrid(
                          userId: currentUser.uid,
                          username: username,
                          currentUserId: currentUser.uid,
                        ),
                        _buildUserVideoPostsTab(userId: currentUser.uid),
                        _buildTaggedPostsGrid(
                          profileUserId: currentUser.uid,
                          currentUserId: currentUser.uid,
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildPeopleYouMayKnowSection(String currentUserId) {
    return FutureBuilder<List<UserModel>>(
      future: _databaseService.getPeopleYouMayKnow(currentUserId, limit: 10),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox.shrink();
        }
        if (snapshot.hasError) {
          return const SizedBox.shrink();
        }

        final suggestions = snapshot.data ?? <UserModel>[];
        if (suggestions.isEmpty) {
          return const SizedBox.shrink();
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: AppSizes.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSizes.md),
                child: Text(
                  'Tanıyor olabileceğin kişiler',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 138,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: AppSizes.md),
                  itemCount: suggestions.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final suggestedUser = suggestions[index];
                    final username = suggestedUser.username.isNotEmpty
                        ? suggestedUser.username
                        : suggestedUser.displayName;
                    final isLoading = _suggestFollowLoadingUserIds.contains(
                      suggestedUser.uid,
                    );

                    return Container(
                      width: 190,
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? const Color(0xFF0A0A0A)
                            : const Color(0xFFF6F7FB),
                        border: Border.all(
                          color: const Color(
                            0xFFD81B3A,
                          ).withValues(alpha: 0.36),
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          GestureDetector(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => UserProfilePage(
                                    username: username,
                                    userId: suggestedUser.uid,
                                    avatarUrl: suggestedUser.photoUrl,
                                  ),
                                ),
                              );
                            },
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor:
                                      suggestedUser.photoUrl.isEmpty
                                      ? const Color(0xFFD81B3A)
                                      : null,
                                  backgroundImage:
                                      suggestedUser.photoUrl.isNotEmpty
                                      ? NetworkImage(suggestedUser.photoUrl)
                                      : null,
                                  child: suggestedUser.photoUrl.isEmpty
                                      ? const Icon(
                                          Icons.person,
                                          size: 18,
                                          color: Colors.white,
                                        )
                                      : null,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '@$username',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: isLoading
                                  ? null
                                  : () => _followSuggestedUser(
                                      currentUserId: currentUserId,
                                      targetUserId: suggestedUser.uid,
                                    ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFD81B3A),
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(38),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: isLoading
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('Takip Et'),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildUserVideoPostsTab({required String userId}) {
    return StreamBuilder<List<PostModel>>(
      stream: _databaseService.getUserPosts(userId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Videolar yüklenemedi: ${snapshot.error}',
              textAlign: TextAlign.center,
            ),
          );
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
            final videoPost = videos[index];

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
                    videoUrl: videoPost.effectivePlaybackUrl.isNotEmpty
                        ? videoPost.effectivePlaybackUrl
                        : videoPost.imageUrl,
                    thumbnailUrl: videoPost.effectivePosterUrl,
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

  Widget _buildUserPostsGrid({
    required String userId,
    required String username,
    required String currentUserId,
  }) {
    return StreamBuilder<List<PostModel>>(
      stream: _databaseService.getUserPosts(userId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Postlar yüklenemedi: ${snapshot.error}',
              textAlign: TextAlign.center,
            ),
          );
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

  Widget _buildTaggedPostsGrid({
    required String profileUserId,
    required String currentUserId,
  }) {
    return StreamBuilder<List<PostModel>>(
      stream: _databaseService.getTaggedPosts(profileUserId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Etiketlenen postlar yüklenemedi: ${snapshot.error}',
              textAlign: TextAlign.center,
            ),
          );
        }

        final posts = snapshot.data ?? <PostModel>[];
        if (posts.isEmpty) {
          return const Center(child: Text('Henüz etiketlendiğin post yok'));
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
                final owner = await _databaseService.getUser(post.userId);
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
