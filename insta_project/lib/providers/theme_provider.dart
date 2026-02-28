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
  static const Color lightBackground = Color(0xFFF9FAFF);
  static const Color lightSurface = Color(0xFFFAFAFA);
  static const Color lightPrimary = Color(0xFF1B2030);
  static const Color lightSecondary = Color(0xFF67718B);
  static const Color lightTextField = Color(0xFFF1F4FB);
  static const Color lightBorder = Color(0xFFDCE2F0);
  static const Color lightFocusBorder = Color(0xFF8B5CFF);
  
  // Dark Theme Colors
  static const Color darkBackground = Color(0xFF0B0D12);
  static const Color darkSurface = Color(0xFF11141B);
  static const Color darkPrimary = Color(0xFFF5F7FF);
  static const Color darkSecondary = Color(0xFFA3ADC2);
  static const Color darkTextField = Color(0xFF1A2030);
  static const Color darkBorder = Color(0xFF273147);
  static const Color darkFocusBorder = Color(0xFF18E0FF);
  
  // Current theme colors
  Color get backgroundColor => _isDarkMode ? darkBackground : lightBackground;
  Color get surfaceColor => _isDarkMode ? darkSurface : lightSurface;
  Color get primaryColor => _isDarkMode ? darkPrimary : lightPrimary;
  Color get secondaryColor => _isDarkMode ? darkSecondary : lightSecondary;
  Color get textFieldColor => _isDarkMode ? darkTextField : lightTextField;
  Color get borderColor => _isDarkMode ? darkBorder : lightBorder;
  Color get focusBorderColor => _isDarkMode ? darkFocusBorder : lightFocusBorder;
  
  // Icon colors
  Color get iconColor =>
      _isDarkMode ? const Color(0xFFA8B2C8) : const Color(0xFF7482A4);
  
  // Button colors
  Color get buttonColor =>
      _isDarkMode ? const Color(0xFF18E0FF) : const Color(0xFF8B5CFF);
  Color get buttonTextColor => _isDarkMode ? Colors.black : Colors.white;
  
  // Error color
  Color get errorColor => Colors.red;
  
  // Success color
  Color get successColor => Colors.green;
}
