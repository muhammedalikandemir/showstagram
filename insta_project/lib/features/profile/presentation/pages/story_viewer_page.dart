import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class StoryViewerPage extends StatefulWidget {
  const StoryViewerPage({
    super.key,
    required this.username,
    required this.stories,
  });

  final String username;
  final List<Map<String, dynamic>> stories;

  @override
  State<StoryViewerPage> createState() => _StoryViewerPageState();
}

class _StoryViewerPageState extends State<StoryViewerPage> {
  late final PageController _pageController;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: widget.stories.length,
              onPageChanged: (index) => setState(() => _currentIndex = index),
              itemBuilder: (context, index) {
                final story = widget.stories[index];
                final mediaUrl  = (story['mediaUrl']  ?? '').toString();
                final mediaType = (story['mediaType'] ?? 'image').toString();
                final storyId   = (story['id']        ?? '').toString();
                final currentUserId =
                    FirebaseAuth.instance.currentUser?.uid ?? '';

                return _StoryMediaView(
                  mediaUrl: mediaUrl,
                  mediaType: mediaType,
                  storyId: storyId,
                  currentUserId: currentUserId,
                );
              },
            ),
            Positioned(
              top: 12,
              left: 12,
              right: 12,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${widget.username}  ${_currentIndex + 1}/${widget.stories.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, color: Colors.white),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StoryMediaView extends StatefulWidget {
  const _StoryMediaView({
    required this.mediaUrl,
    required this.mediaType,
    required this.storyId,
    required this.currentUserId,
  });

  final String mediaUrl;
  final String mediaType;
  final String storyId;
  final String currentUserId;

  @override
  State<_StoryMediaView> createState() => _StoryMediaViewState();
}

class _StoryMediaViewState extends State<_StoryMediaView> {
  VideoPlayerController? _videoController;

  bool get _isVideo => widget.mediaType == 'video';

  @override
  void initState() {
    super.initState();
    if (_isVideo && widget.mediaUrl.isNotEmpty) {
      _videoController = VideoPlayerController.networkUrl(
        Uri.parse(widget.mediaUrl),
      )
        ..initialize().then((_) {
          if (!mounted) return;
          setState(() {});
          _videoController?.play();
          _videoController?.setLooping(true);
        });
    }
    // Görüntülenme sayacını güncelle (hata fırlasa bile sessizce geç)
    _recordView();
  }

  /// Story görüntülendiğinde viewCount'u artır ve viewedBy'a ekle.
  Future<void> _recordView() async {
    final storyId = widget.storyId;
    final uid = widget.currentUserId;
    if (storyId.isEmpty || uid.isEmpty) return;
    try {
      await FirebaseFirestore.instance
          .collection('stories')
          .doc(storyId)
          .update({
        'viewCount': FieldValue.increment(1),
        'viewedBy': FieldValue.arrayUnion([uid]),
      });
    } catch (_) {
      // Sessizce geç — görüntüleme takibi kritik değil
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.mediaUrl.isEmpty) {
      return const Center(
        child: Icon(Icons.broken_image_outlined, color: Colors.white, size: 48),
      );
    }

    if (_isVideo) {
      final controller = _videoController;
      if (controller == null || !controller.value.isInitialized) {
        return const Center(child: CircularProgressIndicator(color: Colors.white));
      }

      return Center(
        child: AspectRatio(
          aspectRatio: controller.value.aspectRatio,
          child: VideoPlayer(controller),
        ),
      );
    }

    return Center(
      child: Image.network(
        widget.mediaUrl,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) {
          return const Icon(Icons.broken_image_outlined, color: Colors.white, size: 48);
        },
      ),
    );
  }
}
