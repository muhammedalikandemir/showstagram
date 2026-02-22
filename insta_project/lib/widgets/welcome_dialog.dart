// ============================================================
// Bilal Tarafından Yazıldı
// Tek Seferlik Hoş Geldin Popup'ı
// ============================================================

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class WelcomeDialog {
  static const String _hasSeenWelcomeKey = 'has_seen_welcome_message';

  /// Kullanıcı daha önce popup'ı gördü mü kontrol et
  static Future<bool> hasSeenWelcome() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_hasSeenWelcomeKey) ?? false;
  }

  /// Popup'ı görüldü olarak işaretle
  static Future<void> markAsShown() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hasSeenWelcomeKey, true);
  }

  /// Hoş geldin dialog'unu göster (tek seferlik)
  static Future<void> showIfNeeded(BuildContext context) async {
    final hasSeen = await hasSeenWelcome();
    
    if (!hasSeen && context.mounted) {
      await Future.delayed(const Duration(milliseconds: 500)); // Animasyon için kısa bekleme
      
      if (context.mounted) {
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => const _WelcomeDialogContent(),
        );
        await markAsShown();
      }
    }
  }
}

class _WelcomeDialogContent extends StatelessWidget {
  const _WelcomeDialogContent();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      title: const Text(
        'Frontend Ekip Arkadaşıma',
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: const SingleChildScrollView(
        child: Text(
          'Değerli Flutter geliştirici frontend ekip arkadaşım,\n\n'
          'Ben bunu okuduğun ana kadar projemizde kullanıcı giriş yapma, kullanıcı oluşturma ve şifre sıfırlama tarafını hallettim. Biraz da test ettim, Firebase senkron çalışıyor. Şifre sıfırlamada kullanıcı mailine Firebase\'den bir mail gidiyor ve kullanıcı şifresini sıfırlıyor.\n\n'
          'Tabii bu sayfaların yapay zeka ile görselliğini iyileştirdim. Siyah-beyaz temaları var, ek olarak karanlık ve aydınlık modlar da mevcut.\n\n'
          'Ha son olarak, admin tarafı da olsun dedim ve admin kullanıcı oluşturdum. Şuanlık sadece benim mail admin kullanıcı olarak yazılı. Daha projenin diğer kısımları olmadığından test etmedim ama kodlar yazıldı.\n\n'
          'Şimdiden sana kolaylıklar diliyorum!\n\n'
          'Son son olarak, bu kullanıcı giriş falan sayfalarını şuanda göremiyeceksin. Görmek için app.dart içerisinde yorum satırıyla belirlenmiş şekilde yorum satırından çıkartman gerekiyor. Ki senin kafanı karıştırmasın, bide her seferinde giriş yapmak gerekmesin. En azından bende böyle.\n\n'
          '— Bilal',
          style: TextStyle(
            fontSize: 15,
            height: 1.6,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            foregroundColor: Colors.white,
            backgroundColor: const Color(0xFF405DE6),
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          child: const Text(
            'Anladım, Başlayalım',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actionsAlignment: MainAxisAlignment.center,
    );
  }
}
