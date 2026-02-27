// Bilal Tarafından Yazıldı

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../../../services/database_service.dart';

/// Hesap ayarları sayfası
/// Kullanıcı: kullanıcı adı, görünen ad, bio, şifre değiştirebilir
class AccountSettingsPage extends StatefulWidget {
  const AccountSettingsPage({super.key});

  @override
  State<AccountSettingsPage> createState() => _AccountSettingsPageState();
}

class _AccountSettingsPageState extends State<AccountSettingsPage> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _bioController = TextEditingController();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final _databaseService = DatabaseService();
  final _auth = FirebaseAuth.instance;

  bool _isLoading = false;
  bool _isLoadingData = true;
  bool _showPasswordSection = false;
  bool _isDeleting = false;
  bool _isBackfillingThumbnails = false;
  bool _showCurrentPw = false;
  bool _showNewPw = false;
  bool _showConfirmPw = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentData();
  }

  Future<void> _loadCurrentData() async {
    final user = _auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isLoadingData = false);
      return;
    }
    try {
      final userData = await _databaseService.getUser(user.uid);
      if (userData != null && mounted) {
        _usernameController.text = userData.username;
        _displayNameController.text = userData.displayName;
        _bioController.text = userData.bio;
      }
    } finally {
      if (mounted) setState(() => _isLoadingData = false);
    }
  }

  Future<void> _saveProfile() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final user = _auth.currentUser;
    if (user == null) return;

    final newUsername = _usernameController.text.trim().toLowerCase();

    setState(() => _isLoading = true);
    try {
      // Kullanıcı adı müsaitlik kontrolü
      final isAvailable = await _databaseService.isUsernameAvailable(
        newUsername,
        excludingUserId: user.uid,
      );
      if (!isAvailable) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Bu kullanıcı adı zaten alınmış'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }
      await _databaseService.updateUser(user.uid, {
        'username': newUsername,
        'displayName': _displayNameController.text.trim(),
        'bio': _bioController.text.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profil güncellendi'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _changePassword() async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) return;

    final newPw = _newPasswordController.text.trim();
    final confirmPw = _confirmPasswordController.text.trim();
    final currentPw = _currentPasswordController.text.trim();

    if (newPw != confirmPw) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Yeni şifreler eşleşmiyor'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (newPw.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Şifre en az 6 karakter olmalı'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: currentPw,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPw);

      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();

      if (mounted) {
        setState(() => _showPasswordSection = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Şifre güncellendi'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Şifre değiştirilemedi: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _confirmSignOut() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Çıkış Yap'),
        content: const Text('Hesabınızdan çıkmak istiyor musunuz?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Çıkış Yap',
                style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await FirebaseAuth.instance.signOut();
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }

  Future<void> _deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) return;

    final step1 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: const [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('Hesabı Sil'),
          ],
        ),
        content: const Text(
          'Bu işlem GERİ ALINAMAZ.\n\n'
          '• Tüm postlarınız silinir\n'
          '• Takip listeniz silinir\n'
          '• Tüm verileriniz kalıcı olarak silinir\n\n'
          'Devam etmek istiyor musunuz?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Evet, Sil',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (step1 != true || !mounted) return;

    final passwordController = TextEditingController();
    final step2 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Şifrenizi Girin'),
        content: TextField(
          controller: passwordController,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Mevcut Şifre',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Onayla',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (step2 != true || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: passwordController.text.trim(),
      );
      await user.reauthenticateWithCredential(credential);
      await _databaseService.deleteUserData(user.uid);
      await user.delete();
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Hesap silinemedi: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isDeleting = false);
      passwordController.dispose();
    }
  }

  Future<void> _runVideoThumbnailBackfill() async {
    final user = _auth.currentUser;
    if (user == null || _isBackfillingThumbnails) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eski Video Kapakları'),
        content: const Text(
          'Eksik video kapakları üretilecek ve kalıcı olarak kaydedilecek. Devam edilsin mi?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Başlat'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _isBackfillingThumbnails = true);
    try {
      final result = await _databaseService.backfillMissingVideoThumbnailsForUser(
        userId: user.uid,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Tamamlandı • Taranan: ${result['scanned']} • Güncellenen: ${result['updated']} • Başarısız: ${result['failed']}',
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Backfill başarısız: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isBackfillingThumbnails = false);
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _displayNameController.dispose();
    _bioController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isDeleting) {
      return Scaffold(
        appBar: AppBar(title: const Text('Hesap Ayarları')),
        body: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Colors.red),
              SizedBox(height: 16),
              Text('Hesap siliniyor...'),
            ],
          ),
        ),
      );
    }
    if (_isLoadingData) {
      return Scaffold(
        appBar: AppBar(title: const Text('Hesap Ayarları')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hesap Ayarları'),
        actions: [
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            TextButton(
              onPressed: _saveProfile,
              child: const Text('Kaydet'),
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Profil Bilgileri',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _usernameController,
              decoration: const InputDecoration(
                labelText: 'Kullanıcı Adı',
                border: OutlineInputBorder(),
                prefixText: '@',
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Kullanıcı adı gerekli';
                if (v.trim().length < 3) return 'En az 3 karakter olmalı';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _displayNameController,
              decoration: const InputDecoration(
                labelText: 'Görünen Ad',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Görünen ad gerekli';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _bioController,
              decoration: const InputDecoration(
                labelText: 'Bio',
                border: OutlineInputBorder(),
                helperText: 'Kendinizi kısaca tanıtın',
              ),
              maxLines: 3,
              maxLength: 150,
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.blue.shade200),
                borderRadius: BorderRadius.circular(8),
                color: Colors.blue.withAlpha(12),
              ),
              child: ListTile(
                leading: _isBackfillingThumbnails
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.video_settings_outlined, color: Colors.blue),
                title: const Text(
                  'Eski Videolar için Kapak Oluştur',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'thumbnailUrl olmayan eski video postları düzeltir.',
                  style: TextStyle(fontSize: 12),
                ),
                onTap: _isBackfillingThumbnails ? null : _runVideoThumbnailBackfill,
              ),
            ),
            const Divider(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Şifre Değiştir',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _showPasswordSection = !_showPasswordSection;
                      _showCurrentPw = false;
                      _showNewPw = false;
                      _showConfirmPw = false;
                    });
                  },
                  child: Text(_showPasswordSection ? 'İptal' : 'Değiştir'),
                ),
              ],
            ),
            if (_showPasswordSection) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _currentPasswordController,
                decoration: InputDecoration(
                  labelText: 'Mevcut Şifre',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(_showCurrentPw
                        ? Icons.visibility_off
                        : Icons.visibility),
                    onPressed: () =>
                        setState(() => _showCurrentPw = !_showCurrentPw),
                  ),
                ),
                obscureText: !_showCurrentPw,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _newPasswordController,
                decoration: InputDecoration(
                  labelText: 'Yeni Şifre',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(_showNewPw
                        ? Icons.visibility_off
                        : Icons.visibility),
                    onPressed: () =>
                        setState(() => _showNewPw = !_showNewPw),
                  ),
                ),
                obscureText: !_showNewPw,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _confirmPasswordController,
                decoration: InputDecoration(
                  labelText: 'Yeni Şifre (Tekrar)',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(_showConfirmPw
                        ? Icons.visibility_off
                        : Icons.visibility),
                    onPressed: () =>
                        setState(() => _showConfirmPw = !_showConfirmPw),
                  ),
                ),
                obscureText: !_showConfirmPw,
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _changePassword,
                  child: const Text('Şifreyi Güncelle'),
                ),
              ),
            ],
            const Divider(height: 40),
            // ── Hesap İşlemleri ──────────────────────────────────
            const Text(
              'Hesap İşlemleri',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('Çıkış Yap',
                  style: TextStyle(color: Colors.red)),
              onTap: _confirmSignOut,
            ),
            const Divider(height: 32),
            // ── Tehlikeli Alan ───────────────────────────────────
            Row(
              children: [
                const Icon(Icons.warning_amber_rounded,
                    color: Colors.red, size: 16),
                const SizedBox(width: 6),
                Text(
                  'Tehlikeli Alan',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: Colors.red.shade700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.red.shade300),
                borderRadius: BorderRadius.circular(8),
                color: Colors.red.withAlpha(15),
              ),
              child: ListTile(
                leading: const Icon(Icons.delete_forever, color: Colors.red),
                title: const Text(
                  'Hesabı Kalıcı Olarak Sil',
                  style: TextStyle(
                      color: Colors.red, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Tüm verileriniz kalıcı olarak silinir.',
                  style: TextStyle(fontSize: 12),
                ),
                onTap: _deleteAccount,
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
