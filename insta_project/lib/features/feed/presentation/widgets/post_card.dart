import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../models/user_model.dart';
import '../../../../services/database_service.dart';
import '../../../../shared/widgets/network_video_player.dart';
import '../../../../shared/widgets/story_aware_avatar.dart';
import '../../../../shared/widgets/user_role_badges.dart';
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

class _PostCardState extends State<PostCard>
    with TickerProviderStateMixin {
  static const int _maxCaptionLength = 50;
  final DatabaseService _databaseService = DatabaseService();
  late final PageController _pageController;
  int _currentPage = 0;
  bool? _isLikedOverride;
  late int _displayLikeCount;
  bool _isLikeUpdating = false;
  bool _isSaveUpdating = false;
  bool _isPostActionLoading = false;
  bool _isHeartLooping = false;
  bool _isCurrentUserAdmin = false;
  late String _displayCaption;
  late final AnimationController _likeFxController;
  late final Animation<double> _heartBeatScale;
  late final AnimationController _commentFxController;
  late final AnimationController _saveFxController;
  bool? _lastSavedState;
  int get _safeCommentCount => widget.commentCount < 0 ? 0 : widget.commentCount;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _displayLikeCount = widget.likeCount;
    _displayCaption = widget.caption;
    _likeFxController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 980),
    );
    _heartBeatScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(begin: 1.0, end: 1.1)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 14,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.1, end: 0.94)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 10,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 0.94, end: 1.04)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 10,
      ),
      TweenSequenceItem(
        tween: Tween(begin: 1.04, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 12,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 54,
      ),
    ]).animate(_likeFxController);
    _commentFxController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    _saveFxController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _loadCurrentUserAdminState();
  }

  @override
  void didUpdateWidget(covariant PostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentUserId != widget.currentUserId) {
      _loadCurrentUserAdminState();
    }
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
    _saveFxController.dispose();
    _commentFxController.dispose();
    _likeFxController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentUserAdminState() async {
    final currentUserId = widget.currentUserId;
    if (currentUserId == null || currentUserId.isEmpty) {
      if (mounted && _isCurrentUserAdmin) {
        setState(() => _isCurrentUserAdmin = false);
      }
      return;
    }

    try {
      final currentUser = await _databaseService.getUser(currentUserId);
      final isAdmin = currentUser?.isAdmin ?? false;
      if (!mounted) return;
      if (_isCurrentUserAdmin != isAdmin) {
        setState(() => _isCurrentUserAdmin = isAdmin);
      }
    } catch (_) {
      if (!mounted) return;
      if (_isCurrentUserAdmin) {
        setState(() => _isCurrentUserAdmin = false);
      }
    }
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

    await CommentsBottomSheet.openModal(
      context: context,
      postId: postId,
      currentUserId: currentUserId,
      initialCount: _safeCommentCount,
      heightFactor: 0.78,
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
      (widget.postOwnerId == widget.currentUserId || _isCurrentUserAdmin);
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
          title: StreamBuilder<UserModel?>(
            stream: (widget.postOwnerId == null || widget.postOwnerId!.isEmpty)
                ? Stream.value(null)
                : _databaseService.getUserStream(widget.postOwnerId!),
            builder: (context, snapshot) {
              final author = snapshot.data;
              final username = (author?.username.isNotEmpty ?? false)
                  ? author!.username
                  : widget.username;
              return Row(
                children: [
                  Flexible(
                    child: Text(
                      username,
                      style: textTheme.titleMedium,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  UserRoleBadges(user: author),
                ],
              );
            },
          ),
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
    _syncLikedHeartbeat(isLiked);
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
                  child: IconButton(
                    tooltip: 'Like post',
                    onPressed: onLikeTap,
                    icon: _buildLikeIcon(isLiked: isLiked),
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
                  icon: _buildSharpTongueCommentIcon(),
                ),
              ),
              const SizedBox(width: 4),
              _buildIconWithoutCount(
                icon: IconButton(
                  tooltip: 'Share post',
                  onPressed: _sharePost,
                  icon: _buildChainedHandsShareIcon(),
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

  Widget _buildLikeIcon({required bool isLiked}) {
    final iconColor = Theme.of(context).iconTheme.color ?? Colors.black;
    final drips = CurvedAnimation(
      parent: _likeFxController,
      curve: const Interval(0.08, 0.34, curve: Curves.easeInOut),
    );

    return AnimatedBuilder(
      animation: _likeFxController,
      builder: (context, _) {
        final dripOpacity = (1.0 - drips.value).clamp(0.0, 1.0) * 0.95;
        return Transform.scale(
          scale: isLiked ? _heartBeatScale.value : 1.0,
          child: SizedBox(
            width: 30,
            height: 38,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                _buildHeartGlyph(isLiked, iconColor),
                if (_likeFxController.value >= 0.08 &&
                    _likeFxController.value <= 0.34 &&
                    isLiked) ...[
                  Positioned(
                    bottom: -5 - (drips.value * 11),
                    left: 10.5,
                    child: Opacity(
                      opacity: dripOpacity,
                      child: _drop(size: 5.2),
                    ),
                  ),
                  Positioned(
                    bottom: -4 - (drips.value * 13),
                    right: 8.5,
                    child: Opacity(
                      opacity: dripOpacity * 0.84,
                      child: _drop(size: 4.4),
                    ),
                  ),
                  Positioned(
                    bottom: -2 - (drips.value * 9),
                    left: 14.0,
                    child: Opacity(
                      opacity: dripOpacity * 0.72,
                      child: _drop(size: 3.8),
                    ),
                  ),
                  Positioned(
                    bottom: -3 - (drips.value * 15),
                    right: 12.5,
                    child: Opacity(
                      opacity: dripOpacity * 0.66,
                      child: _drop(size: 3.2),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeartGlyph(bool isLiked, Color iconColor) {
    return SizedBox(
      width: 24,
      height: 28,
      child: CustomPaint(
        painter: _AnatomicalHeartPainter(
          isFilled: isLiked,
          iconColor: iconColor,
          beat: _likeFxController.value,
        ),
      ),
    );
  }

  Widget _drop({required double size}) {
    return Container(
      width: size,
      height: size * 1.24,
      decoration: BoxDecoration(
        color: const Color(0xFFD81B3A),
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(size),
          bottom: Radius.circular(size * 0.6),
        ),
      ),
    );
  }

  Widget _buildSharpTongueCommentIcon() {
    final color = Theme.of(context).iconTheme.color ?? Colors.black;
    return AnimatedBuilder(
      animation: _commentFxController,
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
                    painter: _RazorTonguePainter(
                      progress: _commentFxController.value,
                      strokeColor: color,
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

  Widget _buildChainedHandsShareIcon() {
    final color = Theme.of(context).iconTheme.color ?? Colors.black;
    return AnimatedBuilder(
      animation: _commentFxController,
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
                  painter: _ChainedHandsSharePainter(
                    progress: _commentFxController.value,
                    strokeColor: color,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _syncLikedHeartbeat(bool isLiked) {
    if (isLiked && !_isHeartLooping) {
      _isHeartLooping = true;
      _likeFxController.repeat();
      return;
    }
    if (!isLiked && _isHeartLooping) {
      _isHeartLooping = false;
      _likeFxController.stop();
      _likeFxController.value = 0;
    }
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
      return Tooltip(
        message: 'Save post',
        child: _buildSealedBookmarkIcon(isSaved: false),
      );
    }

    return StreamBuilder<bool>(
      stream: _databaseService.isPostSaved(widget.postId!, widget.currentUserId!),
      builder: (context, snapshot) {
        final isSaved = snapshot.data ?? false;
        if (_lastSavedState != isSaved) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            _lastSavedState = isSaved;
            if (isSaved) {
              _saveFxController.forward(from: 0);
            } else {
              _saveFxController.value = 0;
            }
          });
        }
        return IconButton(
          tooltip: isSaved ? 'Kaydı kaldır' : 'Postu kaydet',
          onPressed: _isSaveUpdating
              ? null
              : () => _toggleSaveWithBackend(currentSaved: isSaved),
          icon: _buildSealedBookmarkIcon(isSaved: isSaved),
        );
      },
    );
  }

  Widget _buildSealedBookmarkIcon({required bool isSaved}) {
    final color = Theme.of(context).iconTheme.color ?? Colors.black;
    return AnimatedBuilder(
      animation: _saveFxController,
      builder: (context, _) {
        return SizedBox(
          width: 30,
          height: 38,
          child: Center(
            child: SizedBox(
              width: 24,
              height: 28,
              child: CustomPaint(
                painter: _SealedBookmarkPainter(
                  isSaved: isSaved,
                  stamp: _saveFxController.value,
                  strokeColor: color,
                ),
              ),
            ),
          ),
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
      _isLikeUpdating = true;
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
          backgroundColor: const Color(0xFFD81B3A),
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
                                        backgroundColor: avatarUrl == null
                                            ? const Color(0xFFD81B3A)
                                            : null,
                                        backgroundImage: avatarUrl != null
                                            ? NetworkImage(avatarUrl)
                                            : null,
                                        child: avatarUrl == null
                                            ? const Icon(Icons.person_outline, color: Colors.white)
                                            : null,
                                      ),
                                      title: Text(user.username),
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
          backgroundColor: const Color(0xFFD81B3A),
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
    const bloodRed = Color(0xFFD81B3A);
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Açıklamayı Düzenle'),
        content: TextField(
          controller: controller,
          cursorColor: bloodRed,
          maxLength: _maxCaptionLength,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Yeni açıklama',
            border: OutlineInputBorder(
              borderSide: BorderSide(color: bloodRed),
            ),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(color: bloodRed),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: bloodRed, width: 2),
            ),
            counterStyle: TextStyle(color: bloodRed),
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: bloodRed,
              overlayColor: bloodRed.withValues(alpha: 0.12),
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('İptal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: bloodRed,
              foregroundColor: Colors.white,
            ),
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
          backgroundColor: const Color(0xFFD81B3A),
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

class _AnatomicalHeartPainter extends CustomPainter {
  _AnatomicalHeartPainter({
    required this.isFilled,
    required this.iconColor,
    required this.beat,
  });

  final bool isFilled;
  final Color iconColor;
  final double beat;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final mainPath = Path()
      ..moveTo(w * 0.53, h * 0.97)
      ..cubicTo(w * 0.24, h * 0.88, w * 0.09, h * 0.61, w * 0.17, h * 0.37)
      ..cubicTo(w * 0.21, h * 0.25, w * 0.35, h * 0.18, w * 0.47, h * 0.33)
      ..cubicTo(w * 0.52, h * 0.18, w * 0.73, h * 0.13, w * 0.86, h * 0.28)
      ..cubicTo(w * 0.98, h * 0.43, w * 0.93, h * 0.67, w * 0.80, h * 0.79)
      ..cubicTo(w * 0.71, h * 0.88, w * 0.63, h * 0.93, w * 0.53, h * 0.97)
      ..close();
    final gradient = isFilled
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFD81B3A),
              Color(0xFFD81B3A),
              Color(0xFFD81B3A),
            ],
            stops: [0.0, 0.43, 1.0],
          )
        : const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFE8E8E8),
              Color(0xFF838383),
              Color(0xFF242424),
            ],
            stops: [0.0, 0.52, 1.0],
          );

    canvas.drawPath(
      mainPath.shift(Offset(w * 0.012, h * 0.016)),
      Paint()
        ..style = PaintingStyle.fill
        ..color = Colors.black.withValues(alpha: 0.28),
    );

    final base = Paint()
      ..style = PaintingStyle.fill
      ..shader = gradient.createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(mainPath, base);

    canvas.save();
    canvas.clipPath(mainPath);
    final rightShade = Path()
      ..moveTo(w * 0.54, h * 0.08)
      ..cubicTo(w * 0.79, h * 0.19, w * 0.94, h * 0.43, w * 0.84, h * 0.95)
      ..lineTo(w * 1.05, h * 1.05)
      ..lineTo(w * 1.05, 0)
      ..close();
    canvas.drawPath(
      rightShade,
      Paint()..color = Colors.black.withValues(alpha: 0.26),
    );

    for (int i = 0; i < 10; i++) {
      final y = h * (0.16 + i * 0.055);
      canvas.drawLine(
        Offset(w * 0.20, y),
        Offset(w * 0.86, y + h * 0.03),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.06)
          ..strokeWidth = 0.8,
      );
    }

    final shine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = Colors.white.withValues(alpha: 0.15 + (0.06 * (1 - beat)));
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.34, h * 0.42)
        ..quadraticBezierTo(w * 0.43, h * 0.35, w * 0.49, h * 0.45),
      shine,
    );

    final vein = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.05
      ..color = isFilled
          ? const Color(0xFFD81B3A).withValues(alpha: 0.72)
          : Colors.black.withValues(alpha: 0.66);
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.52, h * 0.46)
        ..lineTo(w * 0.47, h * 0.61)
        ..lineTo(w * 0.38, h * 0.73),
      vein,
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.57, h * 0.46)
        ..lineTo(w * 0.63, h * 0.58)
        ..lineTo(w * 0.69, h * 0.67),
      vein,
    );
    canvas.restore();

    final vesselColor = isFilled ? const Color(0xFFD81B3A) : const Color(0xFF333333);
    final vesselPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = vesselColor;

    _drawVesselStump(
      canvas,
      center: Offset(w * 0.37, h * 0.16),
      width: w * 0.11,
      height: h * 0.19,
      angle: -0.48,
      paint: vesselPaint,
    );
    _drawVesselStump(
      canvas,
      center: Offset(w * 0.50, h * 0.10),
      width: w * 0.12,
      height: h * 0.24,
      angle: -0.02,
      paint: vesselPaint,
    );
    _drawVesselStump(
      canvas,
      center: Offset(w * 0.63, h * 0.15),
      width: w * 0.10,
      height: h * 0.16,
      angle: 0.36,
      paint: vesselPaint,
    );

    _drawChain(canvas, w, h, isFilled: isFilled);
  }

  void _drawVesselStump(
    Canvas canvas, {
    required Offset center,
    required double width,
    required double height,
    required double angle,
    required Paint paint,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: width, height: height),
      Radius.circular(width * 0.45),
    );
    canvas.drawRRect(rect, paint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(0, -height * 0.48),
          width: width * 0.74,
          height: height * 0.20,
        ),
        Radius.circular(width * 0.3),
      ),
      Paint()
        ..style = PaintingStyle.fill
        ..color = Colors.black.withValues(alpha: 0.12),
    );
    canvas.restore();
  }

  void _drawChain(Canvas canvas, double w, double h, {required bool isFilled}) {
    final linkStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.45
      ..color = isFilled ? const Color(0xFFD81B3A) : const Color(0xFF181818);
    final linkHighlight = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.62
      ..color = Colors.white.withValues(alpha: isFilled ? 0.20 : 0.24);

    void drawStrand({
      required Offset start,
      required Offset end,
      required int links,
    }) {
      for (int i = 0; i < links; i++) {
        final t = links == 1 ? 0.0 : i / (links - 1);
        final cx = start.dx + (end.dx - start.dx) * t;
        final cy = start.dy + (end.dy - start.dy) * t;
        final isEven = i.isEven;

        canvas.save();
        canvas.translate(cx, cy);
        canvas.rotate(isEven ? 0.62 : -0.62);
        final link = Rect.fromCenter(
          center: Offset.zero,
          width: w * 0.15,
          height: h * 0.11,
        );
        canvas.drawOval(link, linkStroke);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(-w * 0.008, -h * 0.006),
            width: w * 0.12,
            height: h * 0.08,
          ),
          linkHighlight,
        );
        canvas.restore();
      }
    }

    drawStrand(
      start: Offset(w * 0.14, h * 0.50),
      end: Offset(w * 0.88, h * 0.58),
      links: 6,
    );
    drawStrand(
      start: Offset(w * 0.15, h * 0.58),
      end: Offset(w * 0.83, h * 0.47),
      links: 6,
    );
  }

  @override
  bool shouldRepaint(covariant _AnatomicalHeartPainter oldDelegate) {
    return oldDelegate.isFilled != isFilled ||
        oldDelegate.iconColor != iconColor ||
        oldDelegate.beat != beat;
  }
}

