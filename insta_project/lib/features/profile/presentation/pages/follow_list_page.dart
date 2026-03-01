import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../models/user_model.dart';
import '../../../../services/database_service.dart';
import '../../../../shared/widgets/story_aware_avatar.dart';
import '../../../../shared/widgets/user_role_badges.dart';

enum FollowListType { followers, following }

class FollowListSelection {
  const FollowListSelection({
    required this.userId,
    required this.username,
    required this.avatarUrl,
  });

  final String userId;
  final String username;
  final String avatarUrl;
}

class FollowListPage extends StatelessWidget {
  const FollowListPage({
    super.key,
    required this.userId,
    required this.type,
  });

  final String userId;
  final FollowListType type;

  @override
  Widget build(BuildContext context) {
    final databaseService = DatabaseService();
    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    final canModerateFollowers =
        type == FollowListType.followers && currentUserId == userId;
    final title = type == FollowListType.followers ? 'Followers' : 'Following';

    final Stream<List<String>> idsStream = type == FollowListType.followers
        ? databaseService.getFollowers(userId)
        : databaseService.getFollowing(userId);

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: StreamBuilder<List<String>>(
        stream: idsStream,
        builder: (context, idsSnapshot) {
          if (idsSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final userIds = idsSnapshot.data ?? <String>[];
          if (userIds.isEmpty) {
            return Center(
              child: Text(
                type == FollowListType.followers
                    ? 'Henüz takipçi yok'
                    : 'Henüz takip edilen yok',
              ),
            );
          }

          return FutureBuilder<List<UserModel>>(
            future: databaseService.getUsersByIds(userIds),
            builder: (context, usersSnapshot) {
              if (usersSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              final users = usersSnapshot.data ?? <UserModel>[];
              if (users.isEmpty) {
                return const Center(child: Text('Kullanıcı bulunamadı'));
              }

              return ListView.separated(
                itemCount: users.length,
                separatorBuilder: (context, index) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final user = users[index];
                  final username = user.username.isNotEmpty
                      ? user.username
                      : user.displayName;
                  void selectUser() {
                    Navigator.of(context).pop(
                      FollowListSelection(
                        userId: user.uid,
                        username: username,
                        avatarUrl: user.photoUrl,
                      ),
                    );
                  }

                  return ListTile(
                    leading: GestureDetector(
                      onTap: selectUser,
                      child: StoryAwareAvatar(
                        userId: user.uid,
                        username: username,
                        avatarUrl: user.photoUrl,
                        radius: 20,
                        onTapNoStory: selectUser,
                      ),
                    ),
                    title: Row(
                      children: [
                        Flexible(
                          child: Text(
                            '@$username',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        UserRoleBadges(user: user),
                      ],
                    ),
                    subtitle: user.displayName.isNotEmpty
                        ? Text(user.displayName)
                        : null,
                    onTap: selectUser,
                    onLongPress: canModerateFollowers
                        ? () async {
                            final action = await showModalBottomSheet<String>(
                              context: context,
                              builder: (sheetContext) => SafeArea(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ListTile(
                                      leading: const Icon(Icons.person_remove),
                                      title: const Text('Takipçiden Çıkar'),
                                      onTap: () => Navigator.of(sheetContext).pop(
                                        'remove',
                                      ),
                                    ),
                                    ListTile(
                                      leading: const Icon(
                                        Icons.block,
                                        color: const Color(0xFFD81B3A),
                                      ),
                                      title: const Text(
                                        'Engelle',
                                        style: TextStyle(color: const Color(0xFFD81B3A)),
                                      ),
                                      onTap: () => Navigator.of(sheetContext).pop(
                                        'block',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );

                            if (action == null) return;
                            try {
                              if (action == 'remove') {
                                await databaseService.removeFollower(
                                  currentUserId,
                                  user.uid,
                                );
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Takipçi çıkarıldı'),
                                  ),
                                );
                              } else if (action == 'block') {
                                await databaseService.blockUser(
                                  currentUserId,
                                  user.uid,
                                );
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Kullanıcı engellendi'),
                                  ),
                                );
                              }
                            } catch (e) {
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(e.toString())),
                              );
                            }
                          }
                        : null,
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
