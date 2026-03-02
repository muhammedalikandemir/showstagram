import 'dart:async';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../../models/post_model.dart';
import '../../../../models/user_model.dart';
import '../../../../services/admin_service.dart';
import '../../../../services/database_service.dart';
import '../../../../shared/widgets/gothic_action_icons.dart';
import '../../../../shared/widgets/user_role_badges.dart';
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
    this.isTabActive = true,
  });

  final List<PostModel>? initialReels;
  final int initialIndex;
  final bool openedFromUserProfile;
  final String? sourceProfileUserId;
  final bool isTabActive;

  @override
  State<ReelsPage> createState() => _ReelsPageState();
}

class _ReelsPageState extends State<ReelsPage>
    with SingleTickerProviderStateMixin {
  late final PageController _pageController;
  bool _isMuted = false;
  int _currentReelIndex = 0;
  DateTime? _currentReelStartedAt;

  // Pagination state
  List<PostModel> _reels = [];
  bool _loading = false;
  bool _hasMore = true;
  DocumentSnapshot? _lastReelDocument;
  int _prefetchToken = 0;
  bool _canModerateReels = false;
  late final AnimationController _actionFxController;
  final Map<String, bool> _savedOverrides = <String, bool>{};
  final Set<String> _saveUpdatingPostIds = <String>{};
  final Map<String, Future<UserModel?>> _userFutureCache =
      <String, Future<UserModel?>>{};

  static final DatabaseService _databaseService = DatabaseService();
  static final AdminService _adminService = AdminService();

  @override
  void initState() {
    super.initState();
    _currentReelIndex = widget.initialIndex < 0 ? 0 : widget.initialIndex;
    _pageController = PageController(initialPage: _currentReelIndex);
    _actionFxController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    _loadModerationAccess();
    if (widget.initialReels != null) {
      _reels = List.from(widget.initialReels!);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _reels.isEmpty) return;
        final safeIndex = _currentReelIndex.clamp(0, _reels.length - 1);
        _onReelBecameVisible(safeIndex);
      });
    } else {
      _loadReels();
    }
  }

  Future<void> _loadModerationAccess() async {
    try {
      final canModerate = await _adminService.isAdmin();
      if (!mounted) return;
      setState(() => _canModerateReels = canModerate);
    } catch (_) {
      if (!mounted) return;
      setState(() => _canModerateReels = false);
    }
  }

  Future<void> _loadReels() async {
    const int limitForLoad = 10;
    if (_loading || !_hasMore) return;
    setState(() => _loading = true);
    try {
      final page = await _databaseService.getReelPostsPage(
        lastDocument: _lastReelDocument,
        limit: limitForLoad,
      );
      final fetchedPosts = page.posts;
      final currentUserId = FirebaseAuth.instance.currentUser?.uid;
      final posts = currentUserId == null
          ? fetchedPosts
          : await _databaseService.rankPostsForUser(
              userId: currentUserId,
              posts: fetchedPosts,
              limit: fetchedPosts.length,
            );
      if (!mounted) return;
      final existingIds = _reels.map((p) => p.postId).toSet();
      var addedCount = 0;
      var shouldContinueLoading = false;
      setState(() {
        for (final p in posts) {
          if (!existingIds.contains(p.postId)) {
            _reels.add(p);
            existingIds.add(p.postId);
            addedCount++;
          }
        }
        _lastReelDocument = page.lastDocument ?? _lastReelDocument;
        _hasMore = page.hasMore;
        shouldContinueLoading = addedCount == 0 && _hasMore;
        _loading = false;
      });
      if (shouldContinueLoading) {
        unawaited(Future<void>.delayed(const Duration(milliseconds: 10), () {
          if (mounted) _loadReels();
        }));
      }
      if (_currentReelStartedAt == null && _reels.isNotEmpty) {
        final safeIndex = _currentReelIndex.clamp(0, _reels.length - 1);
        _onReelBecameVisible(safeIndex);
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onReelBecameVisible(int index) {
    if (index < 0 || index >= _reels.length) return;
    _currentReelIndex = index;
    _currentReelStartedAt = DateTime.now();

    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) return;
    _databaseService.trackPostBehaviorSignal(
      userId: currentUserId,
      postId: _reels[index].postId,
      signalType: 'open',
    );
  }

  Future<UserModel?> _getUserFuture(String userId) {
    return _userFutureCache.putIfAbsent(
      userId,
      () => _databaseService.getUser(userId),
    );
  }

  void _prefetchAround(int index) {
    if (_reels.isEmpty) return;
    final nextIndexes = <int>[index + 1, index + 2];
    for (final i in nextIndexes) {
      if (i >= 0 && i < _reels.length) {
        final reel = _reels[i];
        if (!reel.isReadyForPlayback) continue;
        final url = reel.effectivePlaybackUrl;
        if (url.isEmpty) continue;
        unawaited(NetworkVideoPlayer.prefetch(url));
      }
    }
  }

  void _schedulePrefetchFrom(int index) {
    final token = ++_prefetchToken;
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      if (token != _prefetchToken) return;
      if (_currentReelIndex != index) return;
      _prefetchAround(index);
    });
  }

  Future<void> _flushCurrentReelWatchSignal({bool forceSkip = false}) async {
    final startedAt = _currentReelStartedAt;
    if (startedAt == null) return;

    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) {
      _currentReelStartedAt = null;
      return;
    }
    if (_currentReelIndex < 0 || _currentReelIndex >= _reels.length) {
      _currentReelStartedAt = null;
      return;
    }

    final watchMs = DateTime.now().difference(startedAt).inMilliseconds;
    final signalType = forceSkip || watchMs < 2000 ? 'skip' : 'watch';

    await _databaseService.trackPostBehaviorSignal(
      userId: currentUserId,
      postId: _reels[_currentReelIndex].postId,
      signalType: signalType,
      watchMilliseconds: watchMs,
    );
    _currentReelStartedAt = null;
  }

  Future<void> _markNotInterested(PostModel reel, int index) async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) return;

    if (_currentReelIndex == index) {
      await _flushCurrentReelWatchSignal();
    }

    await _databaseService.trackPostBehaviorSignal(
      userId: currentUserId,
      postId: reel.postId,
      signalType: 'hide',
    );

    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _reels.removeWhere((item) => item.postId == reel.postId);
    });

    if (_reels.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Bu içerik gizlendi')),
      );
      return;
    }

    final nextIndex = index >= _reels.length ? _reels.length - 1 : index;
    _currentReelIndex = nextIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pageController.hasClients) return;
      _pageController.jumpToPage(nextIndex);
      _onReelBecameVisible(nextIndex);
    });
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Buna benzer içerikleri daha az göstereceğiz'),
      ),
    );
  }

  Future<void> _deleteReel(PostModel reel, int index) async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) return;
    final canDelete = currentUserId == reel.userId || _canModerateReels;
    if (!canDelete) return;

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Videoyu Sil'),
          content: const Text(
            'Bu video kalıcı olarak silinecek. Devam edilsin mi?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Sil'),
            ),
          ],
        );
      },
    );
    if (shouldDelete != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await _databaseService.deletePost(reel.postId, currentUserId);
      if (!mounted) return;
      setState(() {
        _reels.removeWhere((item) => item.postId == reel.postId);
      });
      if (_reels.isEmpty) {
        messenger.showSnackBar(const SnackBar(content: Text('Video silindi')));
        return;
      }
      final nextIndex = index >= _reels.length ? _reels.length - 1 : index;
      _currentReelIndex = nextIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_pageController.hasClients) return;
        _pageController.jumpToPage(nextIndex);
        _onReelBecameVisible(nextIndex);
      });
      messenger.showSnackBar(const SnackBar(content: Text('Video silindi')));
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _shareReelViaDm({
    required PostModel reel,
    required String currentUserId,
    required String ownerUsername,
  }) async {
    final mediaUrl = reel.imageUrl.trim();
    if (mediaUrl.isEmpty) return;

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
                        'DM ile Paylaş',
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
                                  'Paylaşmak için önce birini takip et',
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
                                          Flexible(child: Text(user.username)),
                                          const SizedBox(width: 6),
                                          UserRoleBadges(
                                            user: user,
                                            iconSize: 16,
                                          ),
                                        ],
                                      ),
                                      subtitle: Text(user.displayName),
                                      onTap: () async {
                                        final navigator = Navigator.of(context);
                                        final messenger = ScaffoldMessenger.of(
                                          context,
                                        );
                                        try {
                                          final threadId =
                                              await _databaseService
                                                  .getOrCreateDmThread(
                                                    currentUserId:
                                                        currentUserId,
                                                    otherUserId: user.uid,
                                                  );
                                          await _databaseService
                                              .sendDmPostMessage(
                                                threadId: threadId,
                                                senderId: currentUserId,
                                                postId: reel.postId,
                                                postOwnerId: reel.userId,
                                                postOwnerUsername:
                                                    ownerUsername,
                                                mediaType: reel.mediaType,
                                                mediaUrl: mediaUrl,
                                                thumbnailUrl: reel.thumbnailUrl,
                                                caption: reel.caption,
                                              );
                                          if (!mounted) return;
                                          navigator.pop();
                                          messenger.showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                '@${user.username} kullanıcısına gönderildi',
                                              ),
                                            ),
                                          );
                                        } catch (e) {
                                          if (!mounted) return;
                                          messenger.showSnackBar(
                                            SnackBar(content: Text('$e')),
                                          );
                                        }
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
  void dispose() {
    _flushCurrentReelWatchSignal();
    _actionFxController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _openComments(PostModel reel) async {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    if (currentUserId == null) return;
    await CommentsBottomSheet.openModal(
      context: context,
      postId: reel.postId,
      currentUserId: currentUserId,
      initialCount: reel.commentCount,
      heightFactor: 0.72,
    );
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
      allowImplicitScrolling: true,
      itemCount: reels.length + (_loading ? 1 : 0),
      onPageChanged: (index) {
        if (mounted) {
          setState(() {
            _currentReelIndex = index;
          });
        }
        _flushCurrentReelWatchSignal();
        if (index < reels.length) {
          _onReelBecameVisible(index);
        }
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
            if (reel.isReadyForPlayback && reel.effectivePlaybackUrl.isNotEmpty)
              NetworkVideoPlayer(
                key: ValueKey<String>(reel.postId),
                videoUrl: reel.effectivePlaybackUrl,
                thumbnailUrl: reel.effectivePosterUrl,
                isPlaybackAllowed:
                    widget.isTabActive && index == _currentReelIndex,
                autoPlay: true,
                looping: true,
                fit: BoxFit.contain,
                muted: _isMuted,
                tapBehavior: NetworkVideoTapBehavior.togglePlay,
                showPlayOverlay: false,
                showMuteBadge: false,
                onInitialized: () {
                  if (!mounted || _currentReelIndex != index) return;
                  _schedulePrefetchFrom(index);
                },
                onMuteChanged: (value) {
                  if (!mounted) return;
                  setState(() => _isMuted = value);
                },
              )
            else
              Stack(
                fit: StackFit.expand,
                children: [
                  if (reel.effectivePosterUrl.isNotEmpty)
                    Image.network(reel.effectivePosterUrl, fit: BoxFit.cover)
                  else
                    Container(color: Colors.black),
                  Container(
                    color: Colors.black45,
                    alignment: Alignment.center,
                    child: const Text(
                      'Video işleniyor...',
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ),
                ],
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: FutureBuilder<UserModel?>(
                future: _getUserFuture(reel.userId),
                builder: (context, userSnapshot) {
                  final username =
                      userSnapshot.data?.username.isNotEmpty == true
                      ? userSnapshot.data!.username
                      : 'user';
                  return Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(2, 2, 2, 2),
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
                                      vertical: 2,
                                      horizontal: 2,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        CircleAvatar(
                                          radius: 14,
                                          backgroundColor:
                                              (userSnapshot
                                                      .data
                                                      ?.photoUrl
                                                      .isNotEmpty ??
                                                  false)
                                              ? null
                                              : const Color(0xFFD81B3A),
                                          backgroundImage:
                                              (userSnapshot
                                                      .data
                                                      ?.photoUrl
                                                      .isNotEmpty ??
                                                  false)
                                              ? NetworkImage(
                                                  userSnapshot.data!.photoUrl,
                                                )
                                              : null,
                                          child:
                                              (userSnapshot
                                                      .data
                                                      ?.photoUrl
                                                      .isNotEmpty ??
                                                  false)
                                              ? null
                                              : const Icon(
                                                  Icons.person,
                                                  size: 16,
                                                  color: Colors.white,
                                                ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          '@$username',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 16,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        UserRoleBadges(
                                          user: userSnapshot.data,
                                          iconSize: 16,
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
                                      color: const Color(0xFFD81B3A),
                                      fontWeight: FontWeight.w700,
                                    ),
                                    hashtagStyle: const TextStyle(
                                      color: Color(0xFFD81B3A),
                                      fontWeight: FontWeight.w700,
                                    ),
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 56,
                          child: Column(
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
                                        final messenger = ScaffoldMessenger.of(
                                          context,
                                        );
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
                                            SnackBar(
                                              content: Text(e.toString()),
                                            ),
                                          );
                                        }
                                      },
                                      icon: _buildReelLikeIcon(
                                        isLiked: isLiked,
                                      ),
                                    );
                                  },
                                )
                              else
                                _buildReelLikeIcon(isLiked: false),
                              StreamBuilder<int>(
                                stream: _databaseService.getPostLikeCount(
                                  reel.postId,
                                ),
                                builder: (context, likeSnapshot) {
                                  final likeCount =
                                      likeSnapshot.data ?? reel.likes;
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
                                    : () => _openComments(reel),
                                icon: _buildReelCommentIcon(),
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
                                onPressed: currentUserId == null
                                    ? null
                                    : () => _shareReelViaDm(
                                        reel: reel,
                                        currentUserId: currentUserId,
                                        ownerUsername: username,
                                      ),
                                icon: _buildReelShareIcon(),
                              ),
                              const SizedBox(height: 8),
                              if (currentUserId != null)
                                StreamBuilder<bool>(
                                  stream: _databaseService.isPostSaved(
                                    reel.postId,
                                    currentUserId,
                                  ),
                                  builder: (context, savedSnapshot) {
                                    final streamSaved =
                                        savedSnapshot.data ?? false;
                                    final isSaved =
                                        _savedOverrides[reel.postId] ??
                                        streamSaved;
                                    final isUpdating = _saveUpdatingPostIds
                                        .contains(reel.postId);
                                    return IconButton(
                                      tooltip: isSaved
                                          ? 'Kaydı kaldır'
                                          : 'Postu kaydet',
                                      onPressed: isUpdating
                                          ? null
                                          : () async {
                                              final messenger =
                                                  ScaffoldMessenger.of(context);
                                              final targetSaved = !isSaved;
                                              setState(() {
                                                _savedOverrides[reel.postId] =
                                                    targetSaved;
                                                _saveUpdatingPostIds.add(
                                                  reel.postId,
                                                );
                                              });
                                              try {
                                                if (targetSaved) {
                                                  await _databaseService
                                                      .savePost(
                                                        reel.postId,
                                                        currentUserId,
                                                      );
                                                  if (mounted) {
                                                    messenger.showSnackBar(
                                                      const SnackBar(
                                                        content: Text(
                                                          'Post kaydedildi',
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                } else {
                                                  await _databaseService
                                                      .unsavePost(
                                                        reel.postId,
                                                        currentUserId,
                                                      );
                                                  if (mounted) {
                                                    messenger.showSnackBar(
                                                      const SnackBar(
                                                        content: Text(
                                                          'Kayıtlardan kaldırıldı',
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                }
                                              } catch (e) {
                                                if (!mounted) return;
                                                setState(() {
                                                  _savedOverrides[reel.postId] =
                                                      isSaved;
                                                });
                                                messenger.showSnackBar(
                                                  SnackBar(
                                                    content: Text(e.toString()),
                                                  ),
                                                );
                                              } finally {
                                                if (mounted) {
                                                  setState(() {
                                                    _saveUpdatingPostIds.remove(
                                                      reel.postId,
                                                    );
                                                  });
                                                }
                                              }
                                            },
                                      icon: _buildReelSaveIcon(
                                        isSaved: isSaved,
                                      ),
                                    );
                                  },
                                )
                              else
                                _buildReelSaveIcon(isSaved: false),
                              const SizedBox(height: 8),
                              IconButton(
                                onPressed: () =>
                                    setState(() => _isMuted = !_isMuted),
                                icon: Icon(
                                  _isMuted ? Icons.volume_off : Icons.volume_up,
                                  color: Colors.white,
                                ),
                              ),
                              PopupMenuButton<String>(
                                icon: const Icon(
                                  Icons.more_horiz,
                                  color: Colors.white,
                                ),
                                onSelected: (value) {
                                  if (value == 'not_interested') {
                                    _markNotInterested(reel, index);
                                  } else if (value == 'delete_reel') {
                                    _deleteReel(reel, index);
                                  }
                                },
                                itemBuilder: (context) {
                                  final items = <PopupMenuEntry<String>>[
                                    const PopupMenuItem<String>(
                                      value: 'not_interested',
                                      child: Text('İlgilenmiyorum'),
                                    ),
                                  ];
                                  if (currentUserId == reel.userId ||
                                      _canModerateReels) {
                                    items.add(
                                      const PopupMenuItem<String>(
                                        value: 'delete_reel',
                                        child: Text('Videoyu Sil'),
                                      ),
                                    );
                                  }
                                  return items;
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildReelLikeIcon({required bool isLiked}) {
    final color = isLiked ? const Color(0xFFD81B3A) : Colors.white;
    return AnimatedBuilder(
      animation: _actionFxController,
      builder: (context, _) {
        final pulse = isLiked
            ? 1.0 +
                  (math
                          .sin(_actionFxController.value * math.pi * 2)
                          .clamp(0, 1) *
                      0.08)
            : 1.0;
        return Transform.scale(
          scale: pulse,
          child: SizedBox(
            width: 30,
            height: 38,
            child: Center(
              child: SizedBox(
                width: 24,
                height: 28,
                child: CustomPaint(
                  painter: AnatomicalHeartPainter(
                    isFilled: isLiked,
                    iconColor: color,
                    beat: _actionFxController.value,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildReelCommentIcon() {
    return AnimatedBuilder(
      animation: _actionFxController,
      builder: (context, _) {
        return SizedBox(
          width: 30,
          height: 38,
          child: Transform.translate(
            offset: const Offset(0, -1.2),
            child: Center(
              child: SizedBox(
                width: 24,
                height: 28,
                child: Transform.scale(
                  scale: 1.3,
                  child: CustomPaint(
                    painter: RazorTonguePainter(
                      progress: _actionFxController.value,
                      strokeColor: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildReelShareIcon() {
    return AnimatedBuilder(
      animation: _actionFxController,
      builder: (context, _) {
        return SizedBox(
          width: 30,
          height: 38,
          child: Center(
            child: SizedBox(
              width: 24,
              height: 28,
              child: Transform.scale(
                scale: 1.3,
                child: CustomPaint(
                  painter: ChainedHandsSharePainter(
                    progress: _actionFxController.value,
                    strokeColor: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildReelSaveIcon({required bool isSaved}) {
    return AnimatedBuilder(
      animation: _actionFxController,
      builder: (context, _) {
        return SizedBox(
          width: 30,
          height: 38,
          child: Center(
            child: SizedBox(
              width: 24,
              height: 28,
              child: CustomPaint(
                painter: SealedBookmarkPainter(
                  isSaved: isSaved,
                  stamp: isSaved ? _actionFxController.value : 0.0,
                  strokeColor: Colors.white,
                ),
              ),
            ),
          ),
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
