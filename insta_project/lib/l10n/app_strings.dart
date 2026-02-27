import 'package:flutter/widgets.dart';

class AppStrings {
  static const Map<String, Map<String, String>> _strings = {
    'tr': {
      'appearance_and_language': 'Görünüm & Dil',
      'appearance': 'Görünüm',
      'dark_mode': 'Karanlık Mod',
      'on': 'Açık',
      'off': 'Kapalı',
      'language': 'Dil',
      'home': 'Ana Sayfa',
      'search': 'Ara',
      'activity': 'Aktivite',
      'profile': 'Profil',
      'likes': 'Beğeniler',
      'messages': 'Mesajlar',
      'stories_list': 'Hikaye listesi',
      'showstagram': 'Showstagram',
      'login_subtitle': 'Hesabına giriş yap',
      'email': 'Email',
      'password': 'Şifre',
      'login': 'Giriş Yap',
      'forgot_password': 'Şifreni mi unuttun?',
      'or': 'VEYA',
      'no_account': 'Hesabın yok mu? ',
      'sign_up': 'Kayıt Ol',
      'email_required': 'Email gerekli',
      'email_invalid': 'Geçerli bir email girin',
      'password_required': 'Şifre gerekli',
      'password_min_6': 'Şifre en az 6 karakter olmalı',
      'see_stories_login': 'Hikayeleri görmek için giriş yapın',
      'follow_none': 'Henüz kimseyi takip etmiyorsun',
      'followed_users_not_found': 'Takip edilen kullanıcı bulunamadı',
      'feed_login_required': 'Feed görmek için giriş yapın',
      'feed_empty':
          'Feed boş. Takip ettiğin hesapların postları burada görünecek.',
      'date_unknown': 'Tarih bilinmiyor',
      'account_settings': 'Hesap Ayarları',
      'saved_posts': 'Kaydedilen Postlar',
      'liked_posts': 'Beğenilenler',
      'blocked_users': 'Engellenenler',
      'commented_posts': 'Yorum Atılan Postlar',
      'interests': 'İlgi Alanlarım',
      'sign_out': 'Çıkış Yap',
      'sign_out_confirm': 'Hesabınızdan çıkış yapmak istiyor musunuz?',
      'cancel': 'İptal',
    },
    'en': {
      'appearance_and_language': 'Appearance & Language',
      'appearance': 'Appearance',
      'dark_mode': 'Dark Mode',
      'on': 'On',
      'off': 'Off',
      'language': 'Language',
      'home': 'Home',
      'search': 'Search',
      'activity': 'Activity',
      'profile': 'Profile',
      'likes': 'Likes',
      'messages': 'Messages',
      'stories_list': 'Stories list',
      'showstagram': 'Showstagram',
      'login_subtitle': 'Log in to your account',
      'email': 'Email',
      'password': 'Password',
      'login': 'Log In',
      'forgot_password': 'Forgot password?',
      'or': 'OR',
      'no_account': "Don't have an account? ",
      'sign_up': 'Sign Up',
      'email_required': 'Email is required',
      'email_invalid': 'Enter a valid email',
      'password_required': 'Password is required',
      'password_min_6': 'Password must be at least 6 characters',
      'see_stories_login': 'Log in to view stories',
      'follow_none': "You aren't following anyone yet",
      'followed_users_not_found': 'No followed users found',
      'feed_login_required': 'Log in to view feed',
      'feed_empty':
          'Feed is empty. Posts from users you follow will appear here.',
      'date_unknown': 'Date unknown',
      'account_settings': 'Account Settings',
      'saved_posts': 'Saved Posts',
      'liked_posts': 'Liked Posts',
      'blocked_users': 'Blocked Users',
      'commented_posts': 'Commented Posts',
      'interests': 'My Interests',
      'sign_out': 'Sign Out',
      'sign_out_confirm': 'Do you want to sign out of your account?',
      'cancel': 'Cancel',
    },
  };

  static String of(BuildContext context, String key) {
    final code = Localizations.localeOf(context).languageCode;
    final selected = _strings[code] ?? _strings['tr']!;
    return selected[key] ?? _strings['tr']![key] ?? key;
  }
}

extension AppStringsExtension on BuildContext {
  String tr(String key) => AppStrings.of(this, key);
}