class _RazorTonguePainter extends CustomPainter {
  _RazorTonguePainter({
    required this.progress,
    required this.strokeColor,
  });

  final double progress;
  final Color strokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final t = progress;
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = strokeColor.withValues(alpha: 0.9);

    final mouthCavity = Path()
      ..moveTo(w * 0.18, h * 0.50)
      ..quadraticBezierTo(w * 0.22, h * 0.20, w * 0.50, h * 0.22)
      ..quadraticBezierTo(w * 0.78, h * 0.20, w * 0.82, h * 0.50)
      ..quadraticBezierTo(w * 0.76, h * 0.90, w * 0.50, h * 0.92)
      ..quadraticBezierTo(w * 0.24, h * 0.90, w * 0.18, h * 0.50)
      ..close();
    canvas.drawPath(
      mouthCavity,
      Paint()
        ..style = PaintingStyle.fill
        ..color = const Color(0xFF020103),
    );

    final upperLip = Path()
      ..moveTo(w * 0.23, h * 0.34)
      ..quadraticBezierTo(w * 0.35, h * 0.26, w * 0.50, h * 0.32)
      ..quadraticBezierTo(w * 0.65, h * 0.26, w * 0.77, h * 0.34)
      ..quadraticBezierTo(w * 0.65, h * 0.43, w * 0.50, h * 0.40)
      ..quadraticBezierTo(w * 0.35, h * 0.43, w * 0.23, h * 0.34)
      ..close();
    canvas.drawPath(
      upperLip,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFD81B3A), Color(0xFFD81B3A), Color(0xFFD81B3A)],
        ).createShader(Rect.fromLTWH(w * 0.22, h * 0.26, w * 0.56, h * 0.18)),
    );
    canvas.drawPath(upperLip, outline);

    final lowerLip = Path()
      ..moveTo(w * 0.22, h * 0.69)
      ..quadraticBezierTo(w * 0.33, h * 0.84, w * 0.50, h * 0.86)
      ..quadraticBezierTo(w * 0.67, h * 0.84, w * 0.78, h * 0.69)
      ..quadraticBezierTo(w * 0.64, h * 0.73, w * 0.50, h * 0.76)
      ..quadraticBezierTo(w * 0.36, h * 0.73, w * 0.22, h * 0.69)
      ..close();
    canvas.drawPath(
      lowerLip,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFD81B3A), Color(0xFFD81B3A), Color(0xFFD81B3A)],
        ).createShader(Rect.fromLTWH(w * 0.21, h * 0.69, w * 0.58, h * 0.18)),
    );
    canvas.drawPath(lowerLip, outline);

    final toothPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = const Color(0xFFFFFFFF);
    final toothShade = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.55
      ..color = const Color(0xFF200206).withValues(alpha: 0.7);

    for (final x in [0.33, 0.40, 0.47, 0.54, 0.61, 0.68]) {
      final tooth = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * (x - 0.025), h * 0.40, w * 0.05, h * 0.09),
        Radius.circular(w * 0.015),
      );
      canvas.drawRRect(tooth, toothPaint);
      canvas.drawRRect(tooth, toothShade);
    }
    for (final x in [0.33, 0.40, 0.47, 0.54, 0.61, 0.68]) {
      final tooth = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * (x - 0.025), h * 0.70, w * 0.05, h * 0.09),
        Radius.circular(w * 0.015),
      );
      canvas.drawRRect(tooth, toothPaint);
      canvas.drawRRect(tooth, toothShade);
    }

    final upperLeftFang = Path()
      ..moveTo(w * 0.28, h * 0.42)
      ..lineTo(w * 0.24, h * 0.57)
      ..lineTo(w * 0.32, h * 0.45)
      ..close();
    final upperRightFang = Path()
      ..moveTo(w * 0.72, h * 0.42)
      ..lineTo(w * 0.76, h * 0.57)
      ..lineTo(w * 0.68, h * 0.45)
      ..close();
    canvas.drawPath(upperLeftFang, toothPaint);
    canvas.drawPath(upperRightFang, toothPaint);
    canvas.drawPath(upperLeftFang, toothShade);
    canvas.drawPath(upperRightFang, toothShade);

    final tongue = Path()
      ..moveTo(w * 0.40, h * 0.73)
      ..quadraticBezierTo(w * 0.50, h * 0.63, w * 0.60, h * 0.73)
      ..quadraticBezierTo(w * 0.56, h * 0.79, w * 0.50, h * 0.81)
      ..quadraticBezierTo(w * 0.44, h * 0.79, w * 0.40, h * 0.73)
      ..close();
    canvas.drawPath(
      tongue,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFD81B3A), Color(0xFFD81B3A), Color(0xFFD81B3A)],
        ).createShader(Rect.fromLTWH(w * 0.39, h * 0.63, w * 0.22, h * 0.19)),
    );

    final sideGlow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = const Color(0xFFD81B3A).withValues(alpha: 0.88);
    canvas.drawLine(
      Offset(w * 0.23, h * 0.54),
      Offset(w * 0.20, h * 0.79),
      sideGlow,
    );
    canvas.drawLine(
      Offset(w * 0.77, h * 0.54),
      Offset(w * 0.80, h * 0.79),
      sideGlow,
    );

    final bloodPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = const Color(0xFFD81B3A);
    final dripA = 0.09 + (t * 0.18);
    final dripB = 0.07 + (((t + 0.32) % 1.0) * 0.16);
    final dripC = 0.06 + (((t + 0.68) % 1.0) * 0.15);

    void drip(double x, double y, double len, double r) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - r * 0.34, y, r * 0.68, len),
          Radius.circular(r * 0.34),
        ),
        bloodPaint,
      );
      canvas.drawCircle(Offset(x, y + len + r * 0.52), r, bloodPaint);
    }

    drip(w * 0.43, h * 0.80, h * dripA, w * 0.036);
    drip(w * 0.50, h * 0.82, h * dripB, w * 0.040);
    drip(w * 0.57, h * 0.80, h * dripC, w * 0.034);
    drip(w * 0.24, h * 0.76, h * (0.04 + t * 0.08), w * 0.020);
    drip(w * 0.76, h * 0.76, h * (0.04 + ((t + 0.5) % 1.0) * 0.08), w * 0.020);
  }

  @override
  bool shouldRepaint(covariant _RazorTonguePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.strokeColor != strokeColor;
  }
}

