// Bilal Tarafından Yazıldı

import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../../models/post_model.dart';
import '../../../../../services/database_service.dart';
import '../../../../../shared/widgets/network_video_player.dart';
import '../../../../feed/presentation/pages/post_detail_page.dart';

/// Kullanıcının yorum attığı postları gösteren sayfa
class CommentedPostsPage extends StatefulWidget {
  const CommentedPostsPage({super.key});

  @override
  State<CommentedPostsPage> createState() => _CommentedPostsPageState();
}

class _CommentedPostsPageState extends State<CommentedPostsPage> {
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
    _future = _databaseService.getCommentedPosts(uid);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Yorum Atılan Postlar')),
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
                  Icon(Icons.chat_bubble_outline, size: 64, color: Colors.grey),
                  SizedBox(height: 12),
                  Text('Henüz yorum atılan post yok'),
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
                    ? DateFormat('d MMM yyyy').format(post.createdAt!)
                    : '';
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PostDetailPage(
                          username: '',
                          caption: post.caption,
                          likeCount: post.likes,
                          commentCount: post.commentCount,
                          timeAgo: date,
                          imagePaths: const [],
                          imageUrls: [post.imageUrl],
                          mediaType: post.mediaType,
                          postId: post.postId,
                          currentUserId: _auth.currentUser?.uid ?? '',
                          postOwnerId: post.userId,
                        ),
                      ),
                    );
                  },
                  child: post.mediaType == 'video'
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            IgnorePointer(
                              child: NetworkVideoPlayer(
                                videoUrl: post.imageUrl,
                                autoPlay: false,
                                looping: false,
                                muted: true,
                                showPlayOverlay: false,
                                tapBehavior: NetworkVideoTapBehavior.none,
                                fit: BoxFit.cover,
                              ),
                            ),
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
                        )
                      : CachedNetworkImage(
                          imageUrl: post.imageUrl,
                          fit: BoxFit.cover,
                          placeholder: (_, _) =>
                              Container(color: Colors.grey.shade200),
                          errorWidget: (_, _, _) => const Icon(
                            Icons.broken_image,
                            color: Colors.grey,
                          ),
                        ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
