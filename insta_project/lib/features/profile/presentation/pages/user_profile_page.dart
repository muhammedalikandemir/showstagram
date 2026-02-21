import 'package:flutter/material.dart';

import '../../../../core/data/mock_data.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../shared/widgets/adaptive_page_container.dart';
import '../../../../shared/widgets/asset_image_grid.dart';

class UserProfilePage extends StatelessWidget {
  const UserProfilePage({super.key, required this.username, this.avatarAsset});

  final String username;
  final String? avatarAsset;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(username)),
      body: AdaptivePageContainer(
        builder: (context, viewportWidth) {
          return ListView(
            padding: const EdgeInsets.all(AppSizes.md),
            children: [
              Row(
                children: [
                  Semantics(
                    label: '$username profile picture',
                    child: CircleAvatar(
                      radius: AppSizes.avatarLg,
                      backgroundColor: AppColors.imagePlaceholder,
                      backgroundImage: avatarAsset != null
                          ? AssetImage(avatarAsset!)
                          : null,
                    ),
                  ),
                  const SizedBox(width: AppSizes.lg),
                  const Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _MiniStat(label: 'Posts', count: '18'),
                        _MiniStat(label: 'Followers', count: '1.2K'),
                        _MiniStat(label: 'Following', count: '310'),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSizes.md),
              Text('@$username', style: textTheme.titleMedium),
              const SizedBox(height: AppSizes.sm),
              Text(
                'Frontend UI enthusiast. Building an Instagram clone with Flutter.',
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSizes.md),
              AssetImageGrid(
                imagePaths: MockData.profileGridImages,
                itemCount: 12,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                semanticLabelBuilder: (index) => '$username post ${index + 1}',
                errorBuilder: (context, index) =>
                    Container(color: AppColors.imagePlaceholder),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.count});

  final String label;
  final String count;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(count, style: textTheme.titleMedium),
        Text(label, style: textTheme.bodySmall),
      ],
    );
  }
}
