import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../models/dm_thread_model.dart';
import '../../../../models/user_model.dart';
import '../../../../services/database_service.dart';
import '../../../../shared/widgets/user_role_badges.dart';
import 'dm_chat_page.dart';

class DmInboxPage extends StatefulWidget {
  const DmInboxPage({super.key});

  @override
  State<DmInboxPage> createState() => _DmInboxPageState();
}

class _DmInboxPageState extends State<DmInboxPage> {
  final DatabaseService _databaseService = DatabaseService();

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _openNewDmBottomSheet(String currentUserId) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => _StartDmSheet(
        currentUserId: currentUserId,
        databaseService: _databaseService,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? Colors.black : Colors.white;
    final appBarColor = isDark ? const Color(0xFF0F0F0F) : Colors.white;
    final cardColor = isDark
        ? const Color(0xFF1A1A1A)
        : const Color(0xFFF6F7FB);
    final defaultBorder = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.08);
    final unreadTextColor = isDark
        ? const Color(0xFFECEEF3)
        : const Color(0xFF111111);

    if (currentUserId == null) {
      return const Scaffold(
        body: Center(child: Text('Mesajlaşmak için giriş yapmalısın')),
      );
    }

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: appBarColor,
        elevation: 0,
        title: const Text(
          'Mesajlar',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: StreamBuilder<List<DmThreadModel>>(
        stream: _databaseService.getDmThreads(currentUserId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Text('Mesajlar yüklenemedi: ${snapshot.error}'),
            );
          }

          final threads = snapshot.data ?? <DmThreadModel>[];
          if (threads.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.chat_bubble_outline, size: 44),
                  SizedBox(height: 10),
                  Text('Henüz DM yok. Sağ alttan yeni sohbet başlat.'),
                ],
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
            itemCount: threads.length,
            separatorBuilder: (_, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final thread = threads[index];
              final otherUserId = thread.otherParticipant(currentUserId);
              if (otherUserId.isEmpty) {
                return const SizedBox.shrink();
              }

              final lastTime = thread.lastMessageAt != null
                  ? DateFormat('dd/MM HH:mm').format(thread.lastMessageAt!)
                  : '';

              return FutureBuilder<UserModel?>(
                future: _databaseService.getUser(otherUserId),
                builder: (context, userSnapshot) {
                  final user = userSnapshot.data;
                  final username = (user?.username.isNotEmpty ?? false)
                      ? user!.username
                      : 'Kullanıcı';
                  final avatarUrl = (user?.photoUrl.isNotEmpty ?? false)
                      ? user!.photoUrl
                      : null;
                  final unread = thread.unreadFor(currentUserId);
                  final hasUnread = unread > 0;

                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => DmChatPage(
                              threadId: thread.threadId,
                              otherUserId: otherUserId,
                            ),
                          ),
                        );
                        if (!mounted) return;
                        await _databaseService.markDmAsRead(
                          threadId: thread.threadId,
                          currentUserId: currentUserId,
                        );
                      },
                      onLongPress: () async {
                        final action = await showModalBottomSheet<String>(
                          context: context,
                          builder: (sheetContext) => SafeArea(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ListTile(
                                  leading: const Icon(
                                    Icons.delete_outline,
                                    color: const Color(0xFFD81B3A),
                                  ),
                                  title: const Text(
                                    'Sohbeti Sil',
                                    style: TextStyle(color: const Color(0xFFD81B3A)),
                                  ),
                                  onTap: () =>
                                      Navigator.of(sheetContext).pop('delete'),
                                ),
                              ],
                            ),
                          ),
                        );

                        if (action != 'delete') return;
                        try {
                          await _databaseService.deleteDmThreadForUser(
                            threadId: thread.threadId,
                            currentUserId: currentUserId,
                          );
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Sohbet silindi')),
                          );
                        } catch (e) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(
                            context,
                          ).showSnackBar(SnackBar(content: Text(e.toString())));
                        }
                      },
                      child: Ink(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          color: hasUnread
                              ? const Color(0x33D81B3A)
                              : cardColor,
                          border: Border.all(
                            color: hasUnread
                                ? const Color(0xFFD81B3A).withValues(alpha: 0.7)
                                : defaultBorder,
                          ),
                          boxShadow: hasUnread
                              ? [
                                  BoxShadow(
                                    color: const Color(0x33D81B3A),
                                    blurRadius: 10,
                                    spreadRadius: 0.5,
                                  ),
                                ]
                              : null,
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 24,
                              backgroundColor: avatarUrl == null
                                  ? const Color(0xFFD81B3A)
                                  : null,
                              backgroundImage: avatarUrl != null
                                  ? NetworkImage(avatarUrl)
                                  : null,
                              child: avatarUrl == null
                                  ? const Icon(
                                      Icons.person_outline,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          username,
                                          style: theme.textTheme.titleMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      UserRoleBadges(user: user, iconSize: 14),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    thread.lastMessage.isNotEmpty
                                        ? thread.lastMessage
                                        : 'Henüz mesaj yok',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: hasUnread
                                          ? unreadTextColor
                                          : Theme.of(
                                              context,
                                            ).colorScheme.onSurfaceVariant,
                                      fontWeight: hasUnread
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (lastTime.isNotEmpty)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    lastTime,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: hasUnread
                                              ? const Color(0xFFD81B3A)
                                              : Theme.of(
                                                  context,
                                                ).textTheme.labelSmall?.color,
                                        ),
                                  ),
                                  if (hasUnread)
                                    Container(
                                      margin: const EdgeInsets.only(top: 4),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFD81B3A),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        unread > 99 ? '99+' : '$unread',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
      floatingActionButton: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _openNewDmBottomSheet(currentUserId),
          child: const SizedBox(
            width: 56,
            height: 56,
            child: Icon(
              Icons.add,
              size: 56,
              color: Color(0xFFD81B3A),
              weight: 900,
            ),
          ),
        ),
      ),
    );
  }
}

