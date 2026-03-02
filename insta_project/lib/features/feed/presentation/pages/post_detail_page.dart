import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../models/user_model.dart';
import '../../../../services/database_service.dart';
import '../../../../shared/widgets/adaptive_page_container.dart';
import '../../../../shared/widgets/gothic_action_icons.dart';
import '../../../../shared/widgets/network_video_player.dart';
import '../../../../shared/widgets/user_role_badges.dart';
import '../../../profile/presentation/pages/user_profile_page.dart';
import '../widgets/inline_comments_panel.dart';
import '../widgets/mention_text.dart';

class PostDetailPage extends StatefulWidget {
  const PostDetailPage({
    super.key,
    required this.username,
    required this.caption,
    required this.likeCount,
    required this.commentCount,
    required this.timeAgo,
    required this.imagePaths,
    this.imageUrls = const [],
    this.mediaType = 'image',
    this.postId,
    this.currentUserId,
    this.postOwnerId,
    this.location,
    this.posterUrl,
    this.isMediaReadyForPlayback = true,
    this.openedFromUserProfile = false,
    this.openCommentsOnOpen = false,
  });

  final String username;
  final String caption;
  final int likeCount;
  final int commentCount;
  final String timeAgo;
  final List<String> imagePaths;
  final List<String> imageUrls;
  final String mediaType;
  final String? postId;
  final String? currentUserId;
  final String? postOwnerId;
  final String? location;
  final String? posterUrl;
  final bool isMediaReadyForPlayback;
  final bool openedFromUserProfile;
  final bool openCommentsOnOpen;

