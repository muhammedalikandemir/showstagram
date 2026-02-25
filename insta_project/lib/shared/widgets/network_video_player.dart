import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

enum NetworkVideoTapBehavior {
  togglePlay,
  toggleMute,
  none,
}

class NetworkVideoPlayer extends StatefulWidget {
  const NetworkVideoPlayer({
    super.key,
    required this.videoUrl,
    this.autoPlay = true,
    this.looping = true,
    this.fit = BoxFit.cover,
    this.showPlayOverlay = true,
    this.muted = true,
    this.tapBehavior = NetworkVideoTapBehavior.togglePlay,
    this.showMuteBadge = false,
    this.onMuteChanged,
  });

  final String videoUrl;
  final bool autoPlay;
  final bool looping;
  final BoxFit fit;
  final bool showPlayOverlay;
  final bool muted;
  final NetworkVideoTapBehavior tapBehavior;
  final bool showMuteBadge;
  final ValueChanged<bool>? onMuteChanged;

  @override
  State<NetworkVideoPlayer> createState() => _NetworkVideoPlayerState();
}

class _NetworkVideoPlayerState extends State<NetworkVideoPlayer> {
  VideoPlayerController? _controller;
  bool _isLoading = true;
  bool _hasError = false;
  late bool _isMuted;

  @override
  void initState() {
    super.initState();
    _isMuted = widget.muted;
    _initController();
  }

  @override
  void didUpdateWidget(covariant NetworkVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl != widget.videoUrl) {
      _disposeController();
      _isMuted = widget.muted;
      _initController();
      return;
    }
    if (oldWidget.muted != widget.muted && _controller != null) {
      _isMuted = widget.muted;
      _controller!.setVolume(_isMuted ? 0 : 1);
    }
  }

  Future<void> _initController() async {
    try {
      final controller = VideoPlayerController.networkUrl(
        Uri.parse(widget.videoUrl),
      );
      _controller = controller;
      await controller.initialize();
      await controller.setLooping(widget.looping);
      await controller.setVolume(_isMuted ? 0 : 1);
      if (widget.autoPlay) {
        await controller.play();
      }
      if (!mounted) return;
      setState(() => _isLoading = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    }
  }

  Future<void> _handleTap() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    switch (widget.tapBehavior) {
      case NetworkVideoTapBehavior.toggleMute:
        _isMuted = !_isMuted;
        await controller.setVolume(_isMuted ? 0 : 1);
        widget.onMuteChanged?.call(_isMuted);
        break;
      case NetworkVideoTapBehavior.none:
        break;
      case NetworkVideoTapBehavior.togglePlay:
        if (controller.value.isPlaying) {
          await controller.pause();
        } else {
          await controller.play();
        }
        break;
    }

    if (!mounted) return;
    setState(() {});
  }

  Future<void> _disposeController() async {
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      await controller.dispose();
    }
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    if (_isLoading) {
      return Container(
        color: Colors.black,
        alignment: Alignment.center,
        child: const CircularProgressIndicator(),
      );
    }

    if (_hasError || controller == null || !controller.value.isInitialized) {
      return Container(
        color: Colors.black,
        alignment: Alignment.center,
        child: const Icon(Icons.broken_image_outlined, color: Colors.white70),
      );
    }

    return ClipRect(
      child: GestureDetector(
        onTap: _handleTap,
        child: Stack(
          alignment: Alignment.center,
          fit: StackFit.expand,
          children: [
            FittedBox(
              fit: widget.fit,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(
                width: controller.value.size.width,
                height: controller.value.size.height,
                child: VideoPlayer(controller),
              ),
            ),
            if (widget.showPlayOverlay && !controller.value.isPlaying)
              Center(
                child: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(27),
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 36,
                  ),
                ),
              ),
            if (widget.showMuteBadge)
              Positioned(
                right: 10,
                top: 10,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    _isMuted ? Icons.volume_off : Icons.volume_up,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