class _StartDmSheet extends StatefulWidget {
  const _StartDmSheet({
    required this.currentUserId,
    required this.databaseService,
  });

  final String currentUserId;
  final DatabaseService databaseService;

  @override
  State<_StartDmSheet> createState() => _StartDmSheetState();
}

class _StartDmSheetState extends State<_StartDmSheet> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final availableHeight = (media.size.height - media.viewInsets.bottom).clamp(
      320.0,
      media.size.height,
    );
    final sheetHeight = (availableHeight * 0.72).clamp(320.0, 520.0);

    return SafeArea(
      top: false,
      child: SizedBox(
        height: sheetHeight,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Yeni Mesaj',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Takip ettiklerinde ara',
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() {}),
                      icon: const Icon(Icons.search),
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: StreamBuilder<List<String>>(
                  stream: widget.databaseService.getFollowing(
                    widget.currentUserId,
                  ),
                  builder: (context, followingSnapshot) {
                    if (followingSnapshot.connectionState ==
                        ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final followedIds = followingSnapshot.data ?? <String>[];
                    if (followedIds.isEmpty) {
                      return const Center(
                        child: Text('Önce birini takip etmelisin'),
                      );
                    }

                    return FutureBuilder<List<UserModel>>(
                      future: widget.databaseService.getUsersByIds(followedIds),
                      builder: (context, usersSnapshot) {
                        if (usersSnapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }

                        final query = _searchController.text
                            .trim()
                            .toLowerCase();
                        final users = (usersSnapshot.data ?? <UserModel>[])
                            .where((u) => u.uid != widget.currentUserId)
                            .where((u) {
                              if (query.isEmpty) return true;
                              final username = u.username.toLowerCase();
                              final displayName = u.displayName.toLowerCase();
                              return username.contains(query) ||
                                  displayName.contains(query);
                            })
                            .toList();

                        if (users.isEmpty) {
                          return const Center(
                            child: Text('Takip ettiklerin arasında sonuç yok'),
                          );
                        }

                        return ListView.builder(
                          itemCount: users.length,
                          itemBuilder: (context, index) {
                            final user = users[index];
                            final avatarUrl = user.photoUrl.isNotEmpty
                                ? user.photoUrl
                                : null;
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: avatarUrl == null
                                    ? const Color(0xFFD81B3A)
                                    : null,
                                backgroundImage: avatarUrl != null
                                    ? NetworkImage(avatarUrl)
                                    : null,
                                child: avatarUrl == null
                                    ? const Icon(
                                        Icons.person_outline,
                                        color: Colors.white,
                                      )
                                    : null,
                              ),
                              title: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      user.username,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  UserRoleBadges(user: user, iconSize: 14),
                                ],
                              ),
                              subtitle: Text(user.displayName),
                              onTap: () async {
                                final navigator = Navigator.of(context);
                                final threadId = await widget.databaseService
                                    .getOrCreateDmThread(
                                      currentUserId: widget.currentUserId,
                                      otherUserId: user.uid,
                                    );

                                if (!mounted) return;
                                navigator.pop();
                                await navigator.push(
                                  MaterialPageRoute(
                                    builder: (_) => DmChatPage(
                                      threadId: threadId,
                                      otherUserId: user.uid,
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
