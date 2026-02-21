import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/utils/responsive.dart';

class PostCard extends StatefulWidget {
  const PostCard({
    super.key,
    required this.username,
    required this.caption,
    required this.likeCount,
    required this.commentCount,
    required this.timeAgo,
    required this.imagePaths,
    this.onOpenPost,
    this.onOpenUserProfile,
    this.location,
  });

  final String username;
  final String caption;
  final int likeCount;
  final int commentCount;
  final String timeAgo;
  final String? location;
  final List<String> imagePaths;
  final VoidCallback? onOpenPost;
  final VoidCallback? onOpenUserProfile;

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  late final PageController _pageController;
  int _currentPage = 0;
  bool _isLiked = false;
  bool _isLikeAnimating = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final pageCount = widget.imagePaths.length;
    final visibleLikeCount = widget.likeCount + (_isLiked ? 1 : 0);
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
            child: const CircleAvatar(),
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
                        child: Image.asset(
                          widget.imagePaths[index],
                          semanticLabel:
                              '${widget.username} post image ${index + 1} of $pageCount',
                          fit: BoxFit.cover,
                          width: double.infinity,
                          height: double.infinity,
                          errorBuilder: (context, error, stackTrace) =>
                              Container(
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
            child: Stack(
              alignment: Alignment.center,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        button: true,
                        toggled: _isLiked,
                        label: _isLiked ? 'Unlike post' : 'Like post',
                        child: AnimatedScale(
                          scale: _isLikeAnimating ? 1.25 : 1.0,
                          duration: const Duration(milliseconds: 170),
                          curve: Curves.easeOutBack,
                          child: IconButton(
                            tooltip: 'Like post',
                            onPressed: _toggleLike,
                            icon: Icon(
                              _isLiked ? Icons.favorite : Icons.favorite_border,
                              color: _isLiked ? Colors.red : null,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Open comments',
                        onPressed: () {},
                        icon: const Icon(Icons.chat_bubble_outline),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Share post',
                        onPressed: () {},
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
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSizes.md2),
          child: Text('$visibleLikeCount likes', style: textTheme.titleMedium),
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

  void _toggleLike() {
    setState(() {
      _isLiked = !_isLiked;
      _isLikeAnimating = true;
    });
    Future<void>.delayed(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      setState(() => _isLikeAnimating = false);
    });
  }
}
