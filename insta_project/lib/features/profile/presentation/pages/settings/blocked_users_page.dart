// Bilal Tarafından Yazıldı

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../../../models/user_model.dart';
import '../../../../../services/database_service.dart';

/// Engellenen kullanıcıları listeleyen ve engel kaldırma imkânı sunan sayfa
class BlockedUsersPage extends StatefulWidget {
  const BlockedUsersPage({super.key});

  @override
  State<BlockedUsersPage> createState() => _BlockedUsersPageState();
}

class _BlockedUsersPageState extends State<BlockedUsersPage> {
  final _databaseService = DatabaseService();
  final _auth = FirebaseAuth.instance;

  late Future<List<UserModel>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final uid = _auth.currentUser?.uid ?? '';
    _future = _databaseService.getBlockedUsers(uid);
  }

  Future<void> _unblock(String targetUserId) async {
    final currentUid = _auth.currentUser?.uid;
    if (currentUid == null) return;

    try {
      await _databaseService.unblockUser(currentUid, targetUserId);
      if (mounted) {
        setState(() => _load());
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Engel kaldırıldı'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: const Color(0xFFD81B3A),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Engellenenler')),
      body: FutureBuilder<List<UserModel>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Hata: ${snapshot.error}'));
          }
          final users = snapshot.data ?? [];
          if (users.isEmpty) {
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.block, size: 64, color: Colors.grey),
                  SizedBox(height: 12),
                  Text('Engellenen kullanıcı yok'),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              setState(() => _load());
            },
            child: ListView.separated(
              itemCount: users.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final user = users[i];
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: user.photoUrl.isEmpty
                        ? const Color(0xFFD81B3A)
                        : null,
                    backgroundImage: user.photoUrl.isNotEmpty
                        ? NetworkImage(user.photoUrl)
                        : null,
                    child: user.photoUrl.isEmpty
                        ? const Icon(Icons.person, color: Colors.white)
                        : null,
                  ),
                  title: Text('@${user.username}'),
                  subtitle: user.displayName.isNotEmpty
                      ? Text(user.displayName)
                      : null,
                  onTap: () async {
                    final action = await showModalBottomSheet<String>(
                      context: context,
                      builder: (sheetContext) => SafeArea(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ListTile(
                              leading: const Icon(Icons.lock_open),
                              title: const Text('Engeli Kaldır'),
                              onTap: () => Navigator.of(sheetContext).pop(
                                'unblock',
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                    if (action == 'unblock') {
                      await _unblock(user.uid);
                    }
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }
}
