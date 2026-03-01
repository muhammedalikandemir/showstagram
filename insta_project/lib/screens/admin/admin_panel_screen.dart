// ============================================================
// Bilal Tarafından Yazıldı
// Admin Panel - Kullanıcı Yönetimi Dashboard
// ============================================================

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/user_model.dart';
import '../../services/admin_service.dart';
import '../../providers/theme_provider.dart';

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  final AdminService _adminService = AdminService();
  final TextEditingController _searchController = TextEditingController();
  
  List<UserModel> _users = [];
  Map<String, dynamic>? _stats;
  bool _isLoading = true;
  bool _accessChecked = false;
  bool _hasAdminAccess = false;

  @override
  void initState() {
    super.initState();
    _initializeAccessAndData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (!_hasAdminAccess) return;
    setState(() => _isLoading = true);
    try {
      final users = await _adminService.getAllUsers(limit: 100);
      final stats = await _adminService.getUserStats();
      setState(() {
        _users = users;
        _stats = stats;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: const Color(0xFFD81B3A)),
        );
      }
    }
  }

  Future<void> _initializeAccessAndData() async {
    setState(() {
      _isLoading = true;
      _accessChecked = false;
    });

    final isAdminUser = await _adminService.isAdmin();
    if (!mounted) return;

    setState(() {
      _hasAdminAccess = isAdminUser;
      _accessChecked = true;
    });

    if (_hasAdminAccess) {
      await _loadData();
      return;
    }

    setState(() => _isLoading = false);
  }

  Future<void> _searchUsers(String query) async {
    if (query.isEmpty) {
      _loadData();
      return;
    }

    setState(() => _isLoading = true);
    try {
      final users = await _adminService.searchUsers(query);
      setState(() {
        _users = users;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: const Color(0xFFD81B3A)),
        );
      }
    }
  }

  // Rol değiştirme özelliği kaldırıldı - artık sadece kaynak koddan ve Firebase'den yapılabilir

  Future<void> _toggleVerification(UserModel user) async {
    try {
      await _adminService.verifyUser(user.uid, !user.isVerified);
      _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              user.isVerified ? 'Doğrulama kaldırıldı' : 'Kullanıcı doğrulandı',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: const Color(0xFFD81B3A)),
        );
      }
    }
  }

  Future<void> _deleteUser(UserModel user) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kullanıcıyı Sil'),
        content: Text(
          '${user.displayName} (@${user.username}) kullanıcısını silmek istediğinizden emin misiniz? Bu işlem geri alınamaz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: const Color(0xFFD81B3A)),
            child: const Text('Sil'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _adminService.deleteUser(user.uid);
        _loadData();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Kullanıcı silindi'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString()), backgroundColor: const Color(0xFFD81B3A)),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    return Scaffold(
      backgroundColor: themeProvider.backgroundColor,
      appBar: AppBar(
        backgroundColor: themeProvider.backgroundColor,
        elevation: 1,
        title: Text(
          'Admin Panel',
          style: TextStyle(
            color: themeProvider.primaryColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: themeProvider.primaryColor),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh, color: themeProvider.primaryColor),
            onPressed: _hasAdminAccess ? _loadData : null,
          ),
        ],
      ),
      body: !_accessChecked || _isLoading
          ? Center(
              child: CircularProgressIndicator(
                color: themeProvider.primaryColor,
              ),
            )
          : !_hasAdminAccess
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.lock_outline,
                          size: 48,
                          color: themeProvider.secondaryColor,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Bu ekran için admin yetkisi gerekli.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            color: themeProvider.primaryColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
          : CustomScrollView(
              slivers: [
                // İstatistikler
                if (_stats != null)
                  SliverToBoxAdapter(
                    child: Container(
                      margin: const EdgeInsets.all(16),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: themeProvider.surfaceColor,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.analytics,
                                color: themeProvider.primaryColor,
                                size: 24,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'İstatistikler',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: themeProvider.primaryColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: _buildStatCard(
                                  'Kullanıcılar',
                                  _stats!['totalUsers'].toString(),
                                  Icons.people,
                                  Colors.blue,
                                  themeProvider,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildStatCard(
                                  'Gönderiler',
                                  _stats!['totalPosts'].toString(),
                                  Icons.photo_library,
                                  const Color(0xFFD81B3A),
                                  themeProvider,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _buildStatCard(
                                  'Doğrulanmış',
                                  _stats!['verifiedUsers'].toString(),
                                  Icons.verified,
                                  Colors.green,
                                  themeProvider,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _buildStatCard(
                                  'Adminler',
                                  _stats!['adminUsers'].toString(),
                                  Icons.admin_panel_settings,
                                  Colors.orange,
                                  themeProvider,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                // Arama
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: _searchController,
                      style: TextStyle(color: themeProvider.primaryColor),
                      decoration: InputDecoration(
                        hintText: 'Kullanıcı ara...',
                        hintStyle: TextStyle(color: themeProvider.secondaryColor),
                        prefixIcon: Icon(
                          Icons.search,
                          color: themeProvider.iconColor,
                        ),
                        filled: true,
                        fillColor: themeProvider.surfaceColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      onChanged: (value) {
                        if (value.length >= 2) {
                          _searchUsers(value);
                        } else if (value.isEmpty) {
                          _loadData();
                        }
                      },
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 16)),

                // Kullanıcı Listesi
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final user = _users[index];
                      return _buildUserCard(user, themeProvider);
                    },
                    childCount: _users.length,
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 80)),
              ],
            ),
    );
  }

  Widget _buildStatCard(
    String title,
    String value,
    IconData icon,
    Color color,
    ThemeProvider themeProvider,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: color.withValues(alpha: 0.3),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const Spacer(),
              Text(
                value,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              color: themeProvider.secondaryColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserCard(UserModel user, ThemeProvider themeProvider) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: themeProvider.surfaceColor,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ExpansionTile(
        leading: CircleAvatar(
          radius: 24,
          backgroundColor: themeProvider.primaryColor.withValues(alpha: 0.1),
          backgroundImage: user.photoUrl.isNotEmpty
              ? NetworkImage(user.photoUrl)
              : null,
          child: user.photoUrl.isEmpty
              ? Icon(
                  Icons.person,
                  color: themeProvider.primaryColor,
                  size: 24,
                )
              : null,
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                user.displayName,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: themeProvider.primaryColor,
                  fontSize: 15,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (user.isVerified) ...[
              const SizedBox(width: 4),
              const Icon(Icons.verified, color: Colors.blue, size: 16),
            ],
            if (user.isAdmin) ...[
              const SizedBox(width: 4),
              Icon(
                Icons.admin_panel_settings,
                color: user.isDeveloper ? Colors.orange : const Color(0xFFD81B3A),
                size: 16,
              ),
            ],
          ],
        ),
        subtitle: Text(
          '@${user.username}',
          style: TextStyle(
            color: themeProvider.secondaryColor,
            fontSize: 13,
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildInfoRow('Email', user.email, themeProvider),
                _buildInfoRow('Role', _getRoleText(user.role), themeProvider),
                _buildInfoRow(
                  'Takipçi',
                  user.followers.toString(),
                  themeProvider,
                ),
                _buildInfoRow(
                  'Gönderi',
                  user.postCount.toString(),
                  themeProvider,
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    // Doğrulama
                    _buildActionChip(
                      user.isVerified ? 'Doğrulamayı Kaldır' : 'Doğrula',
                      Icons.verified,
                      user.isVerified ? Colors.orange : Colors.green,
                      () => _toggleVerification(user),
                    ),
                    // Sil
                    _buildActionChip(
                      'Kullanıcıyı Sil',
                      Icons.delete,
                      const Color(0xFFD81B3A),
                      () => _deleteUser(user),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, ThemeProvider themeProvider) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: themeProvider.secondaryColor,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: themeProvider.primaryColor,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionChip(
    String label,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 16),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getRoleText(UserRole role) {
    switch (role) {
      case UserRole.admin:
        return 'Admin';
      case UserRole.developer:
        return 'Developer';
      default:
        return 'Kullanıcı';
    }
  }

  // _showRoleDialog metodu kaldırıldı - rol değiştirme artık sadece kaynak koddan yapılabilir
}
