// Bilal Tarafından Yazıldı

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../../providers/language_provider.dart';
import '../../../../../providers/theme_provider.dart';

/// Görünüm ve dil tercihlerini yöneten sayfa
class AppPreferencesPage extends StatefulWidget {
  const AppPreferencesPage({super.key});

  @override
  State<AppPreferencesPage> createState() => _AppPreferencesPageState();
}

class _AppPreferencesPageState extends State<AppPreferencesPage> {
  static const _languages = [
    {'code': 'tr', 'label': 'Türkçe'},
    {'code': 'en', 'label': 'English'},
  ];

  // Hesap işlemleri AccountSettingsPage'e taşındı

  @override
  Widget build(BuildContext context) {
    final languageProvider = context.watch<LanguageProvider>();
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('appearance_and_language'))),
      body: Consumer<ThemeProvider>(
              builder: (context, themeProvider, _) {
                return ListView(
                  children: [
                    // ── Görünüm ──────────────────────────────────
                    Padding(
                      padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
                      child: Text(
                        context.tr('appearance'),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                    SwitchListTile(
                      title: Text(context.tr('dark_mode')),
                      subtitle:
                          Text(themeProvider.isDarkMode ? context.tr('on') : context.tr('off')),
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
                    Padding(
                      padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Text(
                        context.tr('language'),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                    RadioGroup<String>(
                      groupValue: languageProvider.languageCode,
                      onChanged: (val) {
                        if (val != null) {
                          languageProvider.setLanguage(val);
                        }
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
                    const SizedBox(height: 16),
                  ],
                );
              },
            ),
    );
  }
}
