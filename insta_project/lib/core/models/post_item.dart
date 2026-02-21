class PostItem {
  const PostItem({
    required this.username,
    required this.caption,
    required this.likeCount,
    required this.commentCount,
    required this.timeAgo,
    required this.location,
    required this.avatarAsset,
    required this.imagePaths,
  });

  final String username;
  final String caption;
  final int likeCount;
  final int commentCount;
  final String timeAgo;
  final String location;
  final String avatarAsset;
  final List<String> imagePaths;
}
