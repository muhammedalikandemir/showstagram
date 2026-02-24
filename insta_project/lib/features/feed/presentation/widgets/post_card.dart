import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../services/database_service.dart';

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
    this.postId,
    this.currentUserId,
    this.onOpenPost,
    this.onOpenUserProfile,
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
  final String? postId;
  final String? currentUserId;
  final VoidCallback? onOpenPost;
  final VoidCallback? onOpenUserProfile;
  final String? avatarUrl;

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  final DatabaseService _databaseService = DatabaseService();
  late final PageController _pageController;
  int _currentPage = 0;
  bool? _isLikedOverride;
  late int _displayLikeCount;
  bool _isLikeAnimating = false;
  bool _isLikeUpdating = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _displayLikeCount = widget.likeCount;
  }

  @override
  void didUpdateWidget(covariant PostCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isLikeUpdating &&
        _isLikedOverride == null &&
        oldWidget.likeCount != widget.likeCount) {
      _displayLikeCount = widget.likeCount;
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final rawImages =
        widget.imageUrls.isNotEmpty ? widget.imageUrls : widget.imagePaths;
    final displayImages = rawImages.isEmpty ? const <String>[''] : rawImages;
    final pageCount = displayImages.length;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final imageHeight = Responsive.isExpanded(screenWidth)
        ? 460.0
        : Responsive.isMedium(screenWidth)
        ? 400.0
        : 360.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          onTap: widget.onOpenUserProfile,
          leading: Semantics(
            label: '${widget.username} profile photo',
            child: CircleAvatar(
              backgroundImage: (widget.avatarUrl != null && widget.avatarUrl!.isNotEmpty)
                  ? CachedNetworkImageProvider(widget.avatarUrl!)
                  : null,
              child: (widget.avatarUrl == null || widget.avatarUrl!.isEmpty)
                  ? const Icon(Icons.person)
                  : null,
            ),
          ),
          title: Text(widget.username, style: textTheme.titleMedium),
          subtitle: widget.location != null
              ? Text(widget.location!, style: textTheme.bodySmall)
              : null,
          trailing: IconButton(
            tooltip: 'More options',
            onPressed: () {},
            icon: const Icon(Icons.more_horiz),
          ),
        ),
        Semantics(
          button: true,
          label: '${widget.username} post image',
          hint: 'Opens post detail page',
          child: GestureDetector(
            onTap: widget.onOpenPost,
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
          child: SizedBox(
            height: AppSizes.icon,
            child: _buildActions(context, pageCount),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSizes.md2),
          child: Text('$_displayLikeCount likes', style: textTheme.titleMedium),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSizes.md2,
            vertical: AppSizes.sm2,
          ),
          child: RichText(
            text: TextSpan(
              style: textTheme.bodyMedium,
              children: [
                TextSpan(text: widget.username, style: textTheme.titleMedium),
                TextSpan(text: ' ${widget.caption}'),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSizes.md2),
          child: Text(
            'View all ${widget.commentCount} comments',
            style: textTheme.bodySmall,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSizes.md2,
            vertical: AppSizes.sm2,
          ),
          child: Text(
            widget.timeAgo,
            style: textTheme.bodySmall?.copyWith(color: AppColors.mutedText),
          ),
        ),
        const SizedBox(height: AppSizes.lg - AppSizes.sm2),
      ],
    );
  }

  Widget _buildActions(BuildContext context, int pageCount) {
    final hasLikeBackend = widget.postId != null &&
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
      stream: _databaseService.isPostLiked(widget.postId!, widget.currentUserId!),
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
    return Stack(
      alignment: Alignment.center,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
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
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Open comments',
                onPressed: widget.onOpenPost,
                icon: const Icon(Icons.chat_bubble_outline),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Share post',
                onPressed: _sharePost,
                icon: const Icon(Icons.send_outlined),
              ),
            ],
          ),
        ),
        if (pageCount > 1)
          Align(
            alignment: Alignment.center,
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
        const Align(
          alignment: Alignment.centerRight,
          child: Tooltip(
            message: 'Save post',
            child: Icon(Icons.bookmark_border),
          ),
        ),
      ],
    );
  }

  Widget _buildPostImage({
    required String imagePath,
    required int index,
    required int pageCount,
    required TextTheme textTheme,
  }) {
    final isNetworkImage = imagePath.startsWith('http://') ||
        imagePath.startsWith('https://');

    if (isNetworkImage) {
      return Semantics(
        label: '${widget.username} post image ${index + 1} of $pageCount',
        child: CachedNetworkImage(
          imageUrl: imagePath,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          placeholder: (context, url) => Container(
            color: index.isEven
                ? AppColors.imagePlaceholder
                : AppColors.imagePlaceholderDark,
            alignment: Alignment.center,
            child: const CircularProgressIndicator(),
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
        color: index.isEven ? AppColors.imagePlaceholder : AppColors.imagePlaceholderDark,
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
    final hasLikeBackend = widget.postId != null &&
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
        await _databaseService.unlikePost(widget.postId!, widget.currentUserId!);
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
    final images = widget.imageUrls.isNotEmpty ? widget.imageUrls : widget.imagePaths;
    final firstImage = images.isNotEmpty ? images.first : '';
    final hasNetworkImage = firstImage.startsWith('http://') || firstImage.startsWith('https://');

    final buffer = StringBuffer()
      ..writeln('Check out this post by @${widget.username}')
      ..writeln(widget.caption);

    if (hasNetworkImage) {
      buffer.writeln(firstImage);
    }

    await Share.share(
      buffer.toString().trim(),
      subject: 'Post by @${widget.username}',
    );
  }
}
