// ============================================================
// Güncelleyen: Bilal
// Hardcoded Admin Email Sistemi Entegrasyonu
// ============================================================

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'database_service.dart';
import 'notification_service.dart';

/// Authentication işlemlerini yöneten servis sınıfı
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final DatabaseService _databaseService = DatabaseService();

  // Hardcoded admin email listesi (sadece burada değiştirilebilir)
  static const List<String> _adminEmails = [
    'bilalizzettin05@gmail.com',
    // Yeni admin email'leri buraya ekleyin
  ];

  /// Email'in admin listesinde olup olmadığını kontrol et
  static bool isAdminEmail(String email) {
    return _adminEmails.contains(email.toLowerCase());
  }

  // Mevcut kullanıcıyı al
  User? get currentUser => _auth.currentUser;
  
  // Auth state değişikliklerini dinle
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Kullanıcı kaydı oluştur
  /// [email] - Kullanıcı email adresi
  /// [password] - Kullanıcı şifresi
  /// [username] - Kullanıcı adı (unique olmalı)
  /// [displayName] - Görünen ad
  Future<UserCredential> signUp({
    required String email,
    required String password,
    required String username,
    required String displayName,
  }) async {
    try {
      // Username'in unique olup olmadığını kontrol et
      final usernameExists = await _checkUsernameExists(username);
      if (usernameExists) {
        throw Exception('Bu kullanıcı adı zaten kullanılıyor');
      }

      // Firebase Auth ile kullanıcı oluştur
      final UserCredential userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Firestore'da kullanıcı dökümanı oluştur
      if (userCredential.user != null) {
        await _createUserDocument(
          userId: userCredential.user!.uid,
          email: email,
          username: username,
          displayName: displayName,
        );
        await userCredential.user!.sendEmailVerification();
        await NotificationService.instance.syncTokenForSignedInUser();
      }

      return userCredential;
    } on FirebaseAuthException catch (e) {
      throw Exception(_handleAuthException(e));
    }
  }

  /// Kullanıcı girişi
  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      await NotificationService.instance.syncTokenForSignedInUser();
      return credential;
    } on FirebaseAuthException catch (e) {
      throw Exception(_handleAuthException(e));
    }
  }

  /// Kullanıcı çıkışı
  Future<void> signOut() async {
    final userId = _auth.currentUser?.uid;
    if (userId != null && userId.isNotEmpty) {
      await _databaseService.setUserPresence(userId: userId, isOnline: false);
    }
    await NotificationService.instance.clearToken();
    await _auth.signOut();
  }

  /// Şifre sıfırlama emaili gönder
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw Exception(_handleAuthException(e));
    }
  }

  /// Kullanıcı dökümanı oluştur
  Future<void> _createUserDocument({
    required String userId,
    required String email,
    required String username,
    required String displayName,
  }) async {
    final userRef = _firestore.collection('users').doc(userId);
    
    // Email hardcoded admin listesinde mi kontrol et
    final bool isAdminUser = isAdminEmail(email);
    
    await userRef.set({
      'uid': userId,
      'email': email,
      'username': username.toLowerCase(),
      'displayName': displayName,
      'bio': '',
      'photoUrl': '',
      'followers': 0,
      'following': 0,
      'postCount': 0,
      'role': isAdminUser ? 'developer' : 'user',
      'isVerified': isAdminUser,  // Admin kullanıcılar otomatik doğrulanır
      'requiresEmailVerification': !isAdminUser,
      'isOnline': false,
      'onboardingInterests': const <String>[],
      'onboardingCompletedAt': null,
      'createdAt': FieldValue.serverTimestamp(),
      'lastActiveAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Username'in daha önce kullanılıp kullanılmadığını kontrol et
  Future<bool> _checkUsernameExists(String username) async {
    final querySnapshot = await _firestore
        .collection('users')
        .where('username', isEqualTo: username.toLowerCase())
        .limit(1)
        .get();
    
    return querySnapshot.docs.isNotEmpty;
  }

  /// Firebase Auth hatalarını yönet
  String _handleAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'weak-password':
        return 'Şifre çok zayıf';
      case 'email-already-in-use':
        return 'Bu email adresi zaten kullanımda';
      case 'invalid-email':
        return 'Geçersiz email adresi';
      case 'user-not-found':
        return 'Kullanıcı bulunamadı';
      case 'wrong-password':
        return 'Hatalı şifre';
      case 'user-disabled':
        return 'Bu hesap devre dışı bırakılmış';
      case 'too-many-requests':
        return 'Çok fazla deneme yapıldı. Lütfen daha sonra tekrar deneyin';
      case 'operation-not-allowed':
        return 'Bu işlem şu anda kullanılamıyor';
      default:
        return 'Bir hata oluştu: ${e.message}';
    }
  }
}