  @override
  State<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<PostDetailPage>
    with TickerProviderStateMixin {
  static const int _maxCaptionLength = 50;
  final DatabaseService _databaseService = DatabaseService();
  int _currentPage = 0;
  bool? _isLikedOverride;
  bool _isLikeUpdating = false;
  bool _isSaveUpdating = false;
  bool _isPostActionLoading = false;
  bool _isCurrentUserAdmin = false;
  bool _isHeartLooping = false;
  bool _commentsOpen = false;
  bool? _lastSavedState;
  late int _displayLikeCount;
  late int _displayCommentCount;
  late String _displayCaption;
  late final AnimationController _likeFxController;
  late final Animation<double> _heartBeatScale;
  late final AnimationController _commentFxController;
  late final AnimationController _saveFxController;

  @override
  void initState() {
    super.initState();
    _displayLikeCount = widget.likeCount;
    _displayCommentCount = widget.commentCount < 0 ? 0 : widget.commentCount;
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
      TweenSequenceItem(tween: ConstantTween<double>(1.0), weight: 54),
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

    if (widget.openCommentsOnOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _openCommentsSheet();
      });
    }
  }

  @override
  void didUpdateWidget(covariant PostDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentUserId != widget.currentUserId) {
      _loadCurrentUserAdminState();
    }
    if (!_isLikeUpdating &&
        _isLikedOverride == null &&
        oldWidget.likeCount != widget.likeCount) {
      _displayLikeCount = widget.likeCount;
    }
    if (oldWidget.commentCount != widget.commentCount) {
      _displayCommentCount = widget.commentCount < 0 ? 0 : widget.commentCount;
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

  @override
  Widget build(BuildContext context) {
    final rawImages = widget.imageUrls.isNotEmpty
        ? widget.imageUrls
        : widget.imagePaths;
    final displayImages = rawImages.isEmpty ? const <String>[''] : rawImages;
    final textTheme = Theme.of(context).textTheme;
    final canManagePost =
        widget.postId != null &&
        widget.postId!.isNotEmpty &&
        widget.currentUserId != null &&
        widget.currentUserId!.isNotEmpty &&
        widget.postOwnerId != null &&
      (widget.postOwnerId == widget.currentUserId || _isCurrentUserAdmin);

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: _buildPostHeaderTitle(context),
        actions: [
          if (canManagePost)
            PopupMenuButton<String>(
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
            ),
        ],
      ),
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          AdaptivePageContainer(
            builder: (context, viewportWidth) {
              final imageHeight = Responsive.isMedium(viewportWidth)
              ? 520.0
              : 420.0;

          return ListView(
            children: [
              SizedBox(
                height: imageHeight,
                child: Stack(
                  children: [
                    PageView.builder(
                      itemCount: displayImages.length,
                      onPageChanged: (index) =>
                          setState(() => _currentPage = index),
                      itemBuilder: (context, index) {
                        final imagePath = displayImages[index];
                        if (widget.mediaType == 'video') {
                          if (!widget.isMediaReadyForPlayback) {
                            final poster = (widget.posterUrl ?? '').trim();
                            return Stack(
                              fit: StackFit.expand,
                              children: [
                                if (poster.isNotEmpty)
                                  CachedNetworkImage(
                                    imageUrl: poster,
                                    fit: BoxFit.cover,
                                  )
                                else
                                  Container(color: AppColors.imagePlaceholder),
                                Container(
                                  color: Colors.black45,
                                  alignment: Alignment.center,
                                  child: const Text(
                                    'Video işleniyor...',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                ),
                              ],
                            );
                          }
                          if (imagePath.startsWith('http://') ||
                              imagePath.startsWith('https://')) {
                            return Semantics(
                              label:
                                  'Post video ${index + 1} of ${displayImages.length}',
                              child: NetworkVideoPlayer(
                                videoUrl: imagePath,
                                thumbnailUrl: widget.posterUrl,
                                isPlaybackAllowed: index == _currentPage,
                                autoPlay: true,
                                looping: true,
                                fit: BoxFit.cover,
                              ),
                            );
                          }
                          return Container(
                            color: AppColors.imagePlaceholder,
                            alignment: Alignment.center,
                            child: const Icon(Icons.videocam_off_outlined),
                          );
                        }

                        final isNetworkImage =
                            imagePath.startsWith('http://') ||
                            imagePath.startsWith('https://');

                        if (isNetworkImage) {
                          return Semantics(
                            label:
                                'Post image ${index + 1} of ${displayImages.length}',
                            child: CachedNetworkImage(
                              imageUrl: imagePath,
                              fit: BoxFit.cover,
                              width: double.infinity,
                              height: double.infinity,
                              placeholder: (context, url) => Container(
                                color: AppColors.imagePlaceholder,
                                alignment: Alignment.center,
                                child: const CircularProgressIndicator(),
                              ),
                              errorWidget: (context, url, error) =>
                                  Container(color: AppColors.imagePlaceholder),
                            ),
                          );
                        }

                        return Image.asset(
                          imagePath,
                          semanticLabel:
                              'Post image ${index + 1} of ${displayImages.length}',
                          fit: BoxFit.cover,
                          width: double.infinity,
                          errorBuilder: (context, error, stackTrace) {
                            return Container(color: AppColors.imagePlaceholder);
                          },
                        );
                      },
                    ),
                    Positioned(
                      right: AppSizes.md,
                      top: AppSizes.md,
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
                          '${_currentPage + 1}/${displayImages.length}',
                          style: textTheme.bodySmall?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSizes.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.location != null)
                      Text(widget.location!, style: textTheme.bodySmall),
                    const SizedBox(height: AppSizes.sm2),
                    _buildActionRow(),
                    const SizedBox(height: AppSizes.sm2),
                    _displayCaption.trim().isEmpty
                        ? const SizedBox.shrink()
                        : MentionText(
                            text: _displayCaption,
                            style: textTheme.bodyMedium,
                            currentUserId: widget.currentUserId,
                            sourcePostId: widget.postId,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                          ),
                    SizedBox(
                      height: _displayCaption.trim().isEmpty
                          ? AppSizes.sm2
                          : AppSizes.xs,
                    ),
                    Text(
                      widget.timeAgo,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.mutedText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
          ),
          if (_commentsOpen &&
              widget.postId != null &&
              widget.currentUserId != null)
            Positioned.fill(
              child: InlineCommentsPanel(
                postId: widget.postId!,
                currentUserId: widget.currentUserId!,
                initialCount:
                    _displayCommentCount < 0 ? 0 : _displayCommentCount,
                heightFactor: 0.78,
                onClose: () => setState(() => _commentsOpen = false),
                onCountChanged: (value) {
                  if (!mounted) return;
                  setState(
                    () => _displayCommentCount = value < 0 ? 0 : value,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPostHeaderTitle(BuildContext context) {
    final ownerId = widget.postOwnerId;
    if (ownerId == null || ownerId.isEmpty) {
      return _buildHeaderTitleContent(
        username: widget.username,
        avatarUrl: null,
        isClickable: false,
      );
    }

    return StreamBuilder<UserModel?>(
      stream: _databaseService.getUserStream(ownerId),
      builder: (context, snapshot) {
        final user = snapshot.data;
        final username = (user?.username.isNotEmpty ?? false)
            ? user!.username
            : widget.username;
        final avatarUrl = (user?.photoUrl.isNotEmpty ?? false)
            ? user!.photoUrl
            : null;

        return _buildHeaderTitleContent(
          username: username,
          avatarUrl: avatarUrl,
          user: user,
          isClickable: true,
        );
      },
    );
  }

  Widget _buildHeaderTitleContent({
    required String username,
    required String? avatarUrl,
    UserModel? user,
    required bool isClickable,
  }) {
    final title = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: avatarUrl == null
              ? const Color(0xFFD81B3A)
              : null,
          backgroundImage: avatarUrl != null
              ? CachedNetworkImageProvider(avatarUrl)
              : null,
          child: avatarUrl == null
              ? const Icon(Icons.person, size: 16, color: Colors.white)
              : null,
        ),
        const SizedBox(width: AppSizes.sm),
        Flexible(child: Text(username, overflow: TextOverflow.ellipsis)),
        const SizedBox(width: 4),
        UserRoleBadges(user: user),
      ],
    );

    if (!isClickable) return title;

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: _openPostOwnerProfile,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: title,
      ),
    );
  }

  void _openPostOwnerProfile() {
    final ownerId = widget.postOwnerId;
    if (ownerId == null || ownerId.isEmpty) return;

    if (widget.openedFromUserProfile) {
      Navigator.of(context).maybePop();
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            UserProfilePage(username: widget.username, userId: ownerId),
      ),
    );
  }

  Widget _buildLikeButton() {
    final hasLikeBackend =
        widget.postId != null &&
        widget.postId!.isNotEmpty &&
        widget.currentUserId != null &&
        widget.currentUserId!.isNotEmpty;

    if (!hasLikeBackend) {
      final isLiked = _isLikedOverride ?? false;
      _syncLikedHeartbeat(isLiked);
      return IconButton(
        onPressed: _isLikeUpdating
            ? null
            : () => _toggleLikeWithBackend(currentLiked: isLiked),
        icon: _buildLikeIcon(isLiked: isLiked),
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
        _syncLikedHeartbeat(effectiveIsLiked);
        return IconButton(
          onPressed: _isLikeUpdating
              ? null
              : () => _toggleLikeWithBackend(currentLiked: effectiveIsLiked),
          icon: _buildLikeIcon(isLiked: effectiveIsLiked),
        );
      },
    );
  }

  Widget _buildActionRow() {
    final countStyle = Theme.of(context).textTheme.labelMedium?.copyWith(
      fontWeight: FontWeight.w700,
    );
    return Row(
      children: [
        _buildIconWithCount(
          count: _displayLikeCount,
          countStyle: countStyle,
          icon: _buildLikeButton(),
        ),
        _buildIconWithCount(
          count: _displayCommentCount < 0 ? 0 : _displayCommentCount,
          countStyle: countStyle,
          icon: IconButton(
            tooltip: 'Open comments',
            onPressed: _openCommentsSheet,
            icon: _buildSharpTongueCommentIcon(),
          ),
        ),
        _buildIconWithoutCount(
          countStyle: countStyle,
          icon: IconButton(
            tooltip: 'Share post',
            onPressed: _sharePost,
            icon: _buildChainedHandsShareIcon(),
          ),
        ),
        const Spacer(),
        _buildSaveButton(),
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
        Text('$count', style: countStyle),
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
        Text(' ', style: countStyle),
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
                SizedBox(
                  width: 24,
                  height: 28,
                  child: CustomPaint(
                    painter: AnatomicalHeartPainter(
                      isFilled: isLiked,
                      iconColor: iconColor,
                      beat: _likeFxController.value,
                    ),
                  ),
                ),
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
                ],
              ],
            ),
          ),
        );
      },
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
                    painter: RazorTonguePainter(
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
                  painter: ChainedHandsSharePainter(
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
                painter: SealedBookmarkPainter(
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

  void _openCommentsSheet() {
    final postId = widget.postId;
    final currentUserId = widget.currentUserId;
    if (postId == null ||
        postId.isEmpty ||
        currentUserId == null ||
        currentUserId.isEmpty) {
      return;
    }
    setState(() => _commentsOpen = true);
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

    final images = widget.imageUrls.isNotEmpty ? widget.imageUrls : widget.imagePaths;
    final mediaUrl = images.firstWhere(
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
          backgroundColor: const Color(0xFFD81B3A),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaveUpdating = false);
      }
    }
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
        _isLikeUpdating = false;
        _isLikedOverride = currentLiked;
      });
      messenger.showSnackBar(
        SnackBar(
          content: Text('Beğeni işlemi başarısız: $e'),
          backgroundColor: const Color(0xFFD81B3A),
        ),
      );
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
          backgroundColor: Color(0xFFD81B3A),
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
      Navigator.of(context).pop(true);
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
}
