// ============================================================
// HIGH CONTRAST TEMA — Diğer temalardan tamamen bağımsız
// Buraya dokunmak sadece Yüksek Kontrast modunu etkiler.
// ============================================================

import 'package:flutter/material.dart';

// High contrast tema sadece kendi renklerini kullanır — sistem fontu
const _bg          = Color(0xFF000000);
const _surface     = Color(0xFF0A0A0A);
const _txt         = Color(0xFFFFFFFF);
const _txtSub      = Color(0xFFCCCCCC);
const _border      = Color(0xFFFFFFFF);
const _divider     = Color(0xFF555555);
const _icon        = Color(0xFFFFFFFF);
const _brand       = Color(0xFF5C0002);

class HighContrastTheme {
  static ThemeData get data {
    return ThemeData(
      useMaterial3: false,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: _bg,
      colorScheme: const ColorScheme.dark(
        primary: _brand,
        secondary: _brand,
        surface: _surface,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: _txt,
        error: Color(0xFFFF5555),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: _bg,
        foregroundColor: _txt,
        elevation: 0,
        centerTitle: true,
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w900,
          color: _txt,
        ),
        titleLarge: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: _txt,
        ),
        titleMedium: TextStyle(
          fontSize: 16.5,
          fontWeight: FontWeight.w700,
          color: _txt,
        ),
        bodyMedium: TextStyle(
          fontSize: 15,
          height: 1.3,
          color: _txt,
        ),
        bodySmall: TextStyle(
          fontSize: 13,
          height: 1.2,
          color: _txtSub,
        ),
      ),
      dividerColor: _divider,
      iconTheme: const IconThemeData(color: _icon),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: _txt,
          side: const BorderSide(color: _border, width: 2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        hintStyle: const TextStyle(color: _txtSub),
        filled: false,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: _border, width: 2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: _border, width: 2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: _brand, width: 2.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: _brand,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: _brand,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      cardTheme: CardThemeData(
        color: _surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: _border, width: 1.5),
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: _bg,
        selectedItemColor: _brand,
        unselectedItemColor: _txtSub,
        type: BottomNavigationBarType.fixed,
        showSelectedLabels: false,
        showUnselectedLabels: false,
        selectedIconTheme: IconThemeData(size: 27),
        unselectedIconTheme: IconThemeData(size: 24),
      ),
      tabBarTheme: const TabBarThemeData(
        indicatorColor: _txt,
        labelColor: _txt,
        unselectedLabelColor: _txtSub,
      ),
    );
  }
}
