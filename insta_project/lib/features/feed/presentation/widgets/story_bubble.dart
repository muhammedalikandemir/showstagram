import 'package:flutter/material.dart';
import '../../../../shared/widgets/story_aware_avatar.dart';

class StoryBubble extends StatefulWidget {
  const StoryBubble({
    super.key,
    required this.userId,
    required this.username,
    this.imageAsset,
    this.imageUrl,
    this.onTapNoStory,
  });

  final String userId;
  final String username;
  final String? imageAsset;
  final String? imageUrl;
  final VoidCallback? onTapNoStory;

  @override
  State<StoryBubble> createState() => _StoryBubbleState();
}

class _StoryBubbleState extends State<StoryBubble> {
  double _scale = 1.0;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${widget.username} story',
      hint: 'Opens profile page',
      child: GestureDetector(
        onTapDown: (_) => setState(() => _scale = 0.94),
        onTapUp: (_) => setState(() => _scale = 1.0),
        onTapCancel: () => setState(() => _scale = 1.0),
        child: AnimatedScale(
          scale: _scale,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              StoryAwareAvatar(
                userId: widget.userId,
                username: widget.username,
                avatarUrl: widget.imageUrl,
                radius: 29,
                onTapNoStory: widget.onTapNoStory,
              ),
              const SizedBox(height: 6),
              Text(widget.username, style: const TextStyle(fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}
