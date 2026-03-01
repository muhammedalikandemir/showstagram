// Bilal Tarafından Yazıldı

import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../../models/post_model.dart';
import '../../../../../services/database_service.dart';
import '../../../../../shared/widgets/video_cover_image.dart';
import '../../../../feed/presentation/pages/post_detail_page.dart';
import '../../../../reels/presentation/pages/reels_page.dart';

/// Kaydedilen postları gösteren sayfa
class SavedPostsPage extends StatefulWidget {
  const SavedPostsPage({super.key});

  @override
  State<SavedPostsPage> createState() => _SavedPostsPageState();
}

class _SavedPostsPageState extends State<SavedPostsPage> {
  final _databaseService = DatabaseService();
  final _auth = FirebaseAuth.instance;

  late Future<List<PostModel>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final uid = _auth.currentUser?.uid ?? '';
    _future = _databaseService.getSavedPosts(uid);
  }

  Widget _buildGridTile(PostModel post) {
    return Stack(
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
            placeholder: (_, _) => Container(color: Colors.grey.shade200),
            errorWidget: (_, _, _) => Container(
              color: Colors.grey.shade300,
              alignment: Alignment.center,
              child: const Icon(Icons.broken_image, color: Colors.grey),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kaydedilen Postlar')),
      body: FutureBuilder<List<PostModel>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Hata: ${snapshot.error}'));
          }
          final posts = (snapshot.data ?? [])
              .where((p) => p.imageUrl.isNotEmpty)
              .toList();
          if (posts.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.bookmark_outline, size: 64, color: Colors.grey),
                  SizedBox(height: 12),
                  Text('Henüz kaydedilen post yok'),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              setState(() => _load());
            },
            child: GridView.builder(
              itemCount: posts.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 2,
                mainAxisSpacing: 2,
              ),
              itemBuilder: (context, i) {
                final post = posts[i];
                final date = post.createdAt != null
                    ? DateFormat('dd MMM yyyy • HH:mm').format(post.createdAt!)
                    : '';
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (post.isVideo) {
                      final savedReels = posts
                          .where((p) => p.isVideo)
                          .where((p) => p.effectivePlaybackUrl.isNotEmpty)
                          .toList();
                      final initialIndex = savedReels.indexWhere(
                        (p) => p.postId == post.postId,
                      );
                      if (savedReels.isNotEmpty) {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ReelsPage(
                              initialReels: savedReels,
                              initialIndex: initialIndex < 0 ? 0 : initialIndex,
                            ),
                          ),
                        );
                        return;
                      }
                    }
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PostDetailPage(
                          username: '',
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
                          currentUserId: _auth.currentUser?.uid ?? '',
                          postOwnerId: post.userId,
                          posterUrl: post.effectivePosterUrl,
                          isMediaReadyForPlayback: post.isReadyForPlayback,
                        ),
                      ),
                    );
                  },
                  child: _buildGridTile(post),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
