import 'package:flutter/material.dart';

import '../../../../core/data/mock_data.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../../../core/utils/responsive.dart';
import '../../../../shared/widgets/adaptive_page_container.dart';
import '../../../profile/presentation/pages/user_profile_page.dart';
import 'post_detail_page.dart';
import '../widgets/post_card.dart';
import '../widgets/story_bubble.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final stories = MockData.homeStories;
    final posts = MockData.homePosts;
    final textTheme = Theme.of(context).textTheme;
    void openUserProfile(String username, {String? avatarAsset}) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              UserProfilePage(username: username, avatarAsset: avatarAsset),
        ),
      );
    }

    void openPostDetail({
      required String username,
      required String caption,
      required int likeCount,
      required int commentCount,
      required String timeAgo,
      required List<String> imagePaths,
      String? location,
    }) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PostDetailPage(
            username: username,
            caption: caption,
            likeCount: likeCount,
            commentCount: commentCount,
            timeAgo: timeAgo,
            imagePaths: imagePaths,
            location: location,
          ),
        ),
      );
    }

    return SafeArea(
      child: AdaptivePageContainer(
        builder: (context, viewportWidth) {
          final storyHeight = Responsive.isMedium(viewportWidth) ? 108.0 : 94.0;

          return ListView(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSizes.md,
                  vertical: AppSizes.md2 - 2,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Instagram', style: textTheme.headlineSmall),
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Likes',
                          onPressed: () {},
                          icon: const Icon(Icons.favorite_border),
                        ),
                        IconButton(
                          tooltip: 'Messages',
                          onPressed: () {},
                          icon: const Icon(Icons.send_outlined),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: storyHeight,
                child: Semantics(
                  label: 'Stories list',
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSizes.md2,
                    ),
                    scrollDirection: Axis.horizontal,
                    itemCount: stories.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(width: AppSizes.sm + AppSizes.sm2),
                    itemBuilder: (context, index) => StoryBubble(
                      username: stories[index].username,
                      imageAsset: stories[index].imageAsset,
                      onTap: () => openUserProfile(
                        stories[index].username,
                        avatarAsset: stories[index].imageAsset,
                      ),
                    ),
                  ),
                ),
              ),
              const Divider(height: 20),
              ...posts.map(
                (post) => PostCard(
                  username: post.username,
                  caption: post.caption,
                  likeCount: post.likeCount,
                  commentCount: post.commentCount,
                  timeAgo: post.timeAgo,
                  location: post.location,
                  imagePaths: post.imagePaths,
                  onOpenUserProfile: () => openUserProfile(
                    post.username,
                    avatarAsset: post.avatarAsset,
                  ),
                  onOpenPost: () => openPostDetail(
                    username: post.username,
                    caption: post.caption,
                    likeCount: post.likeCount,
                    commentCount: post.commentCount,
                    timeAgo: post.timeAgo,
                    location: post.location,
                    imagePaths: post.imagePaths,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
