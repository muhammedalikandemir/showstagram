import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';
import '../models/post_model.dart';

/// Firestore database işlemlerini yöneten servis sınıfı
class DatabaseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ==================== USER OPERATIONS ====================

  /// Kullanıcı bilgilerini getir
  Future<UserModel?> getUser(String userId) async {
    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      if (doc.exists) {
        return UserModel.fromDocument(doc);
      }
      return null;
    } catch (e) {
      throw Exception('Kullanıcı bilgileri alınamadı: $e');
    }
  }

  /// Kullanıcı bilgilerini stream olarak dinle
  Stream<UserModel?> getUserStream(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .snapshots()
        .map((doc) => doc.exists ? UserModel.fromDocument(doc) : null);
  }

  /// Kullanıcı profilini güncelle
  Future<void> updateUser(String userId, Map<String, dynamic> data) async {
    try {
      data['updatedAt'] = FieldValue.serverTimestamp();
      await _firestore.collection('users').doc(userId).update(data);
    } catch (e) {
      throw Exception('Profil güncellenemedi: $e');
    }
  }

  /// Kullanıcı ara (username'e göre)
  Stream<List<UserModel>> searchUsers(String query) {
    return _firestore
        .collection('users')
        .where('username', isGreaterThanOrEqualTo: query.toLowerCase())
        .where('username', isLessThanOrEqualTo: '${query.toLowerCase()}\uf8ff')
        .limit(20)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => UserModel.fromDocument(doc))
            .toList());
  }

  // ==================== POST OPERATIONS ====================

  /// Yeni post oluştur
  Future<String> createPost({
    required String userId,
    required String mediaUrl,
    required String mediaType,
    required String caption,
  }) async {
    try {
      final postRef = _firestore.collection('posts').doc();
      
      await postRef.set({
        'postId': postRef.id,
        'userId': userId,
        'imageUrl': mediaUrl,
        'mediaType': mediaType,
        'caption': caption,
        'likes': 0,
        'commentCount': 0,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Kullanıcının post sayısını artır
      await _firestore.collection('users').doc(userId).update({
        'postCount': FieldValue.increment(1),
      });

      return postRef.id;
    } catch (e) {
      throw Exception('Post oluşturulamadı: $e');
    }
  }

  /// Post'u sil
  Future<void> deletePost(String postId, String userId) async {
    try {
      await _firestore.collection('posts').doc(postId).delete();
      
      // Kullanıcının post sayısını azalt
      await _firestore.collection('users').doc(userId).update({
        'postCount': FieldValue.increment(-1),
      });

      // İlgili like'ları sil
      final likesSnapshot = await _firestore
          .collection('likes')
          .where('postId', isEqualTo: postId)
          .get();
      
      for (var doc in likesSnapshot.docs) {
        await doc.reference.delete();
      }

      // İlgili yorumları sil
      final commentsSnapshot = await _firestore
          .collection('comments')
          .where('postId', isEqualTo: postId)
          .get();
      
      for (var doc in commentsSnapshot.docs) {
        await doc.reference.delete();
      }
    } catch (e) {
      throw Exception('Post silinemedi: $e');
    }
  }

  /// Feed için post'ları getir (takip edilen kullanıcıların postları)
  Stream<List<PostModel>> getFeedPosts(String userId) {
    return _firestore
        .collection('posts')
        .orderBy('createdAt', descending: true)
        .limit(20)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => PostModel.fromDocument(doc))
            .toList());
  }

  /// Kullanıcının postlarını getir
  Stream<List<PostModel>> getUserPosts(String userId) {
    return _firestore
        .collection('posts')
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => PostModel.fromDocument(doc))
            .toList());
  }

  /// Pagination ile post yükleme
  Future<List<PostModel>> loadMorePosts({
    DocumentSnapshot? lastDocument,
    int limit = 10,
  }) async {
    try {
      Query query = _firestore
          .collection('posts')
          .orderBy('createdAt', descending: true)
          .limit(limit);

      if (lastDocument != null) {
        query = query.startAfterDocument(lastDocument);
      }

      final snapshot = await query.get();
      return snapshot.docs
          .map((doc) => PostModel.fromDocument(doc))
          .toList();
    } catch (e) {
      throw Exception('Post\'lar yüklenemedi: $e');
    }
  }

  // ==================== LIKE OPERATIONS ====================

  /// Post'u beğen
  Future<void> likePost(String postId, String userId) async {
    try {
      final likeRef = _firestore.collection('likes').doc('${userId}_$postId');
      
      await likeRef.set({
        'userId': userId,
        'postId': postId,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Post'un like sayısını artır
      await _firestore.collection('posts').doc(postId).update({
        'likes': FieldValue.increment(1),
      });
    } catch (e) {
      throw Exception('Beğeni eklenemedi: $e');
    }
  }

  /// Post beğenisini kaldır
  Future<void> unlikePost(String postId, String userId) async {
    try {
      await _firestore.collection('likes').doc('${userId}_$postId').delete();

      // Post'un like sayısını azalt
      await _firestore.collection('posts').doc(postId).update({
        'likes': FieldValue.increment(-1),
      });
    } catch (e) {
      throw Exception('Beğeni kaldırılamadı: $e');
    }
  }

  /// Kullanıcının post'u beğenip beğenmediğini kontrol et
  Stream<bool> isPostLiked(String postId, String userId) {
    return _firestore
        .collection('likes')
        .doc('${userId}_$postId')
        .snapshots()
        .map((doc) => doc.exists);
  }

  // ==================== COMMENT OPERATIONS ====================

  /// Yorum ekle
  Future<String> addComment({
    required String postId,
    required String userId,
    required String text,
  }) async {
    try {
      final commentRef = _firestore.collection('comments').doc();
      
      await commentRef.set({
        'commentId': commentRef.id,
        'postId': postId,
        'userId': userId,
        'text': text,
        'likes': 0,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Post'un yorum sayısını artır
      await _firestore.collection('posts').doc(postId).update({
        'commentCount': FieldValue.increment(1),
      });

      return commentRef.id;
    } catch (e) {
      throw Exception('Yorum eklenemedi: $e');
    }
  }

  /// Post'un yorumlarını getir
  Stream<List<Map<String, dynamic>>> getComments(String postId) {
    return _firestore
        .collection('comments')
        .where('postId', isEqualTo: postId)
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => doc.data())
            .toList());
  }

  /// Yorumu sil
  Future<void> deleteComment(String commentId, String postId) async {
    try {
      await _firestore.collection('comments').doc(commentId).delete();

      // Post'un yorum sayısını azalt
      await _firestore.collection('posts').doc(postId).update({
        'commentCount': FieldValue.increment(-1),
      });
    } catch (e) {
      throw Exception('Yorum silinemedi: $e');
    }
  }

  // ==================== FOLLOW OPERATIONS ====================

  /// Kullanıcıyı takip et
  Future<void> followUser(String followerId, String followingId) async {
    try {
      final followRef = _firestore
          .collection('follows')
          .doc('${followerId}_$followingId');
      
      await followRef.set({
        'followerId': followerId,
        'followingId': followingId,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Takip eden kullanıcının following sayısını artır
      await _firestore.collection('users').doc(followerId).update({
        'following': FieldValue.increment(1),
      });

      // Takip edilen kullanıcının follower sayısını artır
      await _firestore.collection('users').doc(followingId).update({
        'followers': FieldValue.increment(1),
      });
    } catch (e) {
      throw Exception('Takip işlemi başarısız: $e');
    }
  }

  /// Kullanıcıyı takipten çıkar
  Future<void> unfollowUser(String followerId, String followingId) async {
    try {
      await _firestore
          .collection('follows')
          .doc('${followerId}_$followingId')
          .delete();

      // Takip eden kullanıcının following sayısını azalt
      await _firestore.collection('users').doc(followerId).update({
        'following': FieldValue.increment(-1),
      });

      // Takip edilen kullanıcının follower sayısını azalt
      await _firestore.collection('users').doc(followingId).update({
        'followers': FieldValue.increment(-1),
      });
    } catch (e) {
      throw Exception('Takipten çıkma işlemi başarısız: $e');
    }
  }

  /// Kullanıcının takip edilip edilmediğini kontrol et
  Stream<bool> isFollowing(String followerId, String followingId) {
    return _firestore
        .collection('follows')
        .doc('${followerId}_$followingId')
        .snapshots()
        .map((doc) => doc.exists);
  }

  /// Takipçi listesini getir
  Stream<List<String>> getFollowers(String userId) {
    return _firestore
        .collection('follows')
        .where('followingId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => doc.data()['followerId'] as String)
            .toList());
  }

  /// Takip edilen listesini getir
  Stream<List<String>> getFollowing(String userId) {
    return _firestore
        .collection('follows')
        .where('followerId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => doc.data()['followingId'] as String)
            .toList());
  }
}
