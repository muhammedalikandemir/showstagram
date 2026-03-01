// ============================================================
// DARK TEMA — Diğer temalardan tamamen bağımsız
// Buraya dokunmak sadece Dark modu etkiler.
// ============================================================

import 'package:flutter/material.dart';

// Dark tema sadece kendi renklerini kullanır
const _bg         = Color(0xFF0B0D12);
const _surface    = Color(0xFF11141B);
const _txt        = Color(0xFFF5F7FF);
const _txtSub     = Color(0xFFA3ADC2);
const _border     = Color(0xFF232B3A);
const _divider    = Color(0xFF1B2230);
const _icon       = Color(0xFFF5F7FF);
const _brand      = Color(0xFF5C0002);
const _accent     = Color(0xFF18E0FF);

class DarkTheme {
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
        onSurface: _txt,
        error: Color(0xFFFF4D67),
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
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
          color: _txt,
        ),
        titleLarge: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.15,
          color: _txt,
        ),
        titleMedium: TextStyle(
          fontSize: 16.5,
          fontWeight: FontWeight.w700,
          color: _txt,
        ),
        bodyMedium: TextStyle(
          fontSize: 15,
          height: 1.24,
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
        fillColor: _surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(12),
            bottomLeft: Radius.circular(12),
            bottomRight: Radius.circular(20),
          ),
          borderSide: const BorderSide(color: _border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(12),
            bottomLeft: Radius.circular(12),
            bottomRight: Radius.circular(20),
          ),
          borderSide: const BorderSide(color: _border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(12),
            bottomLeft: Radius.circular(12),
            bottomRight: Radius.circular(20),
          ),
          borderSide: const BorderSide(color: _accent, width: 1.4),
        ),
      ),
      cardTheme: CardThemeData(
        color: _surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: _border),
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
          textStyle: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.15),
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
        selectedItemColor: _brand,
        unselectedItemColor: _txtSub,
        type: BottomNavigationBarType.fixed,
        showSelectedLabels: false,
        showUnselectedLabels: false,
        selectedIconTheme: IconThemeData(size: 27),
        unselectedIconTheme: IconThemeData(size: 24),
      ),
      tabBarTheme: const TabBarThemeData(
        indicatorColor: _brand,
        labelColor: _txt,
        unselectedLabelColor: _txtSub,
      ),
    );
  }
}


// Dark tema sadece kendi renklerini kullanır
