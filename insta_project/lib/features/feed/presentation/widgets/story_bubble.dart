import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

class StoryBubble extends StatefulWidget {
  const StoryBubble({
    super.key,
    required this.username,
    this.imageAsset,
    this.imageUrl,
    this.onTap,
  });

  final String username;
  final String? imageAsset;
  final String? imageUrl;
  final VoidCallback? onTap;

  @override
  State<StoryBubble> createState() => _StoryBubbleState();
}

class _StoryBubbleState extends State<StoryBubble> {
  double _scale = 1.0;

  @override
  Widget build(BuildContext context) {
    final ImageProvider? avatarImage = (widget.imageUrl != null &&
            widget.imageUrl!.isNotEmpty)
        ? CachedNetworkImageProvider(widget.imageUrl!)
        : (widget.imageAsset != null ? AssetImage(widget.imageAsset!) : null);

    return Semantics(
      button: true,
      label: '${widget.username} story',
      hint: 'Opens profile page',
      child: GestureDetector(
        onTapDown: (_) => setState(() => _scale = 0.94),
        onTapUp: (_) => setState(() => _scale = 1.0),
        onTapCancel: () => setState(() => _scale = 1.0),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _scale,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOut,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(40),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Color(0xFFF58529), Color(0xFFDD2A7B)],
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 29,
                    backgroundColor: Colors.white,
                    child: CircleAvatar(
                      radius: 27,
                      backgroundImage: avatarImage,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(widget.username, style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