class _ChainedHandsSharePainter extends CustomPainter {
  _ChainedHandsSharePainter({
    required this.progress,
    required this.strokeColor,
  });

  final double progress;
  final Color strokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final swing = math.sin(progress * math.pi * 2) * (h * 0.025);

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = strokeColor.withValues(alpha: 0.98);

    Path handPath({
      required double x,
      required bool mirrored,
    }) {
      final dir = mirrored ? -1.0 : 1.0;
      return Path()
        ..moveTo(x, h * 0.66)
        ..quadraticBezierTo(
          x + (w * 0.07 * dir),
          h * 0.47,
          x + (w * 0.14 * dir),
          h * 0.57,
        )
        ..lineTo(x + (w * 0.19 * dir), h * 0.50)
        ..quadraticBezierTo(
          x + (w * 0.29 * dir),
          h * 0.44,
          x + (w * 0.30 * dir),
          h * 0.61,
        )
        ..lineTo(x + (w * 0.22 * dir), h * 0.70)
        ..quadraticBezierTo(
          x + (w * 0.14 * dir),
          h * 0.79,
          x + (w * 0.04 * dir),
          h * 0.77,
        )
        ..quadraticBezierTo(x - (w * 0.02 * dir), h * 0.75, x, h * 0.66)
        ..close();
    }

