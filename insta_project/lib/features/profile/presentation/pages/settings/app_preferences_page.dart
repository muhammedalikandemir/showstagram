// Bilal Tarafından Yazıldı

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../../providers/theme_provider.dart';

/// Görünüm ve dil tercihlerini yöneten sayfa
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

  // Hesap işlemleri AccountSettingsPage'e taşındı

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Görünüm & Dil')),
      body: Consumer<ThemeProvider>(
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
                    RadioGroup<String>(
                      groupValue: _selectedLang,
                      onChanged: (val) {
                        if (val != null) _saveLang(val);
                      },
                      child: Column(
                        children: [
                          for (final lang in _languages)
                            RadioListTile<String>(
                              title: Text(lang['label']!),
                              value: lang['code']!,
                            ),
                        ],
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 4, 16, 16),
                      child: Text(
                        'Dil seçimi kaydedilir. Tam dil desteği yakında eklenecek.',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                );
              },
            ),
    );
  }
}
