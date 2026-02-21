import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/responsive.dart';

class AssetImageGrid extends StatelessWidget {
  const AssetImageGrid({
    super.key,
    required this.imagePaths,
    required this.itemCount,
    this.semanticLabelBuilder,
    this.padding = EdgeInsets.zero,
    this.shrinkWrap = false,
    this.physics,
    this.compactCrossAxisCount = 3,
    this.mediumCrossAxisCount = 4,
    this.expandedCrossAxisCount = 5,
    this.spacing = 2,
    this.fit = BoxFit.cover,
    this.errorBuilder,
  });

  final List<String> imagePaths;
  final int itemCount;
  final String Function(int index)? semanticLabelBuilder;
  final EdgeInsetsGeometry padding;
  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final int compactCrossAxisCount;
  final int mediumCrossAxisCount;
  final int expandedCrossAxisCount;
  final double spacing;
  final BoxFit fit;
  final Widget Function(BuildContext context, int index)? errorBuilder;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final gridCount = Responsive.adaptiveGridCount(
          constraints.maxWidth,
          compact: compactCrossAxisCount,
          medium: mediumCrossAxisCount,
          expanded: expandedCrossAxisCount,
        );

        return GridView.builder(
          itemCount: itemCount,
          shrinkWrap: shrinkWrap,
          physics: physics,
          padding: padding,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: gridCount,
            crossAxisSpacing: spacing,
            mainAxisSpacing: spacing,
          ),
          itemBuilder: (context, index) {
            final imagePath = imagePaths[index % imagePaths.length];
            final image = Image.asset(
              imagePath,
              semanticLabel: semanticLabelBuilder?.call(index),
              fit: fit,
              errorBuilder: (context, error, stackTrace) {
                if (errorBuilder != null) {
                  return errorBuilder!(context, index);
                }
                return Container(color: AppColors.imagePlaceholder);
              },
            );

            final label = semanticLabelBuilder?.call(index);
            if (label == null) return image;
            return Semantics(label: label, child: image);
          },
        );
      },
    );
  }
}
