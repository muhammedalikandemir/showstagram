import 'dart:collection';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../core/navigation/app_route_observer.dart';

enum NetworkVideoTapBehavior {
  togglePlay,
  toggleMute,
  none,
}

class NetworkVideoPlayer extends StatefulWidget {
  const NetworkVideoPlayer({
    super.key,
    required this.videoUrl,
    this.thumbnailUrl,
    this.isPlaybackAllowed = true,
    this.autoPlay = true,
    this.looping = true,
    this.fit = BoxFit.cover,
    this.showPlayOverlay = true,
    this.muted = true,
    this.tapBehavior = NetworkVideoTapBehavior.togglePlay,
    this.showMuteBadge = false,
    this.onMuteChanged,
    this.onInitialized,
  });

  final String videoUrl;
  final String? thumbnailUrl;
  final bool isPlaybackAllowed;
  final bool autoPlay;
  final bool looping;
  final BoxFit fit;
  final bool showPlayOverlay;
  final bool muted;
  final NetworkVideoTapBehavior tapBehavior;
  final bool showMuteBadge;
  final ValueChanged<bool>? onMuteChanged;
  final VoidCallback? onInitialized;

  static Future<void> prefetch(String videoUrl) async {
    await _NetworkVideoControllerCache.prefetch(videoUrl);
  }

  @override
  State<NetworkVideoPlayer> createState() => _NetworkVideoPlayerState();
}

