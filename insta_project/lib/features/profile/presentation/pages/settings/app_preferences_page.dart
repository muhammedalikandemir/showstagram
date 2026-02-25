// Bilal Tarafından Yazıldı

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../../providers/theme_provider.dart';
import '../../../../../services/database_service.dart';

/// Uygulama tercihlerini yöneten sayfa (tema ve dil seçimi)
class AppPreferencesPage extends StatefulWidget {
  const AppPreferencesPage({super.key});

  @override
  State<AppPreferencesPage> createState() => _AppPreferencesPageState();
}

class _AppPreferencesPageState extends State<AppPreferencesPage> {
  static const _langKey = 'app_language';
  static const _languages = [
    {'code': 'tr', 'label': 'Türkçe'},
    {'code': 'en', 'label': 'English'},
  ];
  String _selectedLang = 'tr';
  bool _isDeleting = false;
  final DatabaseService _databaseService = DatabaseService();

  @override
  void initState() {
    super.initState();
    _loadLang();
  }

  Future<void> _loadLang() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_langKey) ?? 'tr';
    if (mounted) setState(() => _selectedLang = saved);
  }

  Future<void> _saveLang(String code) async {
    setState(() => _selectedLang = code);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_langKey, code);
  }

  Future<void> _confirmSignOut() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Çıkış Yap'),
        content: const Text('Hesabınızdan çıkış yapmak istiyor musunuz?'),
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
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // Adım 1 — Uyarı + onay
    final step1 = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.red),
            const SizedBox(width: 8),
            const Text('Hesabı Sil'),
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

    // Adım 2 — Şifre ile yeniden doğrulama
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
      // Yeniden doğrulama
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: passwordController.text.trim(),
      );
      await user.reauthenticateWithCredential(credential);

      // Firestore verilerini temizle
      await _databaseService.deleteUserData(user.uid);

      // Firebase Auth hesabını sil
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Uygulama Tercihleri')),
      body: _isDeleting
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: Colors.red),
                  SizedBox(height: 16),
                  Text('Hesap siliniyor...'),
                ],
              ),
            )
          : Consumer<ThemeProvider>(
              builder: (context, themeProvider, _) {
                return ListView(
                  children: [
                    // ── Görünüm ──────────────────────────────────
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
                      child: Text(
                        'Görünüm',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                    SwitchListTile(
                      title: const Text('Karanlık Mod'),
                      subtitle:
                          Text(themeProvider.isDarkMode ? 'Açık' : 'Kapalı'),
                      secondary: Icon(
                        themeProvider.isDarkMode
                            ? Icons.dark_mode
                            : Icons.light_mode,
                      ),
                      value: themeProvider.isDarkMode,
                      onChanged: (val) => themeProvider.setTheme(val),
                    ),
                    const Divider(),
                    // ── Dil ──────────────────────────────────────
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Text(
                        'Dil',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                    for (final lang in _languages)
                      RadioListTile<String>(
                        title: Text(lang['label']!),
                        value: lang['code']!,
                        groupValue: _selectedLang,
                        onChanged: (val) {
                          if (val != null) _saveLang(val);
                        },
                      ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 4, 16, 16),
                      child: Text(
                        'Dil seçimi kaydedilir. Tam dil desteği yakında eklenecek.',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ),
                    const Divider(),
                    // ── Hesap ────────────────────────────────────
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Text(
                        'Hesap',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.logout, color: Colors.red),
                      title: const Text('Çıkış Yap',
                          style: TextStyle(color: Colors.red)),
                      onTap: _confirmSignOut,
                    ),
                    const Divider(),
                    // ── Tehlikeli Alan ───────────────────────────
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Row(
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
                    ),
                    Container(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.red.shade300),
                        borderRadius: BorderRadius.circular(8),
                        color: Colors.red.withAlpha(15),
                      ),
                      child: ListTile(
                        leading:
                            const Icon(Icons.delete_forever, color: Colors.red),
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
                    const SizedBox(height: 24),
                  ],
                );
              },
            ),
    );
  }
}
