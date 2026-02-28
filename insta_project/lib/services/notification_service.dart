// ============================================================
// NotificationService — Firebase Cloud Messaging (FCM)
// - İzin iste
// - FCM token'ı Firestore'a kaydet (users/{uid}.fcmToken)
// - Token yenilendiğinde otomatik güncelle
// - Ön planda açık gelen mesajları göster
// ============================================================

import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';

import '../features/dm/presentation/pages/dm_chat_page.dart';
import '../features/dm/presentation/pages/dm_inbox_page.dart';
import '../features/feed/presentation/pages/post_detail_page.dart';
import '../features/profile/presentation/pages/user_profile_page.dart';
import '../features/activity/presentation/pages/activity_page.dart';
import '../features/reels/presentation/pages/reels_page.dart';
import '../shared/widgets/network_video_player.dart';
import 'database_service.dart';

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
  final _databaseService = DatabaseService();
  StreamSubscription<User?>? _authStateSub;
  bool _initialized = false;
  GlobalKey<NavigatorState>? _navigatorKey;
  Map<String, dynamic>? _pendingNavigationData;

  // Yerel bildirim kanalı (Android için)
  static const _androidChannel = AndroidNotificationChannel(
    'high_importance_channel',
    'Yüksek Öncelikli Bildirimler',
    description: 'Bu kanal uygulama bildirimleri için kullanılır.',
    importance: Importance.high,
  );

  final _localNotifications = FlutterLocalNotificationsPlugin();

  void attachNavigatorKey(GlobalKey<NavigatorState> navigatorKey) {
    _navigatorKey = navigatorKey;
    _flushPendingNavigation();
  }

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
    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _handleLocalNotificationTap,
      onDidReceiveBackgroundNotificationResponse:
          _handleBackgroundLocalNotificationTap,
    );

    // 5. FCM token'ı al ve Firestore'a kaydet
    await _saveToken();

    // 6. Token yenilendiğinde otomatik güncelle
    _fcm.onTokenRefresh.listen(_updateToken);

    // 7. Ön planda gelen mesajları yerel bildirim olarak göster
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // 8. Bildirime tıklayınca uygulamayı doğru sayfaya aç
    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageOpenedApp);
    final initialMessage = await _fcm.getInitialMessage();
    if (initialMessage != null) {
      _handleMessageOpenedApp(initialMessage);
    }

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
      payload: jsonEncode(message.data),
    );
  }

  void _handleMessageOpenedApp(RemoteMessage message) {
    debugPrint('[FCM] Bildirime tıklanarak açıldı: ${message.data}');
    _navigateFromPayloadMap(message.data);
  }

  @pragma('vm:entry-point')
  static void _handleBackgroundLocalNotificationTap(
    NotificationResponse response,
  ) {}

  void _handleLocalNotificationTap(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map<String, dynamic>) {
        _navigateFromPayloadMap(decoded);
      } else if (decoded is Map) {
        _navigateFromPayloadMap(
          decoded.map((key, value) => MapEntry('$key', value)),
        );
      }
    } catch (_) {
      // Eski payload formatları için sessizce geç.
    }
  }

  void _navigateFromPayloadMap(Map<String, dynamic> data) {
    final route = (data['route'] ?? '').toString();
    if (route == 'dm_chat' || route == 'dm_inbox' || route == 'dm') {
      final threadId = (data['threadId'] ?? '').toString().trim();
      final senderId = (data['senderId'] ?? '').toString().trim();
      if (threadId.isNotEmpty && senderId.isNotEmpty) {
        _openDmChat(threadId: threadId, otherUserId: senderId);
        return;
      }
      _openDmInbox();
      return;
    }

    if (route == 'user_profile') {
      final userId = (data['senderId'] ?? '').toString().trim();
      final username = (data['username'] ?? '').toString().trim();
      final avatarUrl = (data['avatarUrl'] ?? '').toString().trim();
      _openUserProfile(
        userId: userId,
        username: username,
        avatarUrl: avatarUrl,
      );
      return;
    }

    if (route == 'post_detail') {
      final postId = (data['postId'] ?? '').toString().trim();
      final mentionSource = (data['mentionSource'] ?? '').toString().trim();
      final openCommentsOnOpen =
          (data['openCommentsOnOpen'] ?? '').toString().trim() == 'true' ||
          mentionSource == 'comment';
      _openPostDetail(
        postId: postId,
        openCommentsOnOpen: openCommentsOnOpen,
      );
      return;
    }

    if (route == 'activity') {
      _openActivity();
    }
  }

  void _openDmChat({required String threadId, required String otherUserId}) {
    final navigator = _navigatorKey?.currentState;
    if (navigator == null) {
      _pendingNavigationData = <String, dynamic>{
        'route': 'dm_chat',
        'threadId': threadId,
        'senderId': otherUserId,
      };
      return;
    }
    navigator.push(
      MaterialPageRoute(
        builder: (_) => DmChatPage(threadId: threadId, otherUserId: otherUserId),
      ),
    );
  }

  void _openDmInbox() {
    final navigator = _navigatorKey?.currentState;
    if (navigator == null) {
      _pendingNavigationData = <String, dynamic>{'route': 'dm_inbox'};
      return;
    }
    navigator.push(MaterialPageRoute(builder: (_) => const DmInboxPage()));
  }

  Future<void> _openUserProfile({
    required String userId,
    required String username,
    required String avatarUrl,
  }) async {
    if (userId.isEmpty) {
      _openActivity();
      return;
    }

    var resolvedUsername = username;
    var resolvedAvatarUrl = avatarUrl;
    if (resolvedUsername.isEmpty) {
      final senderUser = await _databaseService.getUser(userId);
      if (senderUser != null) {
        resolvedUsername = senderUser.username.isNotEmpty
            ? senderUser.username
            : senderUser.displayName;
        if (resolvedAvatarUrl.isEmpty) {
          resolvedAvatarUrl = senderUser.photoUrl;
        }
      }
    }
    if (resolvedUsername.isEmpty) {
      resolvedUsername = 'user';
    }

    final navigator = _navigatorKey?.currentState;
    if (navigator == null) {
      _pendingNavigationData = <String, dynamic>{
        'route': 'user_profile',
        'senderId': userId,
        'username': resolvedUsername,
        'avatarUrl': resolvedAvatarUrl,
      };
      return;
    }

    navigator.push(
      MaterialPageRoute(
        builder: (_) => UserProfilePage(
          username: resolvedUsername,
          userId: userId,
          avatarUrl: resolvedAvatarUrl.isNotEmpty ? resolvedAvatarUrl : null,
        ),
      ),
    );
  }

  Future<void> _openPostDetail({
    required String postId,
    required bool openCommentsOnOpen,
  }) async {
    if (postId.isEmpty) {
      _openActivity();
      return;
    }

    final post = await _databaseService.getPostById(postId);
    if (post == null) {
      _openActivity();
      return;
    }

    final navigator = _navigatorKey?.currentState;
    if (navigator == null) {
      _pendingNavigationData = <String, dynamic>{
        'route': 'post_detail',
        'postId': postId,
        'openCommentsOnOpen': '$openCommentsOnOpen',
      };
      return;
    }

    if (post.isVideo) {
      final playbackUrl = post.effectivePlaybackUrl.trim();
      if (playbackUrl.isNotEmpty) {
        unawaited(
          NetworkVideoPlayer.prefetch(playbackUrl).timeout(
            const Duration(milliseconds: 220),
            onTimeout: () {},
          ),
        );
      }
      navigator.push(
        MaterialPageRoute(
          builder: (_) => ReelsPage(
            initialReels: [post],
            initialIndex: 0,
          ),
        ),
      );
      return;
    }

    final author = await _databaseService.getUser(post.userId);
    final username = (author?.username.isNotEmpty ?? false)
        ? author!.username
        : (author?.displayName.isNotEmpty ?? false)
        ? author!.displayName
        : 'user';
    final timeLabel = post.createdAt != null
        ? DateFormat('dd MMM yyyy • HH:mm').format(post.createdAt!)
        : 'now';
    final currentUserId = _auth.currentUser?.uid;

    navigator.push(
      MaterialPageRoute(
        builder: (_) => PostDetailPage(
          username: username,
          caption: post.caption,
          likeCount: post.likes,
          commentCount: post.commentCount,
          timeAgo: timeLabel,
          imagePaths: const [],
          imageUrls: <String>[
            post.isVideo
                ? post.effectivePlaybackUrl
                : post.effectiveImageFullUrl,
          ],
          mediaType: post.mediaType,
          postId: post.postId,
          currentUserId: currentUserId,
          postOwnerId: post.userId,
          posterUrl: post.effectivePosterUrl,
          isMediaReadyForPlayback: post.isReadyForPlayback,
          openCommentsOnOpen: openCommentsOnOpen,
        ),
      ),
    );
  }

  void _openActivity() {
    final navigator = _navigatorKey?.currentState;
    if (navigator == null) {
      _pendingNavigationData = <String, dynamic>{'route': 'activity'};
      return;
    }
    navigator.push(MaterialPageRoute(builder: (_) => const ActivityPage()));
  }

  void _flushPendingNavigation() {
    final pendingData = _pendingNavigationData;
    if (pendingData == null) return;
    _pendingNavigationData = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _navigateFromPayloadMap(pendingData);
    });
  }
}
