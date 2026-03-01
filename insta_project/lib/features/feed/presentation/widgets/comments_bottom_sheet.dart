import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/input_limits.dart';
import '../../../../models/user_model.dart';
import '../../../../services/admin_service.dart';
import '../../../../services/database_service.dart';
import '../../../../shared/widgets/story_aware_avatar.dart';
import '../../../../shared/widgets/user_role_badges.dart';
import '../../../profile/presentation/pages/profile_page.dart';
import '../../../profile/presentation/pages/user_profile_page.dart';
import 'mention_text.dart';

class CommentsBottomSheet extends StatefulWidget {
  const CommentsBottomSheet({
    super.key,
    required this.postId,
    required this.currentUserId,
    required this.initialCount,
    this.onCountChanged,
    this.onRequestClose,
  });

  final String postId;
  final String currentUserId;
  final int initialCount;
  final ValueChanged<int>? onCountChanged;
  final VoidCallback? onRequestClose;

  static Future<void> openModal({
    required BuildContext context,
    required String postId,
    required String currentUserId,
    required int initialCount,
    ValueChanged<int>? onCountChanged,
    double heightFactor = 0.78,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final media = MediaQuery.of(sheetContext);
        // Yükseklik klavyeye bağlı olarak küçülmez; klavye
        // sadece composer'ın iç padding'ini etkiler.
        final targetHeight =
            (media.size.height * heightFactor).clamp(280.0, media.size.height);

        return SizedBox(
          height: targetHeight,
          child: CommentsBottomSheet(
            postId: postId,
            currentUserId: currentUserId,
            initialCount: initialCount < 0 ? 0 : initialCount,
            onCountChanged: onCountChanged,
          ),
        );
      },
    );
  }

  @override
  State<CommentsBottomSheet> createState() => _CommentsBottomSheetState();
}

class _CommentsBottomSheetState extends State<CommentsBottomSheet> {
  static const double _dismissDragDistance = 68;
  final DatabaseService _databaseService = DatabaseService();
  final AdminService _adminService = AdminService();
  final TextEditingController _commentController = TextEditingController();
  final ScrollController _commentsScrollController = ScrollController();
  bool _isCommentSending = false;
  int _count = 0;
  bool _canModerateComments = false;
  double _pullDownAccumulated = 0;
  String _userIdsCacheKey = '';
  Future<List<UserModel>>? _usersFuture;

  @override
  void initState() {
    super.initState();
    _count = widget.initialCount < 0 ? 0 : widget.initialCount;
    _loadModerationAccess();
  }

