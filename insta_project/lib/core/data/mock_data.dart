import '../constants/app_assets.dart';
import '../models/highlight_item.dart';
import '../models/post_item.dart';
import '../models/story_item.dart';

class MockData {
  static const List<StoryItem> homeStories = [
    StoryItem(username: 'sen', imageAsset: AppAssets.avatar1),
    StoryItem(username: 'alex', imageAsset: AppAssets.avatar2),
    StoryItem(username: 'sude', imageAsset: AppAssets.avatar3),
    StoryItem(username: 'mert', imageAsset: AppAssets.avatar4),
    StoryItem(username: 'elif', imageAsset: AppAssets.avatar1),
    StoryItem(username: 'arda', imageAsset: AppAssets.avatar2),
  ];

  static const List<PostItem> homePosts = [
    PostItem(
      username: 'alex',
      caption: 'Sunset and coffee vibes.',
      likeCount: 482,
      commentCount: 37,
      timeAgo: '2 hours ago',
      location: 'Istanbul',
      avatarAsset: AppAssets.avatar2,
      imagePaths: [AppAssets.post1, AppAssets.post2, AppAssets.post3],
    ),
    PostItem(
      username: 'sude',
      caption: 'Campus day with friends.',
      likeCount: 229,
      commentCount: 14,
      timeAgo: '5 hours ago',
      location: 'Ankara',
      avatarAsset: AppAssets.avatar3,
      imagePaths: [AppAssets.post4, AppAssets.post5],
    ),
    PostItem(
      username: 'mert',
      caption: 'Flutter UI practice continues.',
      likeCount: 913,
      commentCount: 88,
      timeAgo: '1 day ago',
      location: 'Izmir',
      avatarAsset: AppAssets.avatar4,
      imagePaths: [AppAssets.post6, AppAssets.post1, AppAssets.post2],
    ),
  ];

  static const List<String> exploreImages = [
    AppAssets.post1,
    AppAssets.post2,
    AppAssets.post3,
    AppAssets.post4,
    AppAssets.post5,
    AppAssets.post6,
  ];

  static const List<HighlightItem> profileHighlights = [
    HighlightItem(title: 'Travel'),
    HighlightItem(title: 'Work', imageAsset: AppAssets.avatar2),
    HighlightItem(title: 'Friends', imageAsset: AppAssets.avatar3),
    HighlightItem(title: 'Code', imageAsset: AppAssets.avatar4),
    HighlightItem(title: 'New', isAdd: true),
  ];

  static const List<String> profileGridImages = [
    AppAssets.post1,
    AppAssets.post2,
    AppAssets.post3,
    AppAssets.post4,
    AppAssets.post5,
    AppAssets.post6,
  ];
}