class _NetworkVideoPlayerState extends State<NetworkVideoPlayer>
    with WidgetsBindingObserver, RouteAware {
  static const int _maxInitRetryCount = 1;
  static const Duration _retryDelay = Duration(milliseconds: 700);
  static int _nextPlayerId = 0;
  late final int _playerId;
  VideoPlayerController? _controller;
  String? _controllerUrl;
  bool _isLoading = true;
  bool _hasError = false;
  late bool _isMuted;
  int _initGeneration = 0;
  bool _isAppActive = true;
  bool _isTickerModeActive = true;
  bool _isRouteVisible = true;
  bool _pausedBySystem = false;
  int _initRetryCount = 0;
  ModalRoute<dynamic>? _subscribedRoute;

  @override
  void initState() {
    super.initState();
    _playerId = ++_nextPlayerId;
    WidgetsBinding.instance.addObserver(this);
    _isMuted = widget.muted;
    _initController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isTickerModeActive = TickerMode.valuesOf(context).enabled;
    if (_isTickerModeActive != isTickerModeActive) {
      _isTickerModeActive = isTickerModeActive;
      _syncPlaybackState();
    }
    final route = ModalRoute.of(context);
    if (_subscribedRoute != route) {
      if (_subscribedRoute is PageRoute<dynamic>) {
        appRouteObserver.unsubscribe(this);
      }
      _subscribedRoute = route;
      if (route is PageRoute<dynamic>) {
        appRouteObserver.subscribe(this, route);
      }
    }
  }

  @override
  void didUpdateWidget(covariant NetworkVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl != widget.videoUrl) {
      _releaseCurrentController();
      _isMuted = widget.muted;
      _isLoading = true;
      _hasError = false;
      _initRetryCount = 0;
      _initController();
      return;
    }
    if (oldWidget.autoPlay != widget.autoPlay) {
      _syncPlaybackState();
    }
    if (oldWidget.isPlaybackAllowed != widget.isPlaybackAllowed) {
      _syncPlaybackState();
    }
    if (oldWidget.muted != widget.muted && _controller != null) {
      _isMuted = widget.muted;
      _controller!.setVolume(_isMuted ? 0 : 1);
    }
  }

  Future<void> _initController() async {
    final generation = ++_initGeneration;
    final videoUrl = widget.videoUrl;
    final stopwatch = Stopwatch()..start();
    final wasWarm = _NetworkVideoControllerCache.contains(videoUrl);
    try {
      final controller = await _NetworkVideoControllerCache.acquire(videoUrl);
      if (!mounted || generation != _initGeneration) {
        await _NetworkVideoControllerCache.release(videoUrl);
        return;
      }
      _controller = controller;
      _controllerUrl = videoUrl;
      await controller.setLooping(widget.looping);
      await controller.setVolume(_isMuted ? 0 : 1);
      if (widget.autoPlay && widget.isPlaybackAllowed) {
        await _playExclusively();
      }
      await _syncPlaybackState();
      if (!mounted) return;
      debugPrint(
        '[VideoInit] url=${videoUrl.hashCode} warm=$wasWarm '
        'ms=${stopwatch.elapsedMilliseconds}',
      );
      widget.onInitialized?.call();
      _initRetryCount = 0;
      setState(() => _isLoading = false);
    } catch (_) {
      if (!mounted || generation != _initGeneration) return;
      if (_initRetryCount < _maxInitRetryCount) {
        _initRetryCount++;
        await _releaseCurrentController();
        setState(() {
          _isLoading = true;
          _hasError = false;
        });
        await Future<void>.delayed(_retryDelay);
        if (!mounted || generation != _initGeneration) return;
        await _initController();
        return;
      }
      if (!mounted) return;
      debugPrint(
        '[VideoInit] failed url=${videoUrl.hashCode} warm=$wasWarm '
        'ms=${stopwatch.elapsedMilliseconds}',
      );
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
        if (!widget.isPlaybackAllowed) {
          return;
        }
        if (controller.value.isPlaying) {
          await _pauseCurrent();
          _pausedBySystem = false;
        } else {
          await _playExclusively();
          _pausedBySystem = false;
        }
        break;
    }

    if (!mounted) return;
    setState(() {});
  }

  Future<void> _releaseCurrentController() async {
    final controller = _controller;
    final controllerUrl = _controllerUrl;
    if (controller != null) {
      await _GlobalPlaybackCoordinator.unregister(_playerId, controller);
    }
    _controller = null;
    _controllerUrl = null;
    if (controller != null && controllerUrl != null) {
      await _NetworkVideoControllerCache.release(controllerUrl);
    }
  }

  @override
  void dispose() {
    _initGeneration++;
    WidgetsBinding.instance.removeObserver(this);
    if (_subscribedRoute is PageRoute<dynamic>) {
      appRouteObserver.unsubscribe(this);
    }
    _releaseCurrentController();
    super.dispose();
  }

  @override
  void didPush() {
    _isRouteVisible = true;
    _syncPlaybackState();
  }

  @override
  void didPushNext() {
    _isRouteVisible = false;
    _syncPlaybackState();
  }

  @override
  void didPopNext() {
    _isRouteVisible = true;
    _pausedBySystem = true;
    _syncPlaybackState();
  }

  @override
  void didPop() {
    _isRouteVisible = false;
    _syncPlaybackState();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final appActive = state == AppLifecycleState.resumed;
    if (_isAppActive == appActive) return;
    _isAppActive = appActive;
    _syncPlaybackState();
  }

  Future<void> _syncPlaybackState() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final shouldPause =
        !_isAppActive ||
        !_isTickerModeActive ||
        !_isRouteVisible ||
        !widget.isPlaybackAllowed;
    if (shouldPause) {
      await _pauseCurrent();
      _pausedBySystem = true;
      return;
    }
    if (widget.autoPlay && widget.isPlaybackAllowed && _pausedBySystem && !controller.value.isPlaying) {
      await _playExclusively();
      _pausedBySystem = false;
    }
  }

  Future<void> _playExclusively() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    await _GlobalPlaybackCoordinator.activate(_playerId, controller);
  }

  Future<void> _pauseCurrent() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (controller.value.isPlaying) {
      await controller.pause();
    }
    await _GlobalPlaybackCoordinator.onPaused(_playerId, controller);
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    if (_isLoading) {
      return _buildLoadingPlaceholder();
    }

    if (_hasError || controller == null || !controller.value.isInitialized) {
      return _buildErrorPlaceholder();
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

  Widget _buildLoadingPlaceholder() {
    final thumb = (widget.thumbnailUrl ?? '').trim();
    if (thumb.isNotEmpty) {
      return Stack(
        fit: StackFit.expand,
        children: [
          CachedNetworkImage(
            imageUrl: thumb,
            fit: widget.fit,
            placeholder: (_, _) => Container(color: Colors.black),
            errorWidget: (_, _, _) => Container(color: Colors.black),
          ),
          const Center(child: CircularProgressIndicator()),
        ],
      );
    }
    return Container(
      color: Colors.black,
      alignment: Alignment.center,
      child: const CircularProgressIndicator(),
    );
  }

  Widget _buildErrorPlaceholder() {
    final thumb = (widget.thumbnailUrl ?? '').trim();
    if (thumb.isNotEmpty) {
      return Stack(
        fit: StackFit.expand,
        children: [
          CachedNetworkImage(
            imageUrl: thumb,
            fit: widget.fit,
            placeholder: (_, _) => Container(color: Colors.black),
            errorWidget: (_, _, _) => Container(color: Colors.black),
          ),
          Container(
            color: Colors.black45,
            alignment: Alignment.center,
            child: const Icon(
              Icons.play_circle_outline_rounded,
              color: Colors.white70,
              size: 48,
            ),
          ),
        ],
      );
    }
    return Container(
      color: Colors.black,
      alignment: Alignment.center,
      child: const Icon(Icons.broken_image_outlined, color: Colors.white70),
    );
  }
}

