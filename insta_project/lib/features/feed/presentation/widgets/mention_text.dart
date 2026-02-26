import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../services/database_service.dart';
import '../../../search/presentation/pages/hashtag_posts_page.dart';
import '../../../profile/presentation/pages/profile_page.dart';
import '../../../profile/presentation/pages/user_profile_page.dart';

class MentionText extends StatelessWidget {
  const MentionText({
    super.key,
    required this.text,
    this.style,
    this.mentionStyle,
    this.hashtagStyle,
    this.currentUserId,
    this.sourcePostId,
    this.maxLines,
    this.overflow = TextOverflow.clip,
  });

  static final RegExp _hashtagRegex = RegExp(r'#([a-zA-Z0-9_]{1,50})');
  static final RegExp _tokenRegex =
      RegExp(r'(@[a-zA-Z0-9._]{3,30})|(#([a-zA-Z0-9_]{1,50}))');
  static final DatabaseService _databaseService = DatabaseService();

  final String text;
  final TextStyle? style;
  final TextStyle? mentionStyle;
  final TextStyle? hashtagStyle;
  final String? currentUserId;
  final String? sourcePostId;
  final int? maxLines;
  final TextOverflow overflow;

  @override
  Widget build(BuildContext context) {
    return RichText(
      maxLines: maxLines,
      overflow: overflow,
      text: TextSpan(
        style: style ?? DefaultTextStyle.of(context).style,
        children: _buildSpans(context),
      ),
    );
  }

  List<InlineSpan> _buildSpans(BuildContext context) {
    final spans = <InlineSpan>[];
    var start = 0;
    final effectiveMentionStyle =
        (mentionStyle ?? style)?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.w700,
        ) ??
        TextStyle(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.w700,
        );
    final effectiveHashtagStyle =
        (hashtagStyle ?? style)?.copyWith(
          color: Theme.of(context).colorScheme.secondary,
          fontWeight: FontWeight.w700,
        ) ??
        TextStyle(
          color: Theme.of(context).colorScheme.secondary,
          fontWeight: FontWeight.w700,
        );

    for (final match in _tokenRegex.allMatches(text)) {
      if (match.start > start) {
        spans.add(TextSpan(text: text.substring(start, match.start)));
      }

      final token = (match.group(0) ?? '').trim();
      if (token.startsWith('@')) {
        final username = token.substring(1).trim();
        spans.add(
          TextSpan(
            text: token,
            style: effectiveMentionStyle,
            recognizer: TapGestureRecognizer()
              ..onTap = () => _openMentionProfile(context, username),
          ),
        );
      } else if (token.startsWith('#')) {
        final hashtag = token.substring(1).trim().toLowerCase();
        if (_hashtagRegex.hasMatch(token)) {
          spans.add(
            TextSpan(
              text: token,
              style: effectiveHashtagStyle,
              recognizer: TapGestureRecognizer()
                ..onTap = () => _openHashtagPage(context, hashtag),
            ),
          );
        } else {
          spans.add(TextSpan(text: token));
        }
      } else {
        spans.add(TextSpan(text: token));
      }
      start = match.end;
    }

    if (start < text.length) {
      spans.add(TextSpan(text: text.substring(start)));
    }

    if (spans.isEmpty) {
      spans.add(TextSpan(text: text));
    }

    return spans;
  }

  void _openHashtagPage(BuildContext context, String hashtag) {
    if (hashtag.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HashtagPostsPage(
          hashtag: hashtag,
          currentUserId: currentUserId,
          sourcePostId: sourcePostId,
        ),
      ),
    );
  }

  Future<void> _openMentionProfile(
    BuildContext context,
    String username,
  ) async {
    if (username.isEmpty) return;
    final user = await _databaseService.getUserByUsername(username);
    if (!context.mounted) return;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('@$username kullanıcısı bulunamadı')),
      );
      return;
    }

    final activeUserId =
        currentUserId ?? FirebaseAuth.instance.currentUser?.uid;
    if (activeUserId == user.uid) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => Scaffold(appBar: AppBar(), body: const ProfilePage()),
        ),
      );
      return;
    }

    final targetUsername = user.username.isNotEmpty ? user.username : username;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => UserProfilePage(
          username: targetUsername,
          userId: user.uid,
          avatarUrl: user.photoUrl.isNotEmpty ? user.photoUrl : null,
        ),
      ),
    );
  }
}
