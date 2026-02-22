// ============================================================
// Bilal Tarafından Yazıldı
// Theme Provider - Aydınlık/Karanlık Mod Yönetimi
// ============================================================

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeProvider with ChangeNotifier {
  static const String _themeKey = 'theme_mode';
  bool _isDarkMode = false;
  
  bool get isDarkMode => _isDarkMode;
  
  ThemeMode get themeMode => _isDarkMode ? ThemeMode.dark : ThemeMode.light;
  
  ThemeProvider() {
    _loadThemeFromPrefs();
  }
  
  Future<void> _loadThemeFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isDarkMode = prefs.getBool(_themeKey) ?? false;
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading theme: $e');
    }
  }
  
  Future<void> toggleTheme() async {
    _isDarkMode = !_isDarkMode;
    notifyListeners();
    
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_themeKey, _isDarkMode);
    } catch (e) {
      debugPrint('Error saving theme: $e');
    }
  }
  
  Future<void> setTheme(bool isDark) async {
    if (_isDarkMode == isDark) return;
    
    _isDarkMode = isDark;
    notifyListeners();
    
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_themeKey, _isDarkMode);
    } catch (e) {
      debugPrint('Error saving theme: $e');
    }
  }
  
  // Light Theme Colors
  static const Color lightBackground = Colors.white;
  static const Color lightSurface = Color(0xFFFAFAFA);
  static const Color lightPrimary = Colors.black;
  static const Color lightSecondary = Color(0xFF666666);
  static const Color lightTextField = Color(0xFFF5F5F5);
  static const Color lightBorder = Color(0xFFE0E0E0);
  static const Color lightFocusBorder = Colors.black;
  
  // Dark Theme Colors
  static const Color darkBackground = Color(0xFF121212);
  static const Color darkSurface = Color(0xFF1E1E1E);
  static const Color darkPrimary = Colors.white;
  static const Color darkSecondary = Color(0xFFB0B0B0);
  static const Color darkTextField = Color(0xFF2A2A2A);
  static const Color darkBorder = Color(0xFF3A3A3A);
  static const Color darkFocusBorder = Colors.white;
  
  // Current theme colors
  Color get backgroundColor => _isDarkMode ? darkBackground : lightBackground;
  Color get surfaceColor => _isDarkMode ? darkSurface : lightSurface;
  Color get primaryColor => _isDarkMode ? darkPrimary : lightPrimary;
  Color get secondaryColor => _isDarkMode ? darkSecondary : lightSecondary;
  Color get textFieldColor => _isDarkMode ? darkTextField : lightTextField;
  Color get borderColor => _isDarkMode ? darkBorder : lightBorder;
  Color get focusBorderColor => _isDarkMode ? darkFocusBorder : lightFocusBorder;
  
  // Icon colors
  Color get iconColor => _isDarkMode ? const Color(0xFF9E9E9E) : const Color(0xFF757575);
  
  // Button colors
  Color get buttonColor => _isDarkMode ? Colors.white : Colors.black;
  Color get buttonTextColor => _isDarkMode ? Colors.black : Colors.white;
  
  // Error color
  Color get errorColor => Colors.red;
  
  // Success color
  Color get successColor => Colors.green;
}