    final leftHand = handPath(x: w * 0.21, mirrored: false);
    final rightHand = handPath(x: w * 0.79, mirrored: true);

    final skinPaint = Paint()
      ..style = PaintingStyle.fill
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF7D5B8), Color(0xFFDEAA84), Color(0xFFA35D35)],
      ).createShader(Rect.fromLTWH(w * 0.03, h * 0.45, w * 0.94, h * 0.36));
    final palmShadow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = const Color(0xFF6D3F26).withValues(alpha: 0.58);
    final fingerCrease = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF7B4528).withValues(alpha: 0.62);

    canvas.drawPath(leftHand, skinPaint);
    canvas.drawPath(rightHand, skinPaint);
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.27, h * 0.63)
        ..quadraticBezierTo(w * 0.31, h * 0.58, w * 0.36, h * 0.62),
      palmShadow,
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.73, h * 0.63)
        ..quadraticBezierTo(w * 0.69, h * 0.58, w * 0.64, h * 0.62),
      palmShadow,
    );
    for (final y in [0.56, 0.60, 0.64]) {
      canvas.drawLine(
        Offset(w * 0.31, h * y),
        Offset(w * 0.39, h * (y + 0.015)),
        fingerCrease,
      );
      canvas.drawLine(
        Offset(w * 0.69, h * y),
        Offset(w * 0.61, h * (y + 0.015)),
        fingerCrease,
      );
    }
    canvas.drawPath(leftHand, stroke);
    canvas.drawPath(rightHand, stroke);

    final cuffPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = const Color(0xFF1D1F24);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.02, h * 0.64, w * 0.16, h * 0.155),
        Radius.circular(w * 0.035),
      ),
      cuffPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.82, h * 0.64, w * 0.16, h * 0.155),
        Radius.circular(w * 0.035),
      ),
      cuffPaint,
    );
    final cuffStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = const Color(0xFF6F7784);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.02, h * 0.64, w * 0.16, h * 0.155),
        Radius.circular(w * 0.035),
      ),
      cuffStroke,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.82, h * 0.64, w * 0.16, h * 0.155),
        Radius.circular(w * 0.035),
      ),
      cuffStroke,
    );
    for (final x in [0.045, 0.085, 0.125, 0.865, 0.905, 0.945]) {
      canvas.drawCircle(
        Offset(w * x, h * 0.715),
        w * 0.009,
        Paint()..color = const Color(0xFF9FA8B7),
      );
      canvas.drawCircle(
        Offset(w * x, h * 0.715),
        w * 0.009,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.6
          ..color = const Color(0xFF2D3440),
      );
    }

    final chainStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0xFFB7BDC8);
    final chainShadow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = const Color(0xFF2D3440).withValues(alpha: 0.55);

    final leftWrist = Offset(w * 0.175, h * 0.745);
    final rightWrist = Offset(w * 0.825, h * 0.745);
    canvas.drawCircle(
      leftWrist,
      w * 0.019,
      Paint()..color = const Color(0xFF9DA6B5),
    );
    canvas.drawCircle(
      rightWrist,
      w * 0.019,
      Paint()..color = const Color(0xFF9DA6B5),
    );

    const chainLinks = 8;
    for (int i = 0; i < chainLinks; i++) {
      final t = i / (chainLinks - 1);
      final cx = leftWrist.dx + (rightWrist.dx - leftWrist.dx) * t;
      final baseCy = leftWrist.dy + (rightWrist.dy - leftWrist.dy) * t;
      final sag = (0.16 - ((t - 0.5).abs() * 0.32)).clamp(0.0, 0.16);
      final cy = baseCy + (h * sag) + swing * (1 - ((t - 0.5).abs() * 1.35));
      final rect = Rect.fromCenter(
        center: Offset(cx, cy),
        width: w * 0.075,
        height: h * 0.06,
      );
      canvas.save();
      canvas.translate(cx, cy);
      canvas.rotate(i.isEven ? 0.45 : -0.45);
      canvas.translate(-cx, -cy);
      canvas.drawOval(rect, chainStroke);
      canvas.drawOval(rect, chainShadow);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ChainedHandsSharePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.strokeColor != strokeColor;
  }
}