  Future<void> _loadModerationAccess() async {
    try {
      final isAdmin = await _adminService.isAdmin();
      bool isPostOwner = false;
      final postDoc = await FirebaseFirestore.instance
          .collection('posts')
          .doc(widget.postId)
          .get();
      if (postDoc.exists) {
        final ownerId = (postDoc.data()?['userId'] ?? '').toString();
        isPostOwner = ownerId == widget.currentUserId;
      }
      if (!mounted) return;
      setState(() {
        _canModerateComments = isAdmin || isPostOwner;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _canModerateComments = false;
      });
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    _commentsScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).brightness == Brightness.dark
              ? AppColors.darkSurface.withValues(alpha: 0.98)
              : Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          border: Border.all(
            color: Theme.of(context).brightness == Brightness.dark
                ? AppColors.darkBorder
                : Colors.transparent,
          ),
        ),
        child: Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 8,
            bottom: 12,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
            Container(
              width: 44,
              height: 5,
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppColors.darkTextSecondary.withValues(alpha: 0.5)
                    : Colors.black26,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Yorumlar',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest
                        .withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$_count',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: _handleCommentsScrollNotification,
                child: StreamBuilder<List<Map<String, dynamic>>>(
                  stream: _databaseService.getComments(widget.postId),
                  builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    );
                  }

                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        'Yorumlar yüklenemedi: ${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    );
                  }

                  final comments = snapshot.data ?? <Map<String, dynamic>>[];
                  _syncCount(comments.length);
                  if (comments.isEmpty) {
                    return ListView(
                      controller: _commentsScrollController,
                      physics: const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      ),
                      children: const [
                        SizedBox(height: 120),
                        Center(child: Text('Henüz yorum yok')),
                      ],
                    );
                  }

                  final userIds = comments
                      .map((c) => (c['userId'] ?? '').toString())
                      .where((id) => id.isNotEmpty)
                      .toSet()
                      .toList();
                  userIds.sort();
                  final userIdsKey = userIds.join(',');
                  if (_usersFuture == null || _userIdsCacheKey != userIdsKey) {
                    _userIdsCacheKey = userIdsKey;
                    _usersFuture = _databaseService.getUsersByIds(userIds);
                  }

                  return FutureBuilder<List<UserModel>>(
                    future: _usersFuture,
                    builder: (context, usersSnapshot) {
                      final userMap = <String, UserModel>{
                        for (final user
                            in (usersSnapshot.data ?? <UserModel>[]))
                          user.uid: user,
                      };

                      return ListView.separated(
                          controller: _commentsScrollController,
                          physics: const BouncingScrollPhysics(
                            parent: AlwaysScrollableScrollPhysics(),
                          ),
                          itemCount: comments.length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final comment = comments[index];
                            final commenterId = (comment['userId'] ?? '')
                                .toString();
                            final commenter = userMap[commenterId];
                            final commenterName =
                                (commenter?.username.isNotEmpty ?? false)
                                ? commenter!.username
                                : (commenter?.displayName.isNotEmpty ?? false)
                                ? commenter!.displayName
                                : 'user';
                            final text = (comment['text'] ?? '').toString();
                            final timeText = _formatCommentTime(
                              comment['createdAt'],
                            );
                            final commentId = (comment['commentId'] ?? '')
                                .toString();
                            final canDelete =
                              commenterId == widget.currentUserId ||
                              _canModerateComments;
                            final avatarUrl =
                                (commenter?.photoUrl.isNotEmpty ?? false)
                                ? commenter!.photoUrl
                                : null;

                            return GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onLongPress: canDelete && commentId.isNotEmpty
                                  ? () => _onCommentLongPress(commentId)
                                  : null,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  GestureDetector(
                                    onTap: commenterId.isEmpty
                                        ? null
                                        : () => _openUserProfile(
                                            commenterId: commenterId,
                                            username: commenterName,
                                            avatarUrl: avatarUrl,
                                          ),
                                    child: StoryAwareAvatar(
                                      userId: commenterId,
                                      username: commenterName,
                                      avatarUrl: avatarUrl,
                                      radius: 14,
                                      onTapNoStory: commenterId.isEmpty
                                          ? null
                                          : () => _openUserProfile(
                                                commenterId: commenterId,
                                                username: commenterName,
                                                avatarUrl: avatarUrl,
                                              ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: GestureDetector(
                                                onTap: commenterId.isEmpty
                                                    ? null
                                                    : () => _openUserProfile(
                                                        commenterId: commenterId,
                                                        username: commenterName,
                                                        avatarUrl: avatarUrl,
                                                      ),
                                                child: Text(
                                                  commenterName,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .bodyMedium
                                                      ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            UserRoleBadges(
                                              user: commenter,
                                              iconSize: 13,
                                              spacing: 2,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        MentionText(
                                          text: text,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium,
                                          currentUserId: widget.currentUserId,
                                          sourcePostId: widget.postId,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          timeText,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: AppColors.mutedText,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                    },
                  );
                },
                ),
              ),
            ),
            const SizedBox(height: 10),
              Padding(
                padding: EdgeInsets.only(
                  // Klavye açıkken composer yalnızca klavye kadar yukarı
                  // kayar; tüm panel etkilenmez.
                  bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
                ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _commentController,
                      enabled: !_isCommentSending,
                      maxLength: InputLimits.commentMax,
                      minLines: 1,
                      maxLines: 3,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _submitComment(),
                      decoration: InputDecoration(
                        hintText: 'Yorum yaz...',
                        counterText: '',
                        border: OutlineInputBorder(),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: _isCommentSending ? null : _submitComment,
                    icon: _isCommentSending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ),
            ],
          ),
        ),
      ),
    );
  }

  bool _handleCommentsScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;

    final isAtTop =
        notification.metrics.pixels <= notification.metrics.minScrollExtent;
    if (!isAtTop) {
      _pullDownAccumulated = 0;
      return false;
    }

    if (notification is ScrollUpdateNotification &&
        notification.dragDetails != null &&
        (notification.scrollDelta ?? 0) < 0) {
      _pullDownAccumulated += -(notification.scrollDelta ?? 0);
      if (_pullDownAccumulated >= _dismissDragDistance) {
        _pullDownAccumulated = 0;
        _requestClose();
      }
      return false;
    }

    if (notification is OverscrollNotification &&
        notification.dragDetails != null &&
        notification.overscroll < 0) {
      _pullDownAccumulated += -notification.overscroll;
      if (_pullDownAccumulated >= _dismissDragDistance) {
        _pullDownAccumulated = 0;
        _requestClose();
      }
    } else if (notification is ScrollEndNotification) {
      _pullDownAccumulated = 0;
    }

    return false;
  }

  void _requestClose() {
    if (!mounted) return;
    final customClose = widget.onRequestClose;
    if (customClose != null) {
      customClose();
      return;
    }
    Navigator.of(context).maybePop();
  }

  void _syncCount(int newCount) {
    final safeCount = newCount < 0 ? 0 : newCount;
    if (_count == safeCount) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _count = safeCount);
      widget.onCountChanged?.call(safeCount);
    });
  }

  String _formatCommentTime(dynamic createdAt) {
    if (createdAt is! Timestamp) return '';
    final diff = DateTime.now().difference(createdAt.toDate());
    if (diff.inMinutes < 1) return 'now';
    if (diff.inHours < 1) return '${diff.inMinutes}m';
    if (diff.inDays < 1) return '${diff.inHours}h';
    return '${diff.inDays}d';
  }

  Future<void> _submitComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty) return;
    if (text.length > InputLimits.commentMax) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Yorum en fazla ${InputLimits.commentMax} karakter olabilir',
          ),
          backgroundColor: const Color(0xFFD81B3A),
        ),
      );
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isCommentSending = true);

    try {
      await _databaseService.addComment(
        postId: widget.postId,
        userId: widget.currentUserId,
        text: text,
      );
      if (!mounted) return;
      _commentController.clear();
      setState(() => _isCommentSending = false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCommentSending = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text('Yorum gönderilemedi: $e'),
          backgroundColor: const Color(0xFFD81B3A),
        ),
      );
    }
  }

  Future<void> _onCommentLongPress(String commentId) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.delete_outline, color: const Color(0xFFD81B3A)),
              title: const Text(
                'Yorumu Sil',
                style: TextStyle(color: const Color(0xFFD81B3A)),
              ),
              onTap: () => Navigator.of(context).pop('delete'),
            ),
          ],
        ),
      ),
    );

    if (!mounted || action != 'delete') return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await _databaseService.deleteComment(commentId, widget.postId);
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text('Yorum silinemedi: $e'),
          backgroundColor: const Color(0xFFD81B3A),
        ),
      );
    }
  }

  void _openUserProfile({
    required String commenterId,
    required String username,
    String? avatarUrl,
  }) {
    if (commenterId == widget.currentUserId) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => Scaffold(appBar: AppBar(), body: const ProfilePage()),
        ),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => UserProfilePage(
          username: username,
          userId: commenterId,
          avatarUrl: avatarUrl,
        ),
      ),
    );
  }
}
