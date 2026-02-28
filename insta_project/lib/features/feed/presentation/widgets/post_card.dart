import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../models/user_model.dart';
import '../../../../services/database_service.dart';
import '../../../../shared/widgets/network_video_player.dart';
import '../../../../shared/widgets/story_aware_avatar.dart';
import '../../../../shared/widgets/video_cover_image.dart';
import 'comments_bottom_sheet.dart';
import 'mention_text.dart';

class PostCard extends StatefulWidget {
  const PostCard({
    super.key,
    required this.username,
    required this.caption,
    required this.likeCount,
    required this.commentCount,
    required this.timeAgo,
    required this.imagePaths,
    this.imageUrls = const [],
    this.previewImageUrls = const [],
    this.postId,
    this.currentUserId,
    this.postOwnerId,
    this.mediaType = 'image',
    this.thumbnailUrl,
    this.onOpenPost,
    this.onOpenReel,
    this.onOpenUserProfile,
    this.onNotInterested,
    this.location,
    this.avatarUrl,
  });

  final String username;
  final String caption;
  final int likeCount;
  final int commentCount;
  final String timeAgo;
  final String? location;
  final List<String> imagePaths;
  final List<String> imageUrls;
  final List<String> previewImageUrls;
  final String? postId;
  final String? currentUserId;
  final String? postOwnerId;
  final String mediaType;
  final String? thumbnailUrl;
  final VoidCallback? onOpenPost;
  final VoidCallback? onOpenReel;
  final VoidCallback? onOpenUserProfile;
  final VoidCallback? onNotInterested;
  final String? avatarUrl;

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  static const int _maxCaptionLength = 50;
  final DatabaseService _databaseService = DatabaseService();
  late final PageController _pageController;
  int _currentPage = 0;
  bool? _isLikedOverride;
  late int _displayLikeCount;
  bool _isLikeAnimating = false;
  bool _isLikeUpdating = false;
  bool _isSaveUpdating = false;
  bool _isPostActionLoading = false;
  late String _displayCaption;
  int get _safeCommentCount => widget.commentCount < 0 ? 0 : widget.commentCount;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _displayLikeCount = widget.likeCount;
    _displayCaption = widget.caption;
  }

  @override
  void didUpdateWidget(covariant PostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isLikeUpdating &&
        _isLikedOverride == null &&
        oldWidget.likeCount != widget.likeCount) {
      _displayLikeCount = widget.likeCount;
    }
    if (oldWidget.caption != widget.caption) {
      _displayCaption = widget.caption;
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _openComments() async {
    if (!mounted) return;
    final postId = widget.postId;
    final currentUserId = widget.currentUserId;
    if (postId == null ||
        postId.isEmpty ||
        currentUserId == null ||
        currentUserId.isEmpty) {
      widget.onOpenPost?.call();
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SizedBox(
        height: MediaQuery.of(sheetContext).size.height * 0.78,
        child: CommentsBottomSheet(
          postId: postId,
          currentUserId: currentUserId,
          initialCount: _safeCommentCount,
        ),
      ),
    );
  }

  Future<void> _handleMediaTap({
    required List<String> displayImages,
    required int pageCount,
  }) async {
    if (widget.mediaType == 'video' && widget.onOpenReel != null) {
      final safeIndex = _currentPage.clamp(0, pageCount - 1);
      final videoUrl = displayImages[safeIndex];
      if (videoUrl.startsWith('http://') || videoUrl.startsWith('https://')) {
        try {
          await NetworkVideoPlayer.prefetch(
            videoUrl,
          ).timeout(const Duration(milliseconds: 260));
        } catch (_) {
          // Prefetch best-effort; navigation should not be blocked by errors.
        }
      }
      widget.onOpenReel?.call();
      return;
    }
    widget.onOpenPost?.call();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final rawImages = widget.previewImageUrls.isNotEmpty
        ? widget.previewImageUrls
        : widget.imageUrls.isNotEmpty
            ? widget.imageUrls
            : widget.imagePaths;
    final displayImages = rawImages.isEmpty ? const <String>[''] : rawImages;
    final pageCount = displayImages.length;
    final canManagePost =
        widget.postId != null &&
        widget.postId!.isNotEmpty &&
        widget.currentUserId != null &&
        widget.currentUserId!.isNotEmpty &&
        widget.postOwnerId != null &&
        widget.postOwnerId == widget.currentUserId;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final imageHeight = Responsive.isExpanded(screenWidth)
        ? 460.0
        : Responsive.isMedium(screenWidth)
        ? 400.0
        : 360.0;

    return RepaintBoundary(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
        ListTile(
          onTap: widget.onOpenUserProfile,
          leading: Semantics(
            label: '${widget.username} profile photo',
            child: StoryAwareAvatar(
              userId: widget.postOwnerId ?? '',
              username: widget.username,
              avatarUrl: widget.avatarUrl,
              radius: 20,
              onTapNoStory: widget.onOpenUserProfile,
            ),
          ),
          title: Text(widget.username, style: textTheme.titleMedium),
          subtitle: widget.location != null
              ? Text(widget.location!, style: textTheme.bodySmall)
              : null,
          trailing: canManagePost
              ? PopupMenuButton<String>(
                  onSelected: (value) async {
                    if (value == 'edit') {
                      await _showEditCaptionDialog();
                    } else if (value == 'delete') {
                      await _confirmDeletePost();
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem<String>(
                      value: 'edit',
                      child: Text('Açıklamayı Düzenle'),
                    ),
                    PopupMenuItem<String>(
                      value: 'delete',
                      child: Text('Postu Sil'),
                    ),
                  ],
                  icon: const Icon(Icons.more_horiz),
                )
              : PopupMenuButton<String>(
                  tooltip: 'More options',
                  onSelected: (value) async {
                    if (value == 'not_interested') {
                      await _handleNotInterested();
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem<String>(
                      value: 'not_interested',
                      child: Text('İlgilenmiyorum'),
                    ),
                  ],
                  icon: const Icon(Icons.more_horiz),
                ),
        ),
        Semantics(
          button: true,
          label: '${widget.username} post image',
          hint: 'Opens post detail page',
          child: GestureDetector(
            onTap: () => _handleMediaTap(
              displayImages: displayImages,
              pageCount: pageCount,
            ),
            child: SizedBox(
              height: imageHeight,
              child: Stack(
                children: [
                  PageView.builder(
                    controller: _pageController,
                    itemCount: pageCount,
                    onPageChanged: (index) =>
                        setState(() => _currentPage = index),
                    itemBuilder: (context, index) {
                      return Container(
                        color: AppColors.imagePlaceholder,
                        child: _buildPostImage(
                          imagePath: displayImages[index],
                          index: index,
                          pageCount: pageCount,
                          textTheme: textTheme,
                        ),
                      );
                    },
                  ),
                  Positioned(
                    right: AppSizes.md2,
                    top: AppSizes.md2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSizes.sm,
                        vertical: AppSizes.xs,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.overlay,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${_currentPage + 1}/$pageCount',
                        style: textTheme.bodySmall?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSizes.md2,
            vertical: AppSizes.md2 - 2,
          ),
          child: _buildActions(context, pageCount),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSizes.md2,
            vertical: AppSizes.sm2,
          ),
          child: _displayCaption.trim().isEmpty
              ? const SizedBox.shrink()
              : MentionText(
                  text: _displayCaption,
                  style: textTheme.bodyMedium,
                  currentUserId: widget.currentUserId,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                ),
        ),
        if (_displayCaption.trim().isEmpty)
          const SizedBox(height: AppSizes.sm2)
        else
          const SizedBox(height: AppSizes.xs),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSizes.md2),
          child: Text(
            widget.timeAgo,
            style: textTheme.bodySmall?.copyWith(color: AppColors.mutedText),
          ),
        ),
        const SizedBox(height: AppSizes.lg - AppSizes.sm2),
        ],
      ),
    );
  }

  Widget _buildActions(BuildContext context, int pageCount) {
    final hasLikeBackend =
        widget.postId != null &&
        widget.postId!.isNotEmpty &&
        widget.currentUserId != null &&
        widget.currentUserId!.isNotEmpty;

    if (!hasLikeBackend) {
      final isLiked = _isLikedOverride ?? false;
      return _buildActionStack(
        isLiked: isLiked,
        pageCount: pageCount,
        onLikeTap: _isLikeUpdating
            ? null
            : () => _toggleLikeWithBackend(currentLiked: isLiked),
      );
    }

    return StreamBuilder<bool>(
      stream: _databaseService.isPostLiked(
        widget.postId!,
        widget.currentUserId!,
      ),
      builder: (context, snapshot) {
        final streamIsLiked = snapshot.data ?? false;
        final effectiveIsLiked = _isLikedOverride ?? streamIsLiked;
        return _buildActionStack(
          isLiked: effectiveIsLiked,
          pageCount: pageCount,
          onLikeTap: _isLikeUpdating
              ? null
              : () => _toggleLikeWithBackend(currentLiked: effectiveIsLiked),
        );
      },
    );
  }

  Widget _buildActionStack({
    required bool isLiked,
    required int pageCount,
    required VoidCallback? onLikeTap,
  }) {
    final countStyle = Theme.of(context).textTheme.labelMedium?.copyWith(
      fontWeight: FontWeight.w700,
    );

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Align(
          alignment: Alignment.topLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildIconWithCount(
                count: _displayLikeCount,
                countStyle: countStyle,
                icon: Semantics(
                  button: true,
                  toggled: isLiked,
                  label: isLiked ? 'Unlike post' : 'Like post',
                  child: AnimatedScale(
                    scale: _isLikeAnimating ? 1.25 : 1.0,
                    duration: const Duration(milliseconds: 170),
                    curve: Curves.easeOutBack,
                    child: IconButton(
                      tooltip: 'Like post',
                      onPressed: onLikeTap,
                      icon: Icon(
                        isLiked ? Icons.favorite : Icons.favorite_border,
                        color: isLiked ? Colors.red : null,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              _buildIconWithCount(
                count: _safeCommentCount,
                countStyle: countStyle,
                icon: IconButton(
                  tooltip: 'Open comments',
                  onPressed: _openComments,
                  icon: const Icon(Icons.chat_bubble_outline),
                ),
              ),
              const SizedBox(width: 4),
              _buildIconWithoutCount(
                icon: IconButton(
                  tooltip: 'Share post',
                  onPressed: _sharePost,
                  icon: const Icon(Icons.send_outlined),
                ),
                countStyle: countStyle,
              ),
            ],
          ),
        ),
        if (pageCount > 1)
          Align(
            alignment: Alignment.topCenter,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(
                pageCount,
                (index) => AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.symmetric(
                    horizontal: AppSizes.xs / 2,
                  ),
                  width: _currentPage == index ? 8 : 6,
                  height: _currentPage == index ? 8 : 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _currentPage == index
                        ? AppColors.activeIndicator
                        : AppColors.imagePlaceholderDark,
                  ),
                ),
              ),
            ),
          ),
        Align(
          alignment: Alignment.topRight,
          child: _buildSaveButton(),
        ),
      ],
    );
  }

  Widget _buildIconWithCount({
    required Widget icon,
    required int count,
    required TextStyle? countStyle,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        Text(
          '$count',
          style: countStyle,
        ),
      ],
    );
  }

  Widget _buildIconWithoutCount({
    required Widget icon,
    required TextStyle? countStyle,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        Text(
          ' ',
          style: countStyle,
        ),
      ],
    );
  }

  Widget _buildSaveButton() {
    final hasSaveBackend =
        widget.postId != null &&
        widget.postId!.isNotEmpty &&
        widget.currentUserId != null &&
        widget.currentUserId!.isNotEmpty;

    if (!hasSaveBackend) {
      return const Tooltip(
        message: 'Save post',
        child: Icon(Icons.bookmark_border),
      );
    }

    return StreamBuilder<bool>(
      stream: _databaseService.isPostSaved(widget.postId!, widget.currentUserId!),
      builder: (context, snapshot) {
        final isSaved = snapshot.data ?? false;
        return IconButton(
          tooltip: isSaved ? 'Kaydı kaldır' : 'Postu kaydet',
          onPressed: _isSaveUpdating
              ? null
              : () => _toggleSaveWithBackend(currentSaved: isSaved),
          icon: Icon(isSaved ? Icons.bookmark : Icons.bookmark_border),
        );
      },
    );
  }

  Widget _buildPostImage({
    required String imagePath,
    required int index,
    required int pageCount,
    required TextTheme textTheme,
  }) {
    if (widget.mediaType == 'video') {
      if (imagePath.startsWith('http://') || imagePath.startsWith('https://')) {
        return Stack(
          fit: StackFit.expand,
          children: [
            VideoCoverImage(
              videoUrl: imagePath,
              thumbnailUrl: widget.thumbnailUrl,
              fit: BoxFit.cover,
            ),
            const Positioned(
              right: 10,
              bottom: 10,
              child: Icon(
                Icons.play_circle_fill_rounded,
                color: Colors.white70,
                size: 28,
              ),
            ),
          ],
        );
      }
      return Container(
        color: Colors.black87,
        alignment: Alignment.center,
        child: const Icon(Icons.videocam_off_outlined, color: Colors.white70),
      );
    }

    final isNetworkImage =
        imagePath.startsWith('http://') || imagePath.startsWith('https://');

    if (isNetworkImage) {
      return Semantics(
        label: '${widget.username} post image ${index + 1} of $pageCount',
        child: CachedNetworkImage(
          imageUrl: imagePath,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          memCacheWidth: 1080,
          memCacheHeight: 1080,
          filterQuality: FilterQuality.low,
          placeholder: (context, url) => Container(
            color: index.isEven
                ? AppColors.imagePlaceholder
                : AppColors.imagePlaceholderDark,
          ),
          errorWidget: (context, url, error) => Container(
            color: index.isEven
                ? AppColors.imagePlaceholder
                : AppColors.imagePlaceholderDark,
            alignment: Alignment.center,
            child: Text(
              'Image ${index + 1}',
              style: textTheme.titleLarge?.copyWith(
                fontSize: 24,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ),
      );
    }

    return Image.asset(
      imagePath,
      semanticLabel: '${widget.username} post image ${index + 1} of $pageCount',
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (context, error, stackTrace) => Container(
        color: index.isEven
            ? AppColors.imagePlaceholder
            : AppColors.imagePlaceholderDark,
        alignment: Alignment.center,
        child: Text(
          'Image ${index + 1}',
          style: textTheme.titleLarge?.copyWith(
            fontSize: 24,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Future<void> _toggleLikeWithBackend({required bool currentLiked}) async {
    final messenger = ScaffoldMessenger.of(context);
    final targetLiked = !currentLiked;
    final hasLikeBackend =
        widget.postId != null &&
        widget.postId!.isNotEmpty &&
        widget.currentUserId != null &&
        widget.currentUserId!.isNotEmpty;

    setState(() {
      _isLikedOverride = targetLiked;
      _displayLikeCount += targetLiked ? 1 : -1;
      _isLikeAnimating = true;
      _isLikeUpdating = true;
    });
    Future<void>.delayed(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      setState(() => _isLikeAnimating = false);
    });

    if (!hasLikeBackend) {
      if (!mounted) return;
      setState(() => _isLikeUpdating = false);
      return;
    }

    try {
      if (targetLiked) {
        await _databaseService.likePost(widget.postId!, widget.currentUserId!);
      } else {
        await _databaseService.unlikePost(
          widget.postId!,
          widget.currentUserId!,
        );
      }
      if (!mounted) return;
      setState(() {
        _isLikeUpdating = false;
        _isLikedOverride = targetLiked;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _displayLikeCount += targetLiked ? -1 : 1;
        _isLikedOverride = currentLiked;
        _isLikeUpdating = false;
      });
      messenger.showSnackBar(
        SnackBar(
          content: Text('Beğeni işlemi başarısız: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _sharePost() async {
    final currentUserId = widget.currentUserId;
    final postId = widget.postId;
    if (currentUserId == null ||
        currentUserId.isEmpty ||
        postId == null ||
        postId.isEmpty) {
      return;
    }

    final mediaCandidates = widget.imageUrls.isNotEmpty
        ? widget.imageUrls
        : widget.imagePaths;
    final mediaUrl = mediaCandidates.firstWhere(
      (url) => url.startsWith('http://') || url.startsWith('https://'),
      orElse: () => '',
    );
    if (mediaUrl.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bu post DM üzerinden paylaşılamadı')),
      );
      return;
    }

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
                              future: _databaseService.getUsersByIds(followedIds),
                              builder: (context, usersSnapshot) {
                                if (usersSnapshot.connectionState ==
                                    ConnectionState.waiting) {
                                  return const Center(
                                    child: CircularProgressIndicator(),
                                  );
                                }

                                final users = (usersSnapshot.data ?? <UserModel>[])
                                    .where((u) => u.uid != currentUserId)
                                    .where((u) {
                                      if (searchQuery.isEmpty) return true;
                                      final username = u.username.toLowerCase();
                                      final displayName =
                                          u.displayName.toLowerCase();
                                      return username.contains(searchQuery) ||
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
                                        backgroundImage: avatarUrl != null
                                            ? NetworkImage(avatarUrl)
                                            : null,
                                        child: avatarUrl == null
                                            ? const Icon(Icons.person_outline)
                                            : null,
                                      ),
                                      title: Text(user.username),
                                      subtitle: Text(user.displayName),
                                      onTap: () async {
                                        final messenger =
                                            ScaffoldMessenger.of(this.context);
                                        try {
                                          final threadId =
                                              await _databaseService
                                                  .getOrCreateDmThread(
                                            currentUserId: currentUserId,
                                            otherUserId: user.uid,
                                          );
                                          await _databaseService.sendDmPostMessage(
                                            threadId: threadId,
                                            senderId: currentUserId,
                                            postId: postId,
                                            postOwnerId:
                                                (widget.postOwnerId ?? '').trim(),
                                            postOwnerUsername: widget.username,
                                            mediaType: widget.mediaType,
                                            mediaUrl: mediaUrl,
                                            thumbnailUrl:
                                                (widget.thumbnailUrl ?? '').trim(),
                                            caption: widget.caption,
                                          );
                                          if (!mounted) return;
                                          Navigator.of(this.context).pop();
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

  Future<void> _toggleSaveWithBackend({required bool currentSaved}) async {
    final postId = widget.postId;
    final currentUserId = widget.currentUserId;
    if (postId == null || currentUserId == null) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isSaveUpdating = true);

    try {
      if (currentSaved) {
        await _databaseService.unsavePost(postId, currentUserId);
      } else {
        await _databaseService.savePost(postId, currentUserId);
      }
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            currentSaved ? 'Kayıtlardan kaldırıldı' : 'Post kaydedildi',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text('Kaydetme işlemi başarısız: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaveUpdating = false);
    }
  }

  Future<void> _showEditCaptionDialog() async {
    final postId = widget.postId;
    final currentUserId = widget.currentUserId;
    if (postId == null || currentUserId == null) return;

    final controller = TextEditingController(text: _displayCaption);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Açıklamayı Düzenle'),
        content: TextField(
          controller: controller,
          maxLength: _maxCaptionLength,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Yeni açıklama',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );

    if (!mounted || result == null) return;
    final newCaption = result.trim();
    if (newCaption.length > _maxCaptionLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Açıklama en fazla 50 karakter olabilir'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (newCaption == _displayCaption.trim()) return;

    setState(() => _isPostActionLoading = true);
    try {
      await _databaseService.updatePostCaption(
        postId: postId,
        userId: currentUserId,
        caption: newCaption,
      );
      if (!mounted) return;
      setState(() => _displayCaption = newCaption);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Açıklama güncellendi')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _isPostActionLoading = false);
    }
  }

  Future<void> _confirmDeletePost() async {
    if (_isPostActionLoading) return;
    final postId = widget.postId;
    final currentUserId = widget.currentUserId;
    if (postId == null || currentUserId == null) return;

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Postu Sil'),
        content: const Text(
          'Bu post kalıcı olarak silinecek. Devam edilsin mi?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );

    if (!mounted || shouldDelete != true) return;

    setState(() => _isPostActionLoading = true);
    try {
      await _databaseService.deletePost(postId, currentUserId);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Post silindi')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
      setState(() => _isPostActionLoading = false);
    }
  }

  Future<void> _handleNotInterested() async {
    if (_isPostActionLoading) return;
    final postId = widget.postId;
    final currentUserId = widget.currentUserId;
    if (postId == null || currentUserId == null) return;

    setState(() => _isPostActionLoading = true);
    try {
      await _databaseService.trackPostBehaviorSignal(
        userId: currentUserId,
        postId: postId,
        signalType: 'hide',
      );
      await _databaseService.trackFeedEvent(
        userId: currentUserId,
        eventType: 'not_interested',
        postId: postId,
        targetUserId: widget.postOwnerId,
        source: 'home_feed',
      );
      if (!mounted) return;
      widget.onNotInterested?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bu içerik gizlendi')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _isPostActionLoading = false);
    }
  }
}
