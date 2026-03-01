import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../features/profile/presentation/pages/story_viewer_page.dart';
import '../../services/database_service.dart';

class StoryAwareAvatar extends StatelessWidget {
  const StoryAwareAvatar({
    super.key,
    required this.userId,
    required this.username,
    this.avatarUrl,
    this.radius = 20,
    this.onTapNoStory,
  });

  final String userId;
  final String username;
  final String? avatarUrl;
  final double radius;
  final VoidCallback? onTapNoStory;

  @override
  Widget build(BuildContext context) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    final hasAvatar = avatarUrl != null && avatarUrl!.isNotEmpty;

    final avatarCore = CircleAvatar(
      radius: radius,
      backgroundColor: hasAvatar ? null : const Color(0xFFD81B3A),
      backgroundImage: hasAvatar ? CachedNetworkImageProvider(avatarUrl!) : null,
      child: hasAvatar
          ? null
          : Icon(Icons.person, size: radius * 0.9, color: Colors.white),
    );

    if (userId.isEmpty) {
      return GestureDetector(onTap: onTapNoStory, child: avatarCore);
    }

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: DatabaseService().getActiveStories(userId),
      builder: (context, snapshot) {
        final stories = snapshot.data ?? <Map<String, dynamic>>[];
        final hasActiveStory = stories.isNotEmpty;
        final hasUnseenStory = stories.any((story) {
          final viewedBy = (story['viewedBy'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toSet();
          return !viewedBy.contains(currentUserId);
        });

        final child = Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: hasActiveStory && hasUnseenStory
                ? const LinearGradient(
                    colors: [Color(0xFFE53935), Color(0xFFB71C1C)],
                  )
                : null,
          ),
          child: CircleAvatar(
            radius: radius,
            backgroundColor: Colors.white,
            child: CircleAvatar(
              radius: radius - 2,
              backgroundColor: hasAvatar ? null : const Color(0xFFD81B3A),
              backgroundImage:
                  hasAvatar ? CachedNetworkImageProvider(avatarUrl!) : null,
              child: hasAvatar
                  ? null
                  : Icon(Icons.person, size: radius * 0.9, color: Colors.white),
            ),
          ),
        );

        return GestureDetector(
          onTap: () {
            if (hasActiveStory) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => StoryViewerPage(
                    username: username,
                    stories: stories,
                  ),
                ),
              );
              return;
            }
            onTapNoStory?.call();
          },
          child: child,
        );
      },
    );
  }
}
