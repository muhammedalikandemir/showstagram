// ============================================================
// NotificationService — Firebase Cloud Messaging (FCM)
// - İzin iste
// - FCM token'ı Firestore'a kaydet (users/{uid}.fcmToken)
// - Token yenilendiğinde otomatik güncelle
// - Ön planda açık gelen mesajları göster
// ============================================================

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Arka planda gelen mesajları işleyen top-level fonksiyon.
/// Bu fonksiyon widget ağacı dışında çalıştığı için ayrı tanımlanmalıdır.
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Firebase arka planda zaten başlatılmış olduğundan ek initializeApp gerekmez.
  debugPrint('[FCM Background] Mesaj alındı: ${message.messageId}');
}

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final _fcm = FirebaseMessaging.instance;
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;
  StreamSubscription<User?>? _authStateSub;
  bool _initialized = false;

  // Yerel bildirim kanalı (Android için)
  static const _androidChannel = AndroidNotificationChannel(
    'high_importance_channel',
    'Yüksek Öncelikli Bildirimler',
    description: 'Bu kanal uygulama bildirimleri için kullanılır.',
    importance: Importance.high,
  );

  final _localNotifications = FlutterLocalNotificationsPlugin();

  /// Uygulamayı başlatırken çağrılmalıdır.
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    // 1. Arka plan handler'ı kaydet
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // 2. İzin iste (iOS + Android 13+)
    final settings = await _fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      debugPrint('[FCM] Bildirim izni verildi.');
    } else {
      debugPrint('[FCM] Bildirim izni reddedildi: ${settings.authorizationStatus}');
    }

    // 3. Android yerel bildirim kanalını oluştur
    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_androidChannel);

    // 4. Yerel bildirimleri başlat
    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );
    await _localNotifications.initialize(initSettings);

    // 5. FCM token'ı al ve Firestore'a kaydet
    await _saveToken();

    // 6. Token yenilendiğinde otomatik güncelle
    _fcm.onTokenRefresh.listen(_updateToken);

    // 7. Ön planda gelen mesajları yerel bildirim olarak göster
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // 8. Bildirime tıklayınca uygulamayı doğru sayfaya aç
    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageOpenedApp);

    // 9. Kullanıcı giriş yaptığında token'ı tekrar kullanıcıya bağla
    _authStateSub?.cancel();
    _authStateSub = _auth.authStateChanges().listen((user) async {
      if (user != null) {
        await _saveToken();
      }
    });
  }

  // ─── Token İşlemleri ────────────────────────────────────────────────────────

  Future<void> _saveToken() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    try {
      final token = await _fcm.getToken();
      if (token != null) {
        await _updateTokenForUser(uid, token);
      }
    } catch (e) {
      debugPrint('[FCM] Token kaydedilemedi: $e');
    }
  }

  /// Girişten hemen sonra mevcut kullanıcı için token senkronu.
  Future<void> syncTokenForSignedInUser() async {
    await _saveToken();
  }

  Future<void> _updateToken(String token) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    await _updateTokenForUser(uid, token);
  }

  Future<void> _updateTokenForUser(String uid, String token) async {
    try {
      await _firestore.collection('users').doc(uid).update({
        'fcmToken': token,
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
      });
      debugPrint('[FCM] Token güncellendi: $token');
    } catch (e) {
      debugPrint('[FCM] Token Firestore güncellenemedi: $e');
    }
  }

  /// Kullanıcı çıkış yaparken token'ı temizle.
  Future<void> clearToken() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    try {
      await _fcm.deleteToken();
      await _firestore.collection('users').doc(uid).update({
        'fcmToken': FieldValue.delete(),
      });
      debugPrint('[FCM] Token temizlendi.');
    } catch (e) {
      debugPrint('[FCM] Token temizlenemedi: $e');
    }
  }

  // ─── Mesaj İşleme ───────────────────────────────────────────────────────────

  void _handleForegroundMessage(RemoteMessage message) {
    final notification = message.notification;
    final title = notification?.title ?? message.data['title']?.toString();
    final body = notification?.body ?? message.data['body']?.toString();
    if ((title ?? '').isEmpty && (body ?? '').isEmpty) return;

    debugPrint('[FCM Foreground] $title: $body');

    _localNotifications.show(
      message.messageId.hashCode,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _androidChannel.id,
          _androidChannel.name,
          channelDescription: _androidChannel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      payload: message.data['route'],
    );
  }

  void _handleMessageOpenedApp(RemoteMessage message) {
    // Burada Navigator ile belirli bir sayfaya yönlendirme yapılabilir.
    // Örnek: message.data['route'] == 'activity' → ActivityPage aç
    debugPrint('[FCM] Bildirime tıklanarak açıldı: ${message.data}');
  }
}
