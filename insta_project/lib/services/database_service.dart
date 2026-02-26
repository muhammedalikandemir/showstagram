import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_model.dart';
import '../models/post_model.dart';
import '../models/dm_message_model.dart';
import '../models/dm_thread_model.dart';

/// Firestore database işlemlerini yöneten servis sınıfı
class DatabaseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static const int _whereInBatchSize = 30;
  static final RegExp _mentionRegex = RegExp(r'@([a-zA-Z0-9._]{3,30})');
  static final RegExp _hashtagRegex = RegExp(r'#([a-zA-Z0-9_]{1,50})');

  String _buildDmThreadId(String userA, String userB) {
    final ids = [userA, userB]..sort();
    return '${ids.first}_${ids.last}';
  }

  Set<String> _extractMentionUsernames(String text) {
    return _mentionRegex
        .allMatches(text)
        .map((m) => (m.group(1) ?? '').trim().toLowerCase())
        .where((username) => username.isNotEmpty)
        .toSet();
  }

  List<String> _extractHashtags(String text) {
    if (text.trim().isEmpty) return const <String>[];
    return _hashtagRegex
        .allMatches(text)
        .map((m) => (m.group(1) ?? '').trim().toLowerCase())
        .where((tag) => tag.isNotEmpty)
        .toSet()
        .toList();
  }

  Future<List<String>> _resolveMentionUserIds(String text) async {
    final usernames = _extractMentionUsernames(text);
    if (usernames.isEmpty) return <String>[];

    final userIds = <String>{};
    for (final username in usernames) {
      try {
        final user = await getUserByUsername(username);
        if (user != null && user.uid.isNotEmpty) {
          userIds.add(user.uid);
        }
      } catch (_) {
        // Kullanıcı çözümleme başarısız olsa da post akışı devam etsin.
      }
    }
    return userIds.toList();
  }

  Future<void> _notifyMentions({
    required String senderId,
    required String text,
    String? postId,
    String? mentionSource,
    Set<String> excludeRecipientIds = const <String>{},
  }) async {
    final mentionedUsernames = _extractMentionUsernames(text);
    if (mentionedUsernames.isEmpty) return;

    for (final username in mentionedUsernames) {
      try {
        final user = await getUserByUsername(username);
        if (user == null) continue;
        if (user.uid == senderId) continue;
        if (excludeRecipientIds.contains(user.uid)) continue;

        await _createNotification(
          recipientId: user.uid,
          senderId: senderId,
          type: 'mention',
          postId: postId,
          commentText: text,
          mentionSource: mentionSource,
        );
      } catch (_) {
        // Mention bildirimi başarısız olsa da asıl işlem etkilenmesin.
      }
    }
  }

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

  /// Kullanıcı adından kullanıcıyı getir (tek kayıt)
  Future<UserModel?> getUserByUsername(String username) async {
    final normalized = username.trim().toLowerCase();
    if (normalized.isEmpty) return null;

    try {
      final snapshot = await _firestore
          .collection('users')
          .where('username', isEqualTo: normalized)
          .limit(1)
          .get();

      if (snapshot.docs.isEmpty) return null;
      return UserModel.fromDocument(snapshot.docs.first);
    } catch (e) {
      throw Exception('Kullanıcı alınamadı: $e');
    }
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

  /// Kullanıcının çevrim içi durumunu güncelle.
  Future<void> setUserPresence({
    required String userId,
    required bool isOnline,
  }) async {
    if (userId.isEmpty) return;
    try {
      await _firestore.collection('users').doc(userId).set({
        'isOnline': isOnline,
        'lastActiveAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {
      // Presence kritik değil; hata olursa sessizce geç.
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
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => UserModel.fromDocument(doc)).toList(),
        );
  }

  /// Kullanıcı adının müsait olup olmadığını kontrol et
  Future<bool> isUsernameAvailable(
    String username, {
    String? excludingUserId,
  }) async {
    final normalized = username.trim().toLowerCase();
    if (normalized.isEmpty) return false;

    try {
      final snapshot = await _firestore
          .collection('users')
          .where('username', isEqualTo: normalized)
          .limit(1)
          .get();

      if (snapshot.docs.isEmpty) return true;

      final existingUserId = snapshot.docs.first.id;
      return excludingUserId != null && existingUserId == excludingUserId;
    } catch (e) {
      throw Exception('Kullanıcı adı kontrol edilemedi: $e');
    }
  }

  /// ID listesine göre kullanıcıları getir
  Future<List<UserModel>> getUsersByIds(List<String> userIds) async {
    if (userIds.isEmpty) return <UserModel>[];

    try {
      final Map<String, UserModel> usersById = {};

      for (int i = 0; i < userIds.length; i += _whereInBatchSize) {
        final end = (i + _whereInBatchSize) > userIds.length
            ? userIds.length
            : (i + _whereInBatchSize);
        final batchIds = userIds.sublist(i, end);

        final snapshot = await _firestore
            .collection('users')
            .where(FieldPath.documentId, whereIn: batchIds)
            .get();

        for (final doc in snapshot.docs) {
          usersById[doc.id] = UserModel.fromDocument(doc);
        }
      }

      return userIds
          .where((id) => usersById.containsKey(id))
          .map((id) => usersById[id]!)
          .toList();
    } catch (e) {
      throw Exception('Kullanıcı listesi alınamadı: $e');
    }
  }

  // ==================== STORY OPERATIONS ====================

  /// Yeni story oluştur
  Future<String> createStory({
    required String userId,
    required String mediaUrl,
    required String mediaType, // image | video
    String caption = '',
  }) async {
    try {
      final storyRef = _firestore.collection('stories').doc();
      final now = DateTime.now();
      final expiresAt = now.add(const Duration(hours: 24));

      await storyRef.set({
        'storyId': storyRef.id,
        'userId': userId,
        'mediaUrl': mediaUrl,
        'mediaType': mediaType,
        'caption': caption,
        'viewCount': 0,
        'isHighlight': false,
        'createdAt': FieldValue.serverTimestamp(),
        'expiresAt': Timestamp.fromDate(expiresAt),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return storyRef.id;
    } catch (e) {
      throw Exception('Story oluşturulamadı: $e');
    }
  }

  Future<void> _cleanupExpiredStoriesForUser(String userId) async {
    if (userId.isEmpty) return;
    try {
      final expiredSnap = await _firestore
          .collection('stories')
          .where('userId', isEqualTo: userId)
          .where('expiresAt', isLessThanOrEqualTo: Timestamp.now())
          .get();
      if (expiredSnap.docs.isEmpty) return;

      const int batchLimit = 499;
      for (int i = 0; i < expiredSnap.docs.length; i += batchLimit) {
        final end = (i + batchLimit) > expiredSnap.docs.length
            ? expiredSnap.docs.length
            : i + batchLimit;
        final batch = _firestore.batch();
        for (final doc in expiredSnap.docs.sublist(i, end)) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    } catch (_) {
      // Cleanup başarısız olsa da story akışı çalışmaya devam etsin.
    }
  }

  /// Kullanıcının süresi dolmamış story'lerini getir (stream)
  /// Sunucu taraflı filtreleme — stories koleksiyonunda userId+expiresAt composite index gerekir
  Stream<List<Map<String, dynamic>>> getActiveStories(String userId) async* {
    final authUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (authUid == userId) {
      await _cleanupExpiredStoriesForUser(userId);
    }
    yield* _firestore
        .collection('stories')
        .where('userId', isEqualTo: userId)
        .where('expiresAt', isGreaterThan: Timestamp.now())
        .orderBy('expiresAt')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => <String, dynamic>{...doc.data(), 'id': doc.id})
              .toList(),
        );
  }

  /// Kullanıcının süresi dolmamış story'lerini bir kere getir
  /// Sunucu taraflı filtreleme — stories koleksiyonunda userId+expiresAt composite index gerekir
  Future<List<Map<String, dynamic>>> getActiveStoriesOnce(String userId) async {
    try {
      final authUid = FirebaseAuth.instance.currentUser?.uid ?? '';
      if (authUid == userId) {
        await _cleanupExpiredStoriesForUser(userId);
      }
      final snapshot = await _firestore
          .collection('stories')
          .where('userId', isEqualTo: userId)
          .where('expiresAt', isGreaterThan: Timestamp.now())
          .orderBy('expiresAt')
          .get();
      return snapshot.docs
          .map((doc) => <String, dynamic>{...doc.data(), 'id': doc.id})
          .toList();
    } catch (e) {
      throw Exception('Storyler alınamadı: $e');
    }
  }

  Future<void> deleteStory({
    required String storyId,
    required String userId,
  }) async {
    if (storyId.isEmpty || userId.isEmpty) return;
    try {
      final storyRef = _firestore.collection('stories').doc(storyId);
      final doc = await storyRef.get();
      if (!doc.exists) return;
      final ownerId = (doc.data()?['userId'] ?? '').toString();
      if (ownerId != userId) {
        throw Exception('Bu story\'yi silme yetkin yok');
      }
      await storyRef.delete();
    } catch (e) {
      throw Exception('Story silinemedi: $e');
    }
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
      final taggedUserIds = await _resolveMentionUserIds(caption);
      final hashtags = _extractHashtags(caption);

      await postRef.set({
        'postId': postRef.id,
        'userId': userId,
        'imageUrl': mediaUrl,
        'mediaType': mediaType,
        'caption': caption,
        'taggedUserIds': taggedUserIds,
        'hashtags': hashtags,
        'likes': 0,
        'commentCount': 0,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Kullanıcının post sayısını artır
      await _firestore.collection('users').doc(userId).update({
        'postCount': FieldValue.increment(1),
      });

      await _notifyMentions(
        senderId: userId,
        text: caption,
        postId: postRef.id,
        mentionSource: 'caption',
      );

      return postRef.id;
    } catch (e) {
      throw Exception('Post oluşturulamadı: $e');
    }
  }

  /// Post'u sil
  Future<void> deletePost(String postId, String userId) async {
    try {
      // Bağımlı dökümanları paralel olarak çek
      final results = await Future.wait([
        _firestore.collection('likes').where('postId', isEqualTo: postId).get(),
        _firestore
            .collection('comments')
            .where('postId', isEqualTo: postId)
            .get(),
      ]);
      final likesSnapshot = results[0];
      final commentsSnapshot = results[1];

      // WriteBatch ile toplu sil (max 499/batch — Firestore 500 limit)
      const int batchLimit = 499;
      final allRelated = [...likesSnapshot.docs, ...commentsSnapshot.docs];
      for (int i = 0; i < allRelated.length; i += batchLimit) {
        final batch = _firestore.batch();
        final end = (i + batchLimit) > allRelated.length
            ? allRelated.length
            : i + batchLimit;
        for (final doc in allRelated.sublist(i, end)) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }

      // Post sil ve kullanıcı sayacını batch ile güncelle
      final mainBatch = _firestore.batch();
      mainBatch.delete(_firestore.collection('posts').doc(postId));
      mainBatch.update(_firestore.collection('users').doc(userId), {
        'postCount': FieldValue.increment(-1),
      });
      await mainBatch.commit();
    } catch (e) {
      throw Exception('Post silinemedi: $e');
    }
  }

  /// Post açıklamasını güncelle
  Future<void> updatePostCaption({
    required String postId,
    required String userId,
    required String caption,
  }) async {
    final trimmedCaption = caption.trim();
    if (postId.isEmpty || userId.isEmpty) {
      throw Exception('Post güncelleme için gerekli bilgiler eksik');
    }

    try {
      final postRef = _firestore.collection('posts').doc(postId);
      final postDoc = await postRef.get();

      if (!postDoc.exists) {
        throw Exception('Post bulunamadı');
      }

      final postData = postDoc.data() ?? <String, dynamic>{};
      final ownerId = (postData['userId'] ?? '').toString();
      if (ownerId != userId) {
        throw Exception('Bu postu düzenleme yetkin yok');
      }

      final taggedUserIds = await _resolveMentionUserIds(trimmedCaption);
      final hashtags = _extractHashtags(trimmedCaption);

      await postRef.update({
        'caption': trimmedCaption,
        'taggedUserIds': taggedUserIds,
        'hashtags': hashtags,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await _notifyMentions(
        senderId: userId,
        text: trimmedCaption,
        postId: postId,
        mentionSource: 'caption',
      );
    } catch (e) {
      throw Exception('Post güncellenemedi: $e');
    }
  }

  /// Feed için post'ları getir (takip edilen kullanıcıların postları)
  Stream<List<PostModel>> getFeedPosts(String userId) async* {
    if (userId.isEmpty) {
      yield <PostModel>[];
      return;
    }

    await for (final followsSnapshot
        in _firestore
            .collection('follows')
            .where('followerId', isEqualTo: userId)
            .snapshots()) {
      try {
        final followedUserIds = followsSnapshot.docs
            .map((doc) => doc.data()['followingId'] as String)
            .toList();

        final feedUserIds = <String>{userId, ...followedUserIds}.toList();

        if (feedUserIds.isEmpty) {
          yield <PostModel>[];
          continue;
        }

        final List<PostModel> allPosts = <PostModel>[];
        for (int i = 0; i < feedUserIds.length; i += _whereInBatchSize) {
          final end = (i + _whereInBatchSize) > feedUserIds.length
              ? feedUserIds.length
              : (i + _whereInBatchSize);
          final batchIds = feedUserIds.sublist(i, end);

          final postsSnapshot = await _firestore
              .collection('posts')
              .where('userId', whereIn: batchIds)
              .orderBy('createdAt', descending: true)
              .limit(20)
              .get();

          allPosts.addAll(
            postsSnapshot.docs.map((doc) => PostModel.fromDocument(doc)),
          );
        }

        allPosts.sort((a, b) {
          final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bDate.compareTo(aDate);
        });

        yield allPosts.take(20).toList();
      } catch (_) {
        yield <PostModel>[];
      }
    }
  }

  /// Kullanıcının postlarını getir (sunucu taraflı sıralama)
  /// posts koleksiyonunda userId+createdAt composite index gerekir
  Stream<List<PostModel>> getUserPosts(String userId) {
    return _firestore
        .collection('posts')
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => PostModel.fromDocument(doc)).toList(),
        );
  }

  /// Kullanıcının etiketlendiği postları getir.
  Stream<List<PostModel>> getTaggedPosts(String userId) {
    if (userId.isEmpty) return Stream.value(<PostModel>[]);
    return _firestore
        .collection('posts')
        .where('taggedUserIds', arrayContains: userId)
        .snapshots()
        .map((snapshot) {
          final posts = snapshot.docs
              .map((doc) => PostModel.fromDocument(doc))
              .where((post) => post.imageUrl.isNotEmpty)
              .toList();
          posts.sort((a, b) {
            final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            return bDate.compareTo(aDate);
          });
          return posts;
        });
  }

  /// Hashtag'e göre postları getir.
  Stream<List<PostModel>> getPostsByHashtag(String hashtag) {
    final normalized = hashtag.trim().toLowerCase();
    if (normalized.isEmpty) return Stream.value(<PostModel>[]);

    return _firestore
        .collection('posts')
        .where('hashtags', arrayContains: normalized)
        .snapshots()
        .map((snapshot) {
          final posts = snapshot.docs
              .map((doc) => PostModel.fromDocument(doc))
              .where((post) => post.imageUrl.isNotEmpty)
              .toList();
          posts.sort((a, b) {
            final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            return bDate.compareTo(aDate);
          });
          return posts;
        });
  }

  /// Keşfet için postları getir (pagination destekli)
  Future<List<PostModel>> getExplorePosts({
    DocumentSnapshot? lastDocument,
    int limit = 30,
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
      return snapshot.docs.map((doc) => PostModel.fromDocument(doc)).toList();
    } catch (e) {
      throw Exception('Keşfet postları yüklenemedi: $e');
    }
  }

  /// Reels için video postlarını getir (pagination destekli)
  /// posts koleksiyonunda mediaType+createdAt composite index gerekir
  Future<List<PostModel>> getReelPosts({
    DocumentSnapshot? lastDocument,
    int limit = 10,
  }) async {
    try {
      Query query = _firestore
          .collection('posts')
          .where('mediaType', isEqualTo: 'video')
          .orderBy('createdAt', descending: true)
          .limit(limit);
      if (lastDocument != null) {
        query = query.startAfterDocument(lastDocument);
      }
      final snapshot = await query.get();
      return snapshot.docs
          .map((doc) => PostModel.fromDocument(doc))
          .where((post) => post.imageUrl.isNotEmpty)
          .toList();
    } catch (e) {
      throw Exception('Reels yüklenemedi: $e');
    }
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
      return snapshot.docs.map((doc) => PostModel.fromDocument(doc)).toList();
    } catch (e) {
      throw Exception('Post\'lar yüklenemedi: $e');
    }
  }

  /// Post ID ile tek post getir
  Future<PostModel?> getPostById(String postId) async {
    if (postId.isEmpty) return null;
    try {
      final doc = await _firestore.collection('posts').doc(postId).get();
      if (!doc.exists) return null;
      return PostModel.fromDocument(doc);
    } catch (e) {
      throw Exception('Post alınamadı: $e');
    }
  }

  // ==================== LIKE OPERATIONS ====================

  /// Post'u beğen (atomic WriteBatch + bildirim)
  Future<void> likePost(String postId, String userId) async {
    try {
      final likeRef = _firestore.collection('likes').doc('${userId}_$postId');
      final postRef = _firestore.collection('posts').doc(postId);
      final batch = _firestore.batch();
      batch.set(likeRef, {
        'userId': userId,
        'postId': postId,
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.update(postRef, {'likes': FieldValue.increment(1)});
      await batch.commit();

      // Bildirim gönder
      final postDoc = await _firestore.collection('posts').doc(postId).get();
      final postOwnerId = postDoc.data()?['userId'] as String?;
      if (postOwnerId != null) {
        await _createNotification(
          recipientId: postOwnerId,
          senderId: userId,
          type: 'like',
          postId: postId,
        );
      }
    } catch (e) {
      throw Exception('Beğeni eklenemedi: $e');
    }
  }

  /// Post beğenisini kaldır (atomic WriteBatch)
  Future<void> unlikePost(String postId, String userId) async {
    try {
      final likeRef = _firestore.collection('likes').doc('${userId}_$postId');
      final postRef = _firestore.collection('posts').doc(postId);
      final batch = _firestore.batch();
      batch.delete(likeRef);
      batch.update(postRef, {'likes': FieldValue.increment(-1)});
      await batch.commit();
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

  /// Post'un güncel beğeni sayısını dinle
  Stream<int> getPostLikeCount(String postId) {
    return _firestore.collection('posts').doc(postId).snapshots().map((doc) {
      if (!doc.exists) return 0;
      final data = doc.data() ?? <String, dynamic>{};
      return (data['likes'] ?? 0) as int;
    });
  }

  // ==================== COMMENT OPERATIONS ====================

  /// Yorum ekle (atomic WriteBatch + bildirim)
  Future<String> addComment({
    required String postId,
    required String userId,
    required String text,
  }) async {
    try {
      final commentRef = _firestore.collection('comments').doc();
      final postRef = _firestore.collection('posts').doc(postId);
      final batch = _firestore.batch();
      batch.set(commentRef, {
        'commentId': commentRef.id,
        'postId': postId,
        'userId': userId,
        'text': text,
        'likes': 0,
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.update(postRef, {'commentCount': FieldValue.increment(1)});
      await batch.commit();

      // Bildirim gönder
      final postDoc = await _firestore.collection('posts').doc(postId).get();
      final postOwnerId = postDoc.data()?['userId'] as String?;
      if (postOwnerId != null) {
        await _createNotification(
          recipientId: postOwnerId,
          senderId: userId,
          type: 'comment',
          postId: postId,
          commentText: text,
        );
      }

      await _notifyMentions(
        senderId: userId,
        text: text,
        postId: postId,
        mentionSource: 'comment',
        excludeRecipientIds: postOwnerId != null
            ? <String>{postOwnerId}
            : const <String>{},
      );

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
        .snapshots()
        .map((snapshot) {
          final comments = snapshot.docs.map((doc) => doc.data()).toList();
          comments.sort((a, b) {
            final aTs = a['createdAt'] as Timestamp?;
            final bTs = b['createdAt'] as Timestamp?;
            final aDate =
                aTs?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
            final bDate =
                bTs?.toDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
            return aDate.compareTo(bDate);
          });
          return comments;
        });
  }

  /// Yorumu sil (transaction ile negatif sayac koruması — GÖREV 4.4)
  Future<void> deleteComment(String commentId, String postId) async {
    try {
      final postRef = _firestore.collection('posts').doc(postId);
      final commentRef = _firestore.collection('comments').doc(commentId);
      await _firestore.runTransaction((transaction) async {
        final postSnap = await transaction.get(postRef);
        final currentCount = (postSnap.data()?['commentCount'] as int?) ?? 0;
        transaction.delete(commentRef);
        transaction.update(postRef, {
          'commentCount': currentCount > 0 ? FieldValue.increment(-1) : 0,
        });
      });
    } catch (e) {
      throw Exception('Yorum silinemedi: $e');
    }
  }

  // ==================== FOLLOW OPERATIONS ====================

  /// Kullanıcıyı takip et
  Future<void> followUser(String followerId, String followingId) async {
    try {
      if (followerId.isEmpty || followingId.isEmpty) {
        throw Exception('Takip işlemi için kullanıcı bilgisi eksik');
      }
      if (followerId == followingId) return;

      final followRef = _firestore
          .collection('follows')
          .doc('${followerId}_$followingId');
      final followerRef = _firestore.collection('users').doc(followerId);
      final followingRef = _firestore.collection('users').doc(followingId);

      await _firestore.runTransaction((transaction) async {
        final followSnap = await transaction.get(followRef);
        final followerSnap = await transaction.get(followerRef);
        final followingSnap = await transaction.get(followingRef);

        if (!followerSnap.exists || !followingSnap.exists) {
          throw Exception(
            'Takip işlemi başarısız: kullanıcı profili bulunamadı',
          );
        }

        // Zaten takip ediliyorsa sayaçları tekrar artırma.
        if (followSnap.exists) return;

        transaction.set(followRef, {
          'followerId': followerId,
          'followingId': followingId,
          'createdAt': FieldValue.serverTimestamp(),
        });
        transaction.update(followerRef, {'following': FieldValue.increment(1)});
        transaction.update(followingRef, {
          'followers': FieldValue.increment(1),
        });
      });

      // Bildirim gönder
      await _createNotification(
        recipientId: followingId,
        senderId: followerId,
        type: 'follow',
      );
    } catch (e) {
      throw Exception('Takip işlemi başarısız: $e');
    }
  }

  /// Kullanıcıyı takipten çıkar
  Future<void> unfollowUser(String followerId, String followingId) async {
    try {
      if (followerId.isEmpty || followingId.isEmpty) {
        throw Exception('Takipten çıkma işlemi için kullanıcı bilgisi eksik');
      }
      if (followerId == followingId) return;

      final followRef = _firestore
          .collection('follows')
          .doc('${followerId}_$followingId');
      final followerRef = _firestore.collection('users').doc(followerId);
      final followingRef = _firestore.collection('users').doc(followingId);

      await _firestore.runTransaction((transaction) async {
        final followSnap = await transaction.get(followRef);
        final followerSnap = await transaction.get(followerRef);
        final followingSnap = await transaction.get(followingRef);

        if (!followerSnap.exists || !followingSnap.exists) {
          throw Exception(
            'Takipten çıkma işlemi başarısız: kullanıcı profili bulunamadı',
          );
        }

        // Zaten takip yoksa sayaç düşürme.
        if (!followSnap.exists) return;

        transaction.delete(followRef);
        transaction.update(followerRef, {
          'following': FieldValue.increment(-1),
        });
        transaction.update(followingRef, {
          'followers': FieldValue.increment(-1),
        });
      });

      // Bildirim gönder
      await _createNotification(
        recipientId: followingId,
        senderId: followerId,
        type: 'unfollow',
      );
    } catch (e) {
      throw Exception('Takipten çıkma işlemi başarısız: $e');
    }
  }

  // _syncFollowCounters admin araç: sadece manuel düzetme için kullanın
  Future<void> _syncFollowCounters(String userId) async {
    if (userId.isEmpty) return;

    final followersSnapshot = await _firestore
        .collection('follows')
        .where('followingId', isEqualTo: userId)
        .get();
    final followingSnapshot = await _firestore
        .collection('follows')
        .where('followerId', isEqualTo: userId)
        .get();

    await _firestore.collection('users').doc(userId).set({
      'followers': followersSnapshot.size,
      'following': followingSnapshot.size,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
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
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => doc.data()['followerId'] as String)
              .toList(),
        );
  }

  /// Kullanıcının takipçi sayısını getir
  Stream<int> getFollowersCount(String userId) {
    return _firestore
        .collection('follows')
        .where('followingId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) => snapshot.size);
  }

  /// Takip edilen listesini getir
  Stream<List<String>> getFollowing(String userId) {
    return _firestore
        .collection('follows')
        .where('followerId', isEqualTo: userId)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => doc.data()['followingId'] as String)
              .toList(),
        );
  }

  /// Kullanıcının takip edilen sayısını getir
  Stream<int> getFollowingCount(String userId) {
    return _firestore
        .collection('follows')
        .where('followerId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) => snapshot.size);
  }

  /// "Tanıyor olabileceğin kişiler" önerilerini getir.
  /// Mantık: Kullanıcının takip ettiklerinin takip ettiği kişiler (2. derece bağlantı).
  Future<List<UserModel>> getPeopleYouMayKnow(
    String userId, {
    int limit = 10,
  }) async {
    if (userId.isEmpty || limit <= 0) return <UserModel>[];

    try {
      final directFollowingSnapshot = await _firestore
          .collection('follows')
          .where('followerId', isEqualTo: userId)
          .get();

      final directFollowingIds = directFollowingSnapshot.docs
          .map((doc) => (doc.data()['followingId'] ?? '').toString())
          .where((id) => id.isNotEmpty && id != userId)
          .toSet();

      if (directFollowingIds.isEmpty) {
        return <UserModel>[];
      }

      final Map<String, int> candidateScores = <String, int>{};
      final directList = directFollowingIds.toList();

      for (int i = 0; i < directList.length; i += _whereInBatchSize) {
        final end = (i + _whereInBatchSize) > directList.length
            ? directList.length
            : (i + _whereInBatchSize);
        final batch = directList.sublist(i, end);

        final secondDegreeSnapshot = await _firestore
            .collection('follows')
            .where('followerId', whereIn: batch)
            .get();

        for (final doc in secondDegreeSnapshot.docs) {
          final candidateId = (doc.data()['followingId'] ?? '').toString();
          if (candidateId.isEmpty) continue;
          if (candidateId == userId) continue;
          if (directFollowingIds.contains(candidateId)) continue;

          candidateScores[candidateId] =
              (candidateScores[candidateId] ?? 0) + 1;
        }
      }

      if (candidateScores.isEmpty) {
        return <UserModel>[];
      }

      final sortedCandidateIds = candidateScores.keys.toList()
        ..sort((a, b) {
          final scoreDiff =
              (candidateScores[b] ?? 0).compareTo(candidateScores[a] ?? 0);
          if (scoreDiff != 0) return scoreDiff;
          return a.compareTo(b);
        });

      final fetchIds = sortedCandidateIds.take(limit * 2).toList();
      final users = await getUsersByIds(fetchIds);
      final userById = <String, UserModel>{for (final u in users) u.uid: u};

      final ordered = <UserModel>[];
      for (final id in sortedCandidateIds) {
        final user = userById[id];
        if (user == null) continue;
        ordered.add(user);
        if (ordered.length >= limit) break;
      }
      return ordered;
    } catch (e) {
      throw Exception('Önerilen kişiler alınamadı: $e');
    }
  }

  // ==================== SAVE OPERATIONS ====================

  /// Post'u kaydet
  Future<void> savePost(String postId, String userId) async {
    try {
      await _firestore.collection('saves').doc('${userId}_$postId').set({
        'userId': userId,
        'postId': postId,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Post kaydedilemedi: $e');
    }
  }

  /// Kaydedilen post'u kaldır
  Future<void> unsavePost(String postId, String userId) async {
    try {
      await _firestore.collection('saves').doc('${userId}_$postId').delete();
    } catch (e) {
      throw Exception('Kayıt kaldırılamadı: $e');
    }
  }

  /// Post'un kaydedilip kaydedilmediğini kontrol et (stream)
  Stream<bool> isPostSaved(String postId, String userId) {
    return _firestore
        .collection('saves')
        .doc('${userId}_$postId')
        .snapshots()
        .map((doc) => doc.exists);
  }

  /// Kullanıcının kaydettiği postları getir
  Future<List<PostModel>> getSavedPosts(String userId) async {
    try {
      final savesSnapshot = await _firestore
          .collection('saves')
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .get();

      if (savesSnapshot.docs.isEmpty) return <PostModel>[];

      final postIds = savesSnapshot.docs
          .map((doc) => doc.data()['postId'] as String)
          .toList();

      final List<PostModel> posts = [];
      for (int i = 0; i < postIds.length; i += _whereInBatchSize) {
        final end = (i + _whereInBatchSize) > postIds.length
            ? postIds.length
            : i + _whereInBatchSize;
        final batch = postIds.sublist(i, end);
        final snapshot = await _firestore
            .collection('posts')
            .where(FieldPath.documentId, whereIn: batch)
            .get();
        posts.addAll(snapshot.docs.map((d) => PostModel.fromDocument(d)));
      }

      return posts;
    } catch (e) {
      throw Exception('Kaydedilen postlar alınamadı: $e');
    }
  }

  // ==================== LIKED POSTS LOOKUP ====================

  /// Kullanıcının beğendiği postları getir
  Future<List<PostModel>> getLikedPosts(String userId) async {
    try {
      final likesSnapshot = await _firestore
          .collection('likes')
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .get();

      if (likesSnapshot.docs.isEmpty) return <PostModel>[];

      final postIds = likesSnapshot.docs
          .map((doc) => doc.data()['postId'] as String)
          .toList();

      final List<PostModel> posts = [];
      for (int i = 0; i < postIds.length; i += _whereInBatchSize) {
        final end = (i + _whereInBatchSize) > postIds.length
            ? postIds.length
            : i + _whereInBatchSize;
        final batch = postIds.sublist(i, end);
        final snapshot = await _firestore
            .collection('posts')
            .where(FieldPath.documentId, whereIn: batch)
            .get();
        posts.addAll(snapshot.docs.map((d) => PostModel.fromDocument(d)));
      }

      return posts;
    } catch (e) {
      throw Exception('Beğenilen postlar alınamadı: $e');
    }
  }

  // ==================== COMMENTED POSTS LOOKUP ====================

  /// Kullanıcının yorum attığı postları getir
  Future<List<PostModel>> getCommentedPosts(String userId) async {
    try {
      final commentsSnapshot = await _firestore
          .collection('comments')
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .get();

      if (commentsSnapshot.docs.isEmpty) return <PostModel>[];

      // Tekrar eden postId'leri kaldır, sırayı koru
      final seen = <String>{};
      final postIds = <String>[];
      for (final doc in commentsSnapshot.docs) {
        final pid = doc.data()['postId'] as String;
        if (seen.add(pid)) postIds.add(pid);
      }

      final List<PostModel> posts = [];
      for (int i = 0; i < postIds.length; i += _whereInBatchSize) {
        final end = (i + _whereInBatchSize) > postIds.length
            ? postIds.length
            : i + _whereInBatchSize;
        final batch = postIds.sublist(i, end);
        final snapshot = await _firestore
            .collection('posts')
            .where(FieldPath.documentId, whereIn: batch)
            .get();
        posts.addAll(snapshot.docs.map((d) => PostModel.fromDocument(d)));
      }

      return posts;
    } catch (e) {
      throw Exception('Yorum atılan postlar alınamadı: $e');
    }
  }

  // ==================== BLOCK OPERATIONS ====================

  /// Kullanıcıyı engelle (takip ilişkilerini de kaldırır)
  Future<void> blockUser(String currentUserId, String targetUserId) async {
    try {
      final batch = _firestore.batch();

      // 1. Block kaydı oluştur
      batch.set(
        _firestore.collection('blocks').doc('${currentUserId}_$targetUserId'),
        {
          'blockerId': currentUserId,
          'blockedId': targetUserId,
          'createdAt': FieldValue.serverTimestamp(),
        },
      );

      // 2. currentUser → targetUser takibini kaldır
      batch.delete(
        _firestore.collection('follows').doc('${currentUserId}_$targetUserId'),
      );

      // 3. targetUser → currentUser takibini kaldır
      batch.delete(
        _firestore.collection('follows').doc('${targetUserId}_$currentUserId'),
      );

      await batch.commit();

      // 4. Takip sayıçlarını senkronize et
      await _syncFollowCounters(currentUserId);
      await _syncFollowCounters(targetUserId);
    } catch (e) {
      throw Exception('Kullanıcı engellenemedi: $e');
    }
  }

  /// Kullanıcı engelini kaldır
  Future<void> unblockUser(String currentUserId, String targetUserId) async {
    try {
      await _firestore
          .collection('blocks')
          .doc('${currentUserId}_$targetUserId')
          .delete();
    } catch (e) {
      throw Exception('Engel kaldırılamadı: $e');
    }
  }

  /// Kullanıcının engellenip engellenmediğini kontrol et (stream)
  Stream<bool> isUserBlocked(String currentUserId, String targetUserId) {
    return _firestore
        .collection('blocks')
        .doc('${currentUserId}_$targetUserId')
        .snapshots()
        .map((doc) => doc.exists);
  }

  /// Engellenen kullanıcıları getir
  Future<List<UserModel>> getBlockedUsers(String userId) async {
    try {
      final blocksSnapshot = await _firestore
          .collection('blocks')
          .where('blockerId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .get();

      if (blocksSnapshot.docs.isEmpty) return <UserModel>[];

      final blockedIds = blocksSnapshot.docs
          .map((doc) => doc.data()['blockedId'] as String)
          .toList();

      return getUsersByIds(blockedIds);
    } catch (e) {
      throw Exception('Engellenen kullanıcılar alınamadı: $e');
    }
  }

  // ==================== DM OPERATIONS ====================

  Future<String> getOrCreateDmThread({
    required String currentUserId,
    required String otherUserId,
  }) async {
    if (currentUserId.isEmpty || otherUserId.isEmpty) {
      throw Exception('DM başlatmak için kullanıcı bilgisi eksik');
    }
    if (currentUserId == otherUserId) {
      throw Exception('Kendinle DM başlatamazsın');
    }

    try {
      final threadId = _buildDmThreadId(currentUserId, otherUserId);
      final threadRef = _firestore.collection('dm_threads').doc(threadId);
      await threadRef.set({
        'participants': [currentUserId, otherUserId],
        'lastMessage': '',
        'lastSenderId': '',
        'lastMessageAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      return threadId;
    } catch (e) {
      throw Exception('DM başlatılamadı: $e');
    }
  }

  Stream<List<DmThreadModel>> getDmThreads(String currentUserId) {
    if (currentUserId.isEmpty) return Stream.value(<DmThreadModel>[]);

    return _firestore
        .collection('dm_threads')
        .where('participants', arrayContains: currentUserId)
        .orderBy('lastMessageAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => DmThreadModel.fromDocument(doc))
              .toList(),
        );
  }

  Stream<List<DmMessageModel>> getDmMessages(String threadId) {
    if (threadId.isEmpty) return Stream.value(<DmMessageModel>[]);

    return _firestore
        .collection('dm_threads')
        .doc(threadId)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => DmMessageModel.fromDocument(doc))
              .toList(),
        );
  }

  Future<void> sendDmMessage({
    required String threadId,
    required String senderId,
    required String text,
  }) async {
    final trimmedText = text.trim();
    if (threadId.isEmpty || senderId.isEmpty || trimmedText.isEmpty) return;

    try {
      final threadRef = _firestore.collection('dm_threads').doc(threadId);
      final messageRef = threadRef.collection('messages').doc();

      final threadDoc = await threadRef.get();
      if (!threadDoc.exists) {
        throw Exception('DM thread bulunamadı');
      }

      final data = threadDoc.data() ?? <String, dynamic>{};
      final participantsRaw =
          data['participants'] as List<dynamic>? ?? <dynamic>[];
      final participants = participantsRaw.map((e) => e.toString()).toList();
      final otherUserId = participants.firstWhere(
        (id) => id != senderId,
        orElse: () => '',
      );

      final batch = _firestore.batch();

      batch.set(messageRef, {
        'senderId': senderId,
        'text': trimmedText,
        'type': 'text',
        'createdAt': FieldValue.serverTimestamp(),
        'readBy': [senderId],
      });

      batch.set(threadRef, {
        'lastMessage': trimmedText,
        'lastSenderId': senderId,
        'lastMessageAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (otherUserId.isNotEmpty) {
        batch.set(threadRef, {
          'unreadCount': {otherUserId: FieldValue.increment(1)},
        }, SetOptions(merge: true));
      }

      await batch.commit();
    } catch (e) {
      throw Exception('Mesaj gönderilemedi: $e');
    }
  }

  Future<void> markDmAsRead({
    required String threadId,
    required String currentUserId,
  }) async {
    if (threadId.isEmpty || currentUserId.isEmpty) return;

    try {
      final threadRef = _firestore.collection('dm_threads').doc(threadId);
      await threadRef.set({
        'unreadCount': {currentUserId: 0},
      }, SetOptions(merge: true));
    } catch (e) {
      throw Exception('Okundu bilgisi güncellenemedi: $e');
    }
  }

  // ==================== NOTIFICATION OPERATIONS ====================

  /// Bildirim oluştur (private — likePost, followUser, addComment içinden çağrılır)
  Future<void> _createNotification({
    required String recipientId,
    required String senderId,
    required String type,
    String? postId,
    String? commentText,
    String? mentionSource,
  }) async {
    // Kendi aksiyonlarına bildirim gönderme
    if (recipientId == senderId || recipientId.isEmpty || senderId.isEmpty) {
      return;
    }
    try {
      await _firestore.collection('notifications').add({
        'recipientId': recipientId,
        'senderId': senderId,
        'type': type,
        'postId': postId,
        'commentText': commentText,
        'mentionSource': mentionSource,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Bildirim gönderilemese de asıl işlem etkilenmesin
    }
  }

  /// Bildirimleri stream olarak al
  /// notifications koleksiyonunda recipientId+createdAt composite index gerekir
  Stream<List<Map<String, dynamic>>> getNotifications(String userId) {
    if (userId.isEmpty) return Stream.value(<Map<String, dynamic>>[]);
    return _firestore
        .collection('notifications')
        .where('recipientId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map(
          (s) => s.docs
              .map((d) => <String, dynamic>{...d.data(), 'id': d.id})
              .toList(),
        );
  }

  /// Bildirimi okundu olarak işaretle
  Future<void> markNotificationRead(String notificationId) async {
    if (notificationId.isEmpty) return;
    try {
      await _firestore.collection('notifications').doc(notificationId).update({
        'isRead': true,
      });
    } catch (e) {
      throw Exception('Bildirim güncellenemedi: $e');
    }
  }

  /// Bildirimi sil
  Future<void> deleteNotification(String notificationId) async {
    if (notificationId.isEmpty) return;
    try {
      await _firestore.collection('notifications').doc(notificationId).delete();
    } catch (e) {
      throw Exception('Bildirim silinemedi: $e');
    }
  }

  /// Tüm bildirimleri okundu yap
  Future<void> markAllNotificationsRead(String userId) async {
    if (userId.isEmpty) return;
    try {
      final snap = await _firestore
          .collection('notifications')
          .where('recipientId', isEqualTo: userId)
          .where('isRead', isEqualTo: false)
          .get();
      const int batchLimit = 499;
      for (int i = 0; i < snap.docs.length; i += batchLimit) {
        final end = (i + batchLimit) > snap.docs.length
            ? snap.docs.length
            : i + batchLimit;
        final batch = _firestore.batch();
        for (final doc in snap.docs.sublist(i, end)) {
          batch.update(doc.reference, {'isRead': true});
        }
        await batch.commit();
      }
    } catch (e) {
      throw Exception('Bildirimler güncellenemedi: $e');
    }
  }

  /// Kullanıcının okunmamış bildirim sayısını stream olarak döndürür.
  Stream<int> getUnreadNotificationCount(String userId) {
    if (userId.isEmpty) return Stream.value(0);
    return _firestore
        .collection('notifications')
        .where('recipientId', isEqualTo: userId)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((snap) => snap.docs.length);
  }

  // ==================== FEED HELPERS ====================

  /// Feed için takip edilen kullanıcı ID'lerini stream olarak al
  Stream<List<String>> getFollowedUserIds(String userId) {
    if (userId.isEmpty) return Stream.value(<String>[]);
    return _firestore
        .collection('follows')
        .where('followerId', isEqualTo: userId)
        .snapshots()
        .map(
          (s) => s.docs.map((d) => d.data()['followingId'] as String).toList(),
        );
  }

  /// Feed postlarını Future olarak çek (stream değil — maliyet düşürür)
  Future<List<PostModel>> fetchFeedPosts(
    List<String> userIds, {
    int limit = 20,
  }) async {
    if (userIds.isEmpty) return <PostModel>[];
    final feedUserIds = <String>{...userIds}.toList();
    final allPosts = <PostModel>[];
    for (int i = 0; i < feedUserIds.length; i += _whereInBatchSize) {
      final end = (i + _whereInBatchSize) > feedUserIds.length
          ? feedUserIds.length
          : i + _whereInBatchSize;
      final snap = await _firestore
          .collection('posts')
          .where('userId', whereIn: feedUserIds.sublist(i, end))
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get();
      allPosts.addAll(snap.docs.map((d) => PostModel.fromDocument(d)));
    }
    allPosts.sort((a, b) {
      final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bDate.compareTo(aDate);
    });
    return allPosts.take(limit).toList();
  }

  // ==================== ACCOUNT DELETION ====================

  /// Kullanıcının tüm Firestore verilerini siler (Auth silme öncesinde çağırılır)
  Future<void> deleteUserData(String userId) async {
    if (userId.isEmpty) throw Exception('Kullanıcı ID eksik');

    const int batchLimit = 499;
    try {
      // 1. Postları ve bağımlılarını sil (deletePost zaten likes/comments'i temizler)
      final postsSnap = await _firestore
          .collection('posts')
          .where('userId', isEqualTo: userId)
          .get();
      for (final doc in postsSnap.docs) {
        await deletePost(doc.id, userId);
      }

      // 2. Başkalarının postlarına yapılan beğenileri sil
      final likesSnap = await _firestore
          .collection('likes')
          .where('userId', isEqualTo: userId)
          .get();

      // 3. Başkalarının postlarına yapılan yorumları sil
      final commentsSnap = await _firestore
          .collection('comments')
          .where('userId', isEqualTo: userId)
          .get();

      // 4. Kayıtları sil
      final savesSnap = await _firestore
          .collection('saves')
          .where('userId', isEqualTo: userId)
          .get();

      // 5. Engellemeleri sil
      final blocksSnap = await _firestore
          .collection('blocks')
          .where('blockerId', isEqualTo: userId)
          .get();

      // 6. Takip verilerini sil
      final followingSnap = await _firestore
          .collection('follows')
          .where('followerId', isEqualTo: userId)
          .get();
      final followersSnap = await _firestore
          .collection('follows')
          .where('followingId', isEqualTo: userId)
          .get();

      // 7. Bildirimleri sil (gönderilen ve alınan)
      final notifsSentSnap = await _firestore
          .collection('notifications')
          .where('senderId', isEqualTo: userId)
          .get();
      final notifsReceivedSnap = await _firestore
          .collection('notifications')
          .where('recipientId', isEqualTo: userId)
          .get();

      final allDocs = [
        ...likesSnap.docs,
        ...commentsSnap.docs,
        ...savesSnap.docs,
        ...blocksSnap.docs,
        ...followingSnap.docs,
        ...followersSnap.docs,
        ...notifsSentSnap.docs,
        ...notifsReceivedSnap.docs,
      ];

      for (int i = 0; i < allDocs.length; i += batchLimit) {
        final end = (i + batchLimit) > allDocs.length
            ? allDocs.length
            : i + batchLimit;
        final deleteBatch = _firestore.batch();
        for (final doc in allDocs.sublist(i, end)) {
          deleteBatch.delete(doc.reference);
        }
        await deleteBatch.commit();
      }

      // 8. DM thread'lerini temizle
      final dmThreadsSnap = await _firestore
          .collection('dm_threads')
          .where('participants', arrayContains: userId)
          .get();

      for (final threadDoc in dmThreadsSnap.docs) {
        final messagesSnap = await threadDoc.reference
            .collection('messages')
            .get();
        for (int i = 0; i < messagesSnap.docs.length; i += batchLimit) {
          final end = (i + batchLimit) > messagesSnap.docs.length
              ? messagesSnap.docs.length
              : i + batchLimit;
          final msgBatch = _firestore.batch();
          for (final msg in messagesSnap.docs.sublist(i, end)) {
            msgBatch.delete(msg.reference);
          }
          await msgBatch.commit();
        }
        await threadDoc.reference.delete();
      }

      // 9. Kullanıcı dokümanını sil
      await _firestore.collection('users').doc(userId).delete();
    } catch (e) {
      throw Exception('Hesap verileri silinemedi: $e');
    }
  }

  // ==================== DM UNREAD COUNT ====================

  /// Kullanıcının tüm DM thread'lerindeki toplam okunmamış mesaj sayısını
  /// stream olarak döndürür. dm_threads belgelerinde `unreadCount` alanı
  /// `{userId: int}` şeklinde bir Map olarak saklanmalıdır.
  Stream<int> getUnreadDmCount(String userId) {
    if (userId.isEmpty) return Stream.value(0);
    return _firestore
        .collection('dm_threads')
        .where('participants', arrayContains: userId)
        .snapshots()
        .map((snap) {
          int total = 0;
          for (final doc in snap.docs) {
            final data = doc.data();
            final unreadMap = data['unreadCount'];
            if (unreadMap is Map) {
              final val = unreadMap[userId];
              if (val is int) total += val;
            }
          }
          return total;
        });
  }
}
