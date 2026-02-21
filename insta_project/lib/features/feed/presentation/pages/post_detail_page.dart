import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../shared/widgets/adaptive_page_container.dart';

class PostDetailPage extends StatefulWidget {
  const PostDetailPage({
    super.key,
    required this.username,
    required this.caption,
    required this.likeCount,
    required this.commentCount,
    required this.timeAgo,
    required this.imagePaths,
    this.location,
  });

  final String username;
  final String caption;
  final int likeCount;
  final int commentCount;
  final String timeAgo;
  final List<String> imagePaths;
  final String? location;

  @override
  State<PostDetailPage> createState() => _PostDetailPageState();
}

class _PostDetailPageState extends State<PostDetailPage> {
  int _currentPage = 0;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(widget.username)),
      body: AdaptivePageContainer(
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
                      itemCount: widget.imagePaths.length,
                      onPageChanged: (index) =>
                          setState(() => _currentPage = index),
                      itemBuilder: (context, index) {
                        return Image.asset(
                          widget.imagePaths[index],
                          semanticLabel:
                              'Post image ${index + 1} of ${widget.imagePaths.length}',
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
                          '${_currentPage + 1}/${widget.imagePaths.length}',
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
                    const SizedBox(height: AppSizes.sm),
                    Text(
                      '${widget.likeCount} likes',
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSizes.xs),
                    Text(
                      '${widget.username} ${widget.caption}',
                      style: textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSizes.xs),
                    Text(
                      'View all ${widget.commentCount} comments',
                      style: textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSizes.xs),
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
    );
  }
}
