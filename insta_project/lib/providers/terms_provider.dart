import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kullanım şartları kabul durumunu yöneten provider.
/// SharedPreferences'da 'terms_accepted' anahtarını kullanır.
class TermsProvider with ChangeNotifier {
  static const String _termsKey = 'terms_accepted';
  static const String _termsVersionKey = 'terms_version';

  /// Mevcut şartlar sürümü — içerik değişirse bu sayıyı artırın,
  /// kullanıcılar tekrar onay vermek zorunda kalır.
  static const int currentTermsVersion = 1;

  bool _accepted = false;
  bool _initialized = false;

  bool get accepted => _accepted;
  bool get initialized => _initialized;

  TermsProvider() {
    _loadFromPrefs();
  }

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedVersion = prefs.getInt(_termsVersionKey) ?? 0;
      // Kaydedilen sürüm güncel sürümle eşleşiyorsa kabul edilmiş demektir
      _accepted =
          (prefs.getBool(_termsKey) ?? false) &&
          savedVersion >= currentTermsVersion;
    } catch (e) {
      _accepted = false;
    } finally {
      _initialized = true;
      notifyListeners();
    }
  }

  /// Kullanıcı "Kabul Et" butonuna bastığında çağrılır.
  Future<void> accept() async {
    _accepted = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_termsKey, true);
      await prefs.setInt(_termsVersionKey, currentTermsVersion);
    } catch (e) {
      debugPrint('Şartlar kaydedilemedi: $e');
    }
  }

  /// Geliştirme/test amacıyla şartları sıfırla.
  Future<void> reset() async {
    _accepted = false;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_termsKey);
      await prefs.remove(_termsVersionKey);
    } catch (e) {
      debugPrint('Şartlar sıfırlanamadı: $e');
    }
  }
}