class _SealedBookmarkPainter extends CustomPainter {
  _SealedBookmarkPainter({
    required this.isSaved,
    required this.stamp,
    required this.strokeColor,
  });

  final bool isSaved;
  final double stamp;
  final Color strokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final pulse = 1.0 + (math.sin(stamp * math.pi) * 0.08);
    canvas.save();
    canvas.translate(w / 2, h / 2);
    canvas.scale(pulse, 1.0 - ((pulse - 1.0) * 0.38));
    canvas.translate(-w / 2, -h / 2);

    final bookmark = Path()
      ..moveTo(w * 0.18, h * 0.08)
      ..lineTo(w * 0.82, h * 0.08)
      ..quadraticBezierTo(w * 0.88, h * 0.08, w * 0.88, h * 0.15)
      ..lineTo(w * 0.88, h * 0.88)
      ..lineTo(w * 0.50, h * 0.71)
      ..lineTo(w * 0.12, h * 0.88)
      ..lineTo(w * 0.12, h * 0.15)
      ..quadraticBezierTo(w * 0.12, h * 0.08, w * 0.18, h * 0.08)
      ..close();

    final fill = Paint()
      ..style = PaintingStyle.fill
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isSaved
            ? const [Color(0xFFD81B3A), Color(0xFFD81B3A), Color(0xFFD81B3A)]
            : const [Color(0xFF2A2A2E), Color(0xFF1D1E22), Color(0xFF121317)],
      ).createShader(Rect.fromLTWH(w * 0.10, h * 0.08, w * 0.80, h * 0.82));
    canvas.drawPath(bookmark, fill);

    final stitch = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = isSaved
          ? const Color(0xFFD81B3A).withValues(alpha: 0.65)
          : const Color(0xFF7B7F87).withValues(alpha: 0.58);
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.22, h * 0.18)
        ..lineTo(w * 0.22, h * 0.78),
      stitch,
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.78, h * 0.18)
        ..lineTo(w * 0.78, h * 0.78),
      stitch,
    );

    final crack = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = Colors.black.withValues(alpha: isSaved ? 0.24 : 0.36);
    if (!isSaved) {
      canvas.drawPath(
        Path()
          ..moveTo(w * 0.32, h * 0.39)
          ..lineTo(w * 0.44, h * 0.46)
          ..lineTo(w * 0.36, h * 0.57),
        crack,
      );
      canvas.drawPath(
        Path()
          ..moveTo(w * 0.67, h * 0.34)
          ..lineTo(w * 0.57, h * 0.45)
          ..lineTo(w * 0.65, h * 0.52),
        crack,
      );
    }

    final ringCenter = Offset(w * 0.50, h * 0.42);
    canvas.drawCircle(
      ringCenter,
      w * 0.13,
      Paint()
        ..style = PaintingStyle.fill
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFC7CED8), Color(0xFF8E97A5), Color(0xFF4E5663)],
        ).createShader(Rect.fromCircle(center: ringCenter, radius: w * 0.13)),
    );
    canvas.drawCircle(
      ringCenter,
      w * 0.077,
      Paint()
        ..style = PaintingStyle.fill
        ..color = isSaved ? const Color(0xFFD81B3A) : const Color(0xFF22242A),
    );

    if (isSaved) {
      final seal = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFFD81B3A).withValues(alpha: 0.92);
      canvas.drawArc(
        Rect.fromCircle(center: ringCenter, radius: w * 0.072),
        -0.5,
        4.9,
        false,
        seal,
      );
    }

    canvas.drawPath(
      bookmark,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = strokeColor.withValues(alpha: 0.9),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SealedBookmarkPainter oldDelegate) {
    return oldDelegate.isSaved != isSaved ||
        oldDelegate.stamp != stamp ||
        oldDelegate.strokeColor != strokeColor;
  }
}
