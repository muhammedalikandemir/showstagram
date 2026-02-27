import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../models/post_model.dart';
import '../../../../models/user_model.dart';
import '../../../../services/database_service.dart';
import '../../../../shared/widgets/video_cover_image.dart';
import '../../../feed/presentation/pages/post_detail_page.dart';
import '../../../reels/presentation/pages/reels_page.dart';

class HashtagPostsPage extends StatelessWidget {
  const HashtagPostsPage({
    super.key,
    required this.hashtag,
    this.currentUserId,
    this.sourcePostId,
  });

  final String hashtag;
  final String? currentUserId;
  final String? sourcePostId;

  @override
  Widget build(BuildContext context) {
    final db = DatabaseService();
    final normalized = hashtag.trim().toLowerCase();

    return Scaffold(
      appBar: AppBar(title: Text('#$normalized')),
      body: StreamBuilder<List<PostModel>>(
        stream: db.getPostsByHashtag(normalized),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text('Hashtag gönderileri yüklenemedi: ${snapshot.error}'),
            );
          }

          final posts = snapshot.data ?? <PostModel>[];
          if (posts.isEmpty) {
            return Center(
              child: Text('#$normalized için gönderi yok'),
            );
          }

          final userIds = posts.map((p) => p.userId).toSet().toList();
          return FutureBuilder<List<UserModel>>(
            future: db.getUsersByIds(userIds),
            builder: (context, usersSnapshot) {
              final userMap = <String, UserModel>{
                for (final user in (usersSnapshot.data ?? <UserModel>[]))
                  user.uid: user,
              };

              return GridView.builder(
                itemCount: posts.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 2,
                  mainAxisSpacing: 2,
                ),
              itemBuilder: (context, index) {
                final post = posts[index];
                void openPost() {
                  if (sourcePostId != null && sourcePostId == post.postId) {
                    Navigator.of(context).maybePop();
                    return;
                  }

                  if (post.mediaType == 'video') {
                    if (!post.isReadyForPlayback) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Video işleniyor. Birazdan izlenebilir olacak.',
                          ),
                        ),
                      );
                      return;
                    }
                    final videoPosts =
                        posts
                            .where((p) => p.mediaType == 'video' && p.isReadyForPlayback)
                            .toList();
                    final initialIndex =
                        videoPosts.indexWhere((p) => p.postId == post.postId);
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ReelsPage(
                          initialReels: videoPosts,
                          initialIndex: initialIndex >= 0 ? initialIndex : 0,
                        ),
                      ),
                    );
                    return;
                  }

                  final owner = userMap[post.userId];
                  final ownerName = (owner?.username.isNotEmpty ?? false)
                      ? owner!.username
                      : (owner?.displayName.isNotEmpty ?? false)
                          ? owner!.displayName
                          : 'user';
                  final date = post.createdAt != null
                      ? DateFormat('dd MMM yyyy • HH:mm').format(post.createdAt!)
                      : 'Tarih bilinmiyor';

                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PostDetailPage(
                        username: ownerName,
                        caption: post.caption,
                        likeCount: post.likes,
                        commentCount: post.commentCount,
                        timeAgo: date,
                        imagePaths: const [],
                        imageUrls: [
                          post.isVideo
                              ? post.effectivePlaybackUrl
                              : post.effectiveImageFullUrl,
                        ],
                        mediaType: post.mediaType,
                        postId: post.postId,
                        currentUserId: currentUserId,
                        postOwnerId: post.userId,
                        posterUrl: post.effectivePosterUrl,
                        isMediaReadyForPlayback: post.isReadyForPlayback,
                      ),
                    ),
                  );
                }

                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: openPost,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (post.mediaType == 'video')
                        VideoCoverImage(
                          videoUrl: post.effectivePlaybackUrl.isNotEmpty
                              ? post.effectivePlaybackUrl
                              : post.imageUrl,
                          thumbnailUrl: post.effectivePosterUrl,
                          fit: BoxFit.cover,
                        )
                      else
                        CachedNetworkImage(
                          imageUrl: post.effectiveImageThumbUrl,
                          fit: BoxFit.cover,
                          placeholder: (_, _) =>
                              Container(color: Colors.grey.shade200),
                          errorWidget: (_, _, _) => Container(
                            color: Colors.grey.shade300,
                            alignment: Alignment.center,
                            child: const Icon(Icons.broken_image_outlined),
                          ),
                        ),
                      if (post.mediaType == 'video')
                        Positioned.fill(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: openPost,
                          ),
                        ),
                      if (post.mediaType == 'video')
                        const Positioned(
                          right: 6,
                          top: 6,
                          child: Icon(
                            Icons.movie_creation_outlined,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                    ],
                  ),
                );
              },
              );
            },
          );
        },
      ),
    );
  }
}
