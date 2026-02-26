import 'package:flutter/material.dart';

import '../../../../models/user_model.dart';
import '../../../../services/database_service.dart';
import '../../../../shared/widgets/story_aware_avatar.dart';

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
                    title: Text('@$username'),
                    subtitle: user.displayName.isNotEmpty
                        ? Text(user.displayName)
                        : null,
                    onTap: selectUser,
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
