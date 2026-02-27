import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import 'package:insta_project/shared/widgets/network_video_player.dart';

class VideoCoverImage extends StatefulWidget {
  const VideoCoverImage({
    super.key,
    required this.videoUrl,
    this.thumbnailUrl,
    this.fit = BoxFit.cover,
    this.allowRuntimeGeneration = false,
    this.allowVideoFrameFallback = false,
  });

  final String videoUrl;
  final String? thumbnailUrl;
  final BoxFit fit;
  final bool allowRuntimeGeneration;
  final bool allowVideoFrameFallback;

  @override
  State<VideoCoverImage> createState() => _VideoCoverImageState();
}

class _VideoCoverImageState extends State<VideoCoverImage> {
  static final Map<String, Uint8List> _memoryThumbCache = <String, Uint8List>{};
  late Future<Uint8List?> _thumbnailFuture;

  @override
  void initState() {
    super.initState();
    _thumbnailFuture = _loadThumbnail();
  }

  @override
  void didUpdateWidget(covariant VideoCoverImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl != widget.videoUrl ||
        oldWidget.thumbnailUrl != widget.thumbnailUrl ||
        oldWidget.allowRuntimeGeneration != widget.allowRuntimeGeneration) {
      _thumbnailFuture = _loadThumbnail();
    }
  }

  Future<Uint8List?> _loadThumbnail() async {
    if (!widget.allowRuntimeGeneration) return null;
    if (_memoryThumbCache.containsKey(widget.videoUrl)) {
      return _memoryThumbCache[widget.videoUrl];
    }
    try {
      final bytes = await VideoThumbnail.thumbnailData(
        video: widget.videoUrl,
        imageFormat: ImageFormat.JPEG,
        maxWidth: 320,
        quality: 40,
        timeMs: 0,
      ).timeout(const Duration(milliseconds: 1200));
      if (bytes != null && bytes.isNotEmpty) {
        _memoryThumbCache[widget.videoUrl] = bytes;
      }
      return bytes;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final normalizedThumbnail = (widget.thumbnailUrl ?? '').trim();
    if (normalizedThumbnail.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: normalizedThumbnail,
        fit: widget.fit,
        placeholder: (_, _) => Container(color: Colors.black12),
        errorWidget: (_, _, _) => _fallback(),
      );
    }

    return FutureBuilder<Uint8List?>(
      future: _thumbnailFuture,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes != null && bytes.isNotEmpty) {
          return Image.memory(
            bytes,
            fit: widget.fit,
            width: double.infinity,
            height: double.infinity,
            gaplessPlayback: true,
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Container(color: Colors.black12);
        }
        if (widget.allowVideoFrameFallback) {
          return NetworkVideoPlayer(
            videoUrl: widget.videoUrl,
            autoPlay: false,
            looping: false,
            fit: widget.fit,
            showPlayOverlay: false,
            muted: true,
            tapBehavior: NetworkVideoTapBehavior.none,
          );
        }
        return _fallback();
      },
    );
  }

  Widget _fallback() {
    return Container(
      color: Colors.black87,
      alignment: Alignment.center,
      child: const Icon(
        Icons.play_circle_fill_rounded,
        size: 42,
        color: Colors.white70,
      ),
    );
  }
}
