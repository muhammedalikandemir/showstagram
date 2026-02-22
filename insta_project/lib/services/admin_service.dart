// ============================================================
// Bilal Tarafından Yazıldı
// Admin Service - Kullanıcı Yönetimi ve Admin İşlemleri
// ============================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_model.dart';

/// Admin işlemleri için servis
class AdminService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Kullanıcının admin olup olmadığını kontrol et
  Future<bool> isAdmin() async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return false;

      final userDoc = await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .get();

      if (!userDoc.exists) return false;

      final userData = userDoc.data();
      final role = userData?['role']?.toString().toLowerCase();
      return role == 'admin' || role == 'developer';
    } catch (e) {
      return false;
    }
  }

  /// Kullanıcının developer olup olmadığını kontrol et
  Future<bool> isDeveloper() async {
    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) return false;

      final userDoc = await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .get();

      if (!userDoc.exists) return false;

      final userData = userDoc.data();
      final role = userData?['role']?.toString().toLowerCase();
      return role == 'developer';
    } catch (e) {
      return false;
    }
  }

  /// Tüm kullanıcıları getir (admin için)
  Future<List<UserModel>> getAllUsers({int limit = 50}) async {
    try {
      final isAdminUser = await isAdmin();
      if (!isAdminUser) {
        throw Exception('Bu işlem için admin yetkisi gerekli');
      }

      final querySnapshot = await _firestore
          .collection('users')
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get();

      return querySnapshot.docs
          .map((doc) => UserModel.fromDocument(doc))
          .toList();
    } catch (e) {
      throw Exception('Kullanıcılar getirilirken hata: $e');
    }
  }

  /// Kullanıcı rolünü değiştir
  /// NOT: Bu metod devre dışı bırakıldı. Admin rolleri sadece kaynak koddan ve Firebase'den değiştirilebilir.
  @Deprecated('Rol değiştirme sadece kaynak koddan yapılabilir')
  Future<void> changeUserRole(String userId, UserRole newRole) async {
    throw Exception('Rol değiştirme özelliği devre dışı. Admin rolleri sadece kaynak koddan ve Firebase konsolundan değiştirilebilir.');
  }

  /// Kullanıcıyı doğrula (verified badge)
  Future<void> verifyUser(String userId, bool verified) async {
    try {
      final isAdminUser = await isAdmin();
      if (!isAdminUser) {
        throw Exception('Bu işlem için admin yetkisi gerekli');
      }

      await _firestore.collection('users').doc(userId).update({
        'isVerified': verified,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Doğrulama durumu değiştirilemedi: $e');
    }
  }

  /// Kullanıcıyı sil (soft delete)
  Future<void> deleteUser(String userId) async {
    try {
      final isAdminUser = await isAdmin();
      if (!isAdminUser) {
        throw Exception('Bu işlem için admin yetkisi gerekli');
      }

      // Kullanıcının verilerini arşivle
      final userDoc = await _firestore.collection('users').doc(userId).get();
      if (userDoc.exists) {
        await _firestore.collection('deleted_users').doc(userId).set({
          ...userDoc.data()!,
          'deletedAt': FieldValue.serverTimestamp(),
          'deletedBy': _auth.currentUser?.uid,
        });

        // Kullanıcıyı sil
        await _firestore.collection('users').doc(userId).delete();
      }
    } catch (e) {
      throw Exception('Kullanıcı silinemedi: $e');
    }
  }

  /// Kullanıcı istatistiklerini getir
  Future<Map<String, dynamic>> getUserStats() async {
    try {
      final isAdminUser = await isAdmin();
      if (!isAdminUser) {
        throw Exception('Bu işlem için admin yetkisi gerekli');
      }

      final usersSnapshot = await _firestore.collection('users').get();
      final postsSnapshot = await _firestore.collection('posts').get();

      int totalUsers = usersSnapshot.docs.length;
      int totalPosts = postsSnapshot.docs.length;
      int verifiedUsers = usersSnapshot.docs
          .where((doc) => doc.data()['isVerified'] == true)
          .length;
      int adminUsers = usersSnapshot.docs
          .where((doc) {
            final role = doc.data()['role']?.toString().toLowerCase();
            return role == 'admin' || role == 'developer';
          })
          .length;

      return {
        'totalUsers': totalUsers,
        'totalPosts': totalPosts,
        'verifiedUsers': verifiedUsers,
        'adminUsers': adminUsers,
      };
    } catch (e) {
      throw Exception('İstatistikler alınamadı: $e');
    }
  }

  /// Post'u sil (admin)
  Future<void> deletePost(String postId) async {
    try {
      final isAdminUser = await isAdmin();
      if (!isAdminUser) {
        throw Exception('Bu işlem için admin yetkisi gerekli');
      }

      final postDoc = await _firestore.collection('posts').doc(postId).get();
      if (postDoc.exists) {
        // Post'u arşivle
        await _firestore.collection('deleted_posts').doc(postId).set({
          ...postDoc.data()!,
          'deletedAt': FieldValue.serverTimestamp(),
          'deletedBy': _auth.currentUser?.uid,
        });

        // Post'u sil
        await _firestore.collection('posts').doc(postId).delete();
      }
    } catch (e) {
      throw Exception('Post silinemedi: $e');
    }
  }

  /// Kullanıcıları ara (admin)
  Future<List<UserModel>> searchUsers(String query) async {
    try {
      final isAdminUser = await isAdmin();
      if (!isAdminUser) {
        throw Exception('Bu işlem için admin yetkisi gerekli');
      }

      final querySnapshot = await _firestore
          .collection('users')
          .where('username', isGreaterThanOrEqualTo: query.toLowerCase())
          .where('username', isLessThanOrEqualTo: '${query.toLowerCase()}\uf8ff')
          .limit(20)
          .get();

      return querySnapshot.docs
          .map((doc) => UserModel.fromDocument(doc))
          .toList();
    } catch (e) {
      throw Exception('Arama yapılamadı: $e');
    }
  }

  /// İlk admin hesabını oluştur (sadece ilk kurulumda)
  Future<void> createInitialAdmin(String userId) async {
    try {
      // İlk admin hesabını kontrol et
      final adminsQuery = await _firestore
          .collection('users')
          .where('role', whereIn: ['admin', 'developer'])
          .limit(1)
          .get();

      // Eğer hiç admin yoksa, bu kullanıcıyı developer yap
      if (adminsQuery.docs.isEmpty) {
        await _firestore.collection('users').doc(userId).update({
          'role': 'developer',
          'isVerified': true,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      throw Exception('İlk admin oluşturulamadı: $e');
    }
  }
}
