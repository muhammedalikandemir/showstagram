// ============================================================
// LIGHT TEMA — Diğer temalardan tamamen bağımsız
// Buraya dokunmak sadece Light modu etkiler.
// ============================================================

import 'package:flutter/material.dart';

// Light tema sadece kendi renklerini kullanır
const _bg         = Color(0xFFF9FAFF);
const _surface    = Color(0xFFFFFFFF);
const _txt        = Color(0xFF111111);
const _txtSub     = Color(0xFF6E6E6E);
const _border     = Color(0xFFDDE3F0);
const _divider    = Color(0xFFE8ECF7);
const _icon       = Color(0xFF111111);
const _brand      = Color(0xFF5C0002);
const _inputFill  = Color(0xFFF2F2F2);

class LightTheme {
  static ThemeData get data {
    return ThemeData(
      useMaterial3: false,
      scaffoldBackgroundColor: _bg,
      colorScheme: const ColorScheme.light(
        primary: _brand,
        secondary: _brand,
        surface: _surface,
        onPrimary: Colors.white,
        onSurface: _txt,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: _bg,
        foregroundColor: _txt,
        elevation: 0,
        centerTitle: false,
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
          color: _txt,
        ),
        titleLarge: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.1,
          color: _txt,
        ),
        titleMedium: TextStyle(
          fontSize: 16.5,
          fontWeight: FontWeight.w700,
          color: _txt,
        ),
        bodyMedium: TextStyle(
          fontSize: 15,
          height: 1.22,
          color: _txt,
        ),
        bodySmall: TextStyle(
          fontSize: 12.5,
          height: 1.2,
          color: _txtSub,
        ),
      ),
      dividerColor: _divider,
      iconTheme: const IconThemeData(color: _icon),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: _txt,
          side: const BorderSide(color: _border),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(12),
              bottomLeft: Radius.circular(12),
              bottomRight: Radius.circular(20),
            ),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        hintStyle: const TextStyle(color: _txtSub),
        filled: true,
        fillColor: _inputFill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(12),
            bottomLeft: Radius.circular(12),
            bottomRight: Radius.circular(20),
          ),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(12),
            bottomLeft: Radius.circular(12),
            bottomRight: Radius.circular(20),
          ),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(12),
            bottomLeft: Radius.circular(12),
            bottomRight: Radius.circular(20),
          ),
          borderSide: const BorderSide(color: _brand, width: 1.4),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: _brand,
          elevation: 0,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(14),
              bottomLeft: Radius.circular(14),
              bottomRight: Radius.circular(24),
            ),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: _brand,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(12),
              bottomLeft: Radius.circular(12),
              bottomRight: Radius.circular(20),
            ),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: _bg,
        selectedItemColor: _icon,
        unselectedItemColor: _icon,
        type: BottomNavigationBarType.fixed,
        showSelectedLabels: false,
        showUnselectedLabels: false,
      ),
      tabBarTheme: const TabBarThemeData(
        indicatorColor: _brand,
        labelColor: _txt,
        unselectedLabelColor: _txtSub,
      ),
    );
  }
}


// Light tema sadece kendi renklerini kullanır
