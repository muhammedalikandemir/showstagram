import 'package:flutter/material.dart';

import '../../../../core/data/mock_data.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../shared/widgets/adaptive_page_container.dart';
import '../../../../shared/widgets/asset_image_grid.dart';
import '../widgets/profile_stat.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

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
    final highlights = MockData.profileHighlights;

    return SafeArea(
      child: AdaptivePageContainer(
        builder: (context, viewportWidth) {
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSizes.md,
                  AppSizes.md2 - 2,
                  AppSizes.md,
                  AppSizes.sm,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('alikandemir', style: textTheme.titleLarge),
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Create',
                          onPressed: () {},
                          icon: const Icon(Icons.add_box_outlined),
                        ),
                        IconButton(
                          tooltip: 'Menu',
                          onPressed: () {},
                          icon: const Icon(Icons.menu),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSizes.md,
                  AppSizes.sm,
                  AppSizes.md,
                  AppSizes.sm,
                ),
                child: Row(
                  children: [
                    Semantics(
                      label: 'Your profile picture',
                      child: CircleAvatar(radius: AppSizes.avatarLg),
                    ),
                    SizedBox(width: AppSizes.lg),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          ProfileStat(count: '12', label: 'Posts'),
                          ProfileStat(count: '540', label: 'Followers'),
                          ProfileStat(count: '320', label: 'Following'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSizes.md,
                  vertical: AppSizes.xs,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Ali K. Demir\nFlutter Developer',
                    style: textTheme.titleMedium,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSizes.md,
                  AppSizes.sm,
                  AppSizes.md,
                  AppSizes.xs,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {},
                        child: const Text('Edit Profile'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {},
                        child: const Text('Share Profile'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () {},
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(44, 40),
                        padding: EdgeInsets.zero,
                      ),
                      child: const Icon(Icons.person_add_alt_1, size: 18),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 96,
                child: Semantics(
                  label: 'Story highlights',
                  child: ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSizes.md,
                      vertical: AppSizes.sm2,
                    ),
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (int i = 0; i < highlights.length; i++) ...[
                        _HighlightItem(
                          title: highlights[i].title,
                          imageAsset: highlights[i].imageAsset,
                          isAdd: highlights[i].isAdd,
                        ),
                        if (i < highlights.length - 1)
                          const SizedBox(width: 12),
                      ],
                    ],
                  ),
                ),
              ),
              TabBar(
                controller: _tabController,
                tabs: const [
                  Tab(icon: Icon(Icons.grid_on)),
                  Tab(icon: Icon(Icons.video_collection_outlined)),
                  Tab(icon: Icon(Icons.person_pin_outlined)),
                ],
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [_buildGrid(24), _buildGrid(12), _buildGrid(8)],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildGrid(int count) {
    return AssetImageGrid(
      imagePaths: MockData.profileGridImages,
      itemCount: count,
      semanticLabelBuilder: (index) => 'Profile post ${index + 1}',
      errorBuilder: (context, index) => Container(
        color: AppColors.imagePlaceholder,
        alignment: Alignment.center,
        child: Text(
          '${index + 1}',
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(color: Colors.white),
        ),
      ),
    );
  }
}

class _HighlightItem extends StatelessWidget {
  const _HighlightItem({
    required this.title,
    this.isAdd = false,
    this.imageAsset,
  });

  final String title;
  final bool isAdd;
  final String? imageAsset;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$title highlight',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: AppSizes.avatarMd,
            backgroundColor: AppColors.imagePlaceholder,
            backgroundImage: imageAsset != null
                ? AssetImage(imageAsset!)
                : null,
            child: isAdd ? const Icon(Icons.add) : null,
          ),
          const SizedBox(height: AppSizes.sm2),
          Text(title, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
