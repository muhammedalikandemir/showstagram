import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../services/database_service.dart';
import '../../../profile/presentation/pages/profile_page.dart';
import '../../../profile/presentation/pages/user_profile_page.dart';

class MentionText extends StatelessWidget {
  const MentionText({
    super.key,
    required this.text,
    this.style,
    this.mentionStyle,
    this.currentUserId,
    this.maxLines,
    this.overflow = TextOverflow.clip,
  });

  static final RegExp _mentionRegex = RegExp(r'@([a-zA-Z0-9._]{3,30})');
  static final DatabaseService _databaseService = DatabaseService();

  final String text;
  final TextStyle? style;
  final TextStyle? mentionStyle;
  final String? currentUserId;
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

    for (final match in _mentionRegex.allMatches(text)) {
      if (match.start > start) {
        spans.add(TextSpan(text: text.substring(start, match.start)));
      }

      final username = (match.group(1) ?? '').trim();
      final mentionText = '@$username';
      spans.add(
        TextSpan(
          text: mentionText,
          style: effectiveMentionStyle,
          recognizer: TapGestureRecognizer()
            ..onTap = () => _openMentionProfile(context, username),
        ),
      );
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
