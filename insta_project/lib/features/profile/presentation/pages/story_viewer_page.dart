import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class StoryViewerPage extends StatefulWidget {
  const StoryViewerPage({
    super.key,
    required this.username,
    required this.stories,
    this.canDeleteStories = false,
    this.onDeleteStory,
  });

  final String username;
  final List<Map<String, dynamic>> stories;
  final bool canDeleteStories;
  final Future<void> Function(Map<String, dynamic> story)? onDeleteStory;

  @override
  State<StoryViewerPage> createState() => _StoryViewerPageState();
}

class _StoryViewerPageState extends State<StoryViewerPage> {
  late final PageController _pageController;
  late List<Map<String, dynamic>> _stories;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _stories = List<Map<String, dynamic>>.from(widget.stories);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_stories.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
      return const Scaffold(backgroundColor: Colors.black);
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: _stories.length,
              onPageChanged: (index) => setState(() => _currentIndex = index),
              itemBuilder: (context, index) {
                final story = _stories[index];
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
                      '${widget.username}  ${_currentIndex + 1}/${_stories.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (widget.canDeleteStories && widget.onDeleteStory != null)
                    IconButton(
                      tooltip: 'Story sil',
                      onPressed: _deleteCurrentStory,
                      icon: const Icon(Icons.delete_outline, color: Colors.white),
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

  Future<void> _deleteCurrentStory() async {
    if (_currentIndex < 0 || _currentIndex >= _stories.length) return;
    final story = _stories[_currentIndex];

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Story sil'),
        content: const Text('Bu story silinsin mi?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    try {
      await widget.onDeleteStory?.call(story);
      if (!mounted) return;
      setState(() {
        _stories.removeAt(_currentIndex);
        if (_currentIndex >= _stories.length && _currentIndex > 0) {
          _currentIndex -= 1;
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Story silinemedi: $e')),
      );
    }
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
      final ref = FirebaseFirestore.instance.collection('stories').doc(storyId);
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(ref);
        if (!snap.exists) return;
        final data = snap.data() ?? <String, dynamic>{};
        final viewedBy = (data['viewedBy'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toSet();
        if (viewedBy.contains(uid)) return;
        tx.update(ref, {
          'viewCount': FieldValue.increment(1),
          'viewedBy': FieldValue.arrayUnion([uid]),
        });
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
