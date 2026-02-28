
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LanguageProvider with ChangeNotifier {
  static const String _langKey = 'app_language';
  String _languageCode = 'tr';

  String get languageCode => _languageCode;
  Locale get locale => Locale(_languageCode);

  LanguageProvider() {
    _loadLanguageFromPrefs();
  }

  Future<void> _loadLanguageFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_langKey) ?? 'tr';
      if (saved != _languageCode) {
        _languageCode = saved;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Error loading language: $e');
    }
  }

  Future<void> setLanguage(String code) async {
    if (code != 'tr' && code != 'en') return;
    if (_languageCode == code) return;
    _languageCode = code;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_langKey, code);
    } catch (e) {
      debugPrint('Error saving language: $e');
    }
  }
}