class _CachedControllerEntry {
  _CachedControllerEntry(this.controller);

  final VideoPlayerController controller;
  int refCount = 0;
}

class _NetworkVideoControllerCache {
  static const int _maxCachedControllers = 5;
  static final LinkedHashMap<String, _CachedControllerEntry> _entries =
      LinkedHashMap<String, _CachedControllerEntry>();
  static final Map<String, Future<VideoPlayerController>> _pending =
      <String, Future<VideoPlayerController>>{};

  static Future<VideoPlayerController> acquire(String videoUrl) async {
    var entry = _entries[videoUrl];
    if (entry == null) {
      final controller = await _getOrCreateController(videoUrl);
      entry = _entries[videoUrl]!;
      _touch(videoUrl, entry);
      if (!controller.value.isInitialized) {
        await controller.initialize();
      }
    } else {
      _touch(videoUrl, entry);
    }
    entry.refCount++;
    await _evictIfNeeded();
    return entry.controller;
  }

  static Future<void> release(String videoUrl) async {
    final entry = _entries[videoUrl];
    if (entry == null) return;
    if (entry.refCount > 0) {
      entry.refCount--;
    }
    _touch(videoUrl, entry);
    await _evictIfNeeded();
  }

  static Future<void> prefetch(String videoUrl) async {
    try {
      await _getOrCreateController(videoUrl);
      await _evictIfNeeded();
    } catch (_) {
      // Prefetch best-effort; do not fail UI flow.
    }
  }

  static bool contains(String videoUrl) => _entries.containsKey(videoUrl);

  static Future<VideoPlayerController> _getOrCreateController(
    String videoUrl,
  ) async {
    final existing = _entries[videoUrl];
    if (existing != null) return existing.controller;

    final pending = _pending[videoUrl];
    if (pending != null) {
      return pending;
    }

    final future = () async {
      final controller = VideoPlayerController.networkUrl(Uri.parse(videoUrl));
      await controller.initialize();
      _entries[videoUrl] = _CachedControllerEntry(controller);
      return controller;
    }();

    _pending[videoUrl] = future;
    try {
      return await future;
    } finally {
      _pending.remove(videoUrl);
    }
  }

  static void _touch(String key, _CachedControllerEntry entry) {
    _entries.remove(key);
    _entries[key] = entry;
  }

  static Future<void> _evictIfNeeded() async {
    if (_entries.length <= _maxCachedControllers) return;
    final removable = _entries.entries
        .where((entry) => entry.value.refCount == 0)
        .map((entry) => entry.key)
        .toList();
    for (final key in removable) {
      if (_entries.length <= _maxCachedControllers) break;
      final entry = _entries.remove(key);
      if (entry != null) {
        await entry.controller.dispose();
      }
    }
  }
}

class _GlobalPlaybackCoordinator {
  static int? _activePlayerId;
  static VideoPlayerController? _activeController;

  static Future<void> activate(
    int playerId,
    VideoPlayerController controller,
  ) async {
    if (_activePlayerId != null &&
        _activePlayerId != playerId &&
        _activeController != null &&
        _activeController!.value.isInitialized &&
        _activeController!.value.isPlaying) {
      await _activeController!.pause();
    }
    _activePlayerId = playerId;
    _activeController = controller;
    if (!controller.value.isPlaying) {
      await controller.play();
    }
  }

  static Future<void> onPaused(
    int playerId,
    VideoPlayerController controller,
  ) async {
    if (_activePlayerId == playerId && identical(_activeController, controller)) {
      _activePlayerId = null;
      _activeController = null;
    }
  }

  static Future<void> unregister(
    int playerId,
    VideoPlayerController controller,
  ) async {
    if (controller.value.isInitialized && controller.value.isPlaying) {
      await controller.pause();
    }
    if (_activePlayerId == playerId && identical(_activeController, controller)) {
      _activePlayerId = null;
      _activeController = null;
    }
  }
}
