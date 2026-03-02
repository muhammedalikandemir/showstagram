import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import '../core/constants/input_limits.dart';
import '../models/user_model.dart';
import '../models/post_model.dart';
import '../models/dm_message_model.dart';
import '../models/dm_thread_model.dart';
import 'storage_service.dart';

class ReelPostsPage {
  const ReelPostsPage({
    required this.posts,
    required this.lastDocument,
    required this.hasMore,
  });

  final List<PostModel> posts;
  final DocumentSnapshot? lastDocument;
  final bool hasMore;
}

class ExplorePostsPage {
  const ExplorePostsPage({
    required this.posts,
    required this.lastDocument,
    required this.hasMore,
  });

  final List<PostModel> posts;
  final DocumentSnapshot? lastDocument;
  final bool hasMore;
}

/// Firestore database işlemlerini yöneten servis sınıfı
class DatabaseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final StorageService _storageService = StorageService();
  static final Map<String, UserModel> _userCache = <String, UserModel>{};

  static const int _whereInBatchSize = 30;
  static const int _maxPostCaptionLength = InputLimits.postCaptionMax;
  static final RegExp _mentionRegex = RegExp(
    '@([a-zA-Z0-9._]{${InputLimits.usernameMin},${InputLimits.usernameMax}})',
  );
  static final RegExp _hashtagRegex = RegExp(
    '#([a-zA-Z0-9_]{1,${InputLimits.hashtagMax}})',
  );

  Future<Set<String>> _getBlockedUserIdsOnce(String userId) async {
    if (userId.isEmpty) return <String>{};
    try {
      final blockedByMeFuture = _firestore
          .collection('blocks')
          .where('blockerId', isEqualTo: userId)
          .get();
      final blockedMeFuture = _firestore
          .collection('blocks')
          .where('blockedId', isEqualTo: userId)
          .get();

      final results = await Future.wait([blockedByMeFuture, blockedMeFuture]);
      final blockedByMe = results[0];
      final blockedMe = results[1];

      final ids = <String>{};
      for (final doc in blockedByMe.docs) {
        final blockedId = (doc.data()['blockedId'] ?? '').toString();
        if (blockedId.isNotEmpty) ids.add(blockedId);
      }
      for (final doc in blockedMe.docs) {
        final blockerId = (doc.data()['blockerId'] ?? '').toString();
        if (blockerId.isNotEmpty) ids.add(blockerId);
      }
      return ids;
    } catch (_) {
      return <String>{};
    }
  }

  Future<bool> _isBlockedBetween(String userA, String userB) async {
    if (userA.isEmpty || userB.isEmpty || userA == userB) return false;
    try {
      final direct = await _firestore
          .collection('blocks')
          .doc('${userA}_$userB')
          .get();
      if (direct.exists) return true;

      final reverse = await _firestore
          .collection('blocks')
          .doc('${userB}_$userA')
          .get();
      return reverse.exists;
    } catch (_) {
      return false;
    }
  }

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

  Future<bool> _isAdminOrDeveloper(String userId) async {
    if (userId.trim().isEmpty) return false;
    try {
      final userDoc = await _firestore.collection('users').doc(userId).get();
      if (!userDoc.exists) return false;
      final role = (userDoc.data()?['role'] ?? '').toString().toLowerCase();
      return role == 'admin' || role == 'developer';
    } catch (_) {
      return false;
    }
  }

  // ==================== USER OPERATIONS ====================

  /// Kullanıcı bilgilerini getir
  Future<UserModel?> getUser(String userId) async {
    try {
      final cached = _userCache[userId];
      if (cached != null) return cached;
      final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
      if (currentUserId.isNotEmpty &&
          currentUserId != userId &&
          await _isBlockedBetween(currentUserId, userId)) {
        return null;
      }
      final doc = await _firestore.collection('users').doc(userId).get();
      if (doc.exists) {
        final user = UserModel.fromDocument(doc);
        _userCache[user.uid] = user;
        return user;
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
      final user = UserModel.fromDocument(snapshot.docs.first);
      _userCache[user.uid] = user;
      final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
      if (currentUserId.isNotEmpty &&
          currentUserId != user.uid &&
          await _isBlockedBetween(currentUserId, user.uid)) {
        return null;
      }
      return user;
    } catch (e) {
      throw Exception('Kullanıcı alınamadı: $e');
    }
  }

  /// Kullanıcı profilini güncelle
  Future<void> updateUser(String userId, Map<String, dynamic> data) async {
    try {
      final usernameChanged = data.containsKey('username');
      final photoChanged = data.containsKey('photoUrl');
      data['updatedAt'] = FieldValue.serverTimestamp();
      await _firestore.collection('users').doc(userId).update(data);
      _userCache.remove(userId);
      if (usernameChanged || photoChanged) {
        await _syncUserIdentityInPosts(
          userId: userId,
          username: (data['username'] ?? '').toString().trim(),
          photoUrl: (data['photoUrl'] ?? '').toString().trim(),
          updateUsername: usernameChanged,
          updatePhotoUrl: photoChanged,
        );
      }
    } catch (e) {
      throw Exception('Profil güncellenemedi: $e');
    }
  }

  Future<void> _syncUserIdentityInPosts({
    required String userId,
    required String username,
    required String photoUrl,
    required bool updateUsername,
    required bool updatePhotoUrl,
  }) async {
    if (userId.isEmpty || (!updateUsername && !updatePhotoUrl)) return;

    try {
      final snapshot = await _firestore
          .collection('posts')
          .where('userId', isEqualTo: userId)
          .get();
      if (snapshot.docs.isEmpty) return;

      final updatePayload = <String, dynamic>{
        if (updateUsername) 'authorUsername': username,
        if (updatePhotoUrl) 'authorPhotoUrl': photoUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      const batchLimit = 400;
      for (int i = 0; i < snapshot.docs.length; i += batchLimit) {
        final end = (i + batchLimit) > snapshot.docs.length
            ? snapshot.docs.length
            : (i + batchLimit);
        final chunk = snapshot.docs.sublist(i, end);
        final batch = _firestore.batch();
        for (final doc in chunk) {
          batch.update(doc.reference, updatePayload);
        }
        await batch.commit();
      }
    } catch (e) {
      debugPrint('Post author snapshot sync failed for $userId: $e');
    }
  }

  Future<void> completeUserOnboarding({
    required String userId,
    required List<String> interests,
  }) async {
    if (userId.isEmpty) return;
    final normalizedInterests = interests
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
    try {
      await _firestore.collection('users').doc(userId).set({
        'onboardingInterests': normalizedInterests,
        'onboardingCompletedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      throw Exception('Onboarding kaydedilemedi: $e');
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
        .asyncMap((snapshot) async {
          final users = snapshot.docs
              .map((doc) => UserModel.fromDocument(doc))
              .toList();
          final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
          if (currentUserId.isEmpty) return users;
          final blockedIds = await _getBlockedUserIdsOnce(currentUserId);
          return users
              .where(
                (user) =>
                    user.uid == currentUserId || !blockedIds.contains(user.uid),
              )
              .toList();
        });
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
      final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
      final blockedIds = currentUserId.isEmpty
          ? <String>{}
          : await _getBlockedUserIdsOnce(currentUserId);

      final Map<String, UserModel> usersById = {};
      final missingIds = <String>[];
      for (final id in userIds) {
        final cached = _userCache[id];
        if (cached != null) {
          usersById[id] = cached;
        } else {
          missingIds.add(id);
        }
      }

      for (int i = 0; i < missingIds.length; i += _whereInBatchSize) {
        final end = (i + _whereInBatchSize) > missingIds.length
            ? missingIds.length
            : (i + _whereInBatchSize);
        final batchIds = missingIds.sublist(i, end);

        final snapshot = await _firestore
            .collection('users')
            .where(FieldPath.documentId, whereIn: batchIds)
            .get();

        for (final doc in snapshot.docs) {
          final user = UserModel.fromDocument(doc);
          usersById[doc.id] = user;
          _userCache[user.uid] = user;
        }
      }

      return userIds
          .where(
            (id) =>
                usersById.containsKey(id) &&
                (currentUserId.isEmpty ||
                    id == currentUserId ||
                    !blockedIds.contains(id)),
          )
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
    String? postId,
    required String userId,
    required String mediaUrl,
    required String mediaType,
    required String caption,
    String thumbnailUrl = '',
    String imageFullUrl = '',
    String imageThumbUrl = '',
    int videoWidth = 0,
    int videoHeight = 0,
  }) async {
    try {
      final trimmedCaption = caption.trim();
      if (trimmedCaption.length > _maxPostCaptionLength) {
        throw Exception(
          'Açıklama en fazla $_maxPostCaptionLength karakter olabilir',
        );
      }
      final normalizedMediaType = mediaType.trim().toLowerCase();
      final postRef = (postId != null && postId.trim().isNotEmpty)
          ? _firestore.collection('posts').doc(postId.trim())
          : _firestore.collection('posts').doc();
      final taggedUserIds = await _resolveMentionUserIds(trimmedCaption);
      final hashtags = _extractHashtags(trimmedCaption);
      final owner = await getUser(userId);
      final ownerUsername = owner?.username ?? '';
      final ownerPhotoUrl = owner?.photoUrl ?? '';
      final effectiveThumbnailUrl = thumbnailUrl.trim();
      final effectiveImageFullUrl = imageFullUrl.trim();
      final effectiveImageThumbUrl = imageThumbUrl.trim();
      final isVideo = normalizedMediaType == 'video';

      await postRef.set({
        'postId': postRef.id,
        'userId': userId,
        'imageUrl': mediaUrl,
        'imageFullUrl': isVideo ? '' : effectiveImageFullUrl,
        'imageThumbUrl': isVideo ? '' : effectiveImageThumbUrl,
        'mediaType': normalizedMediaType,
        'videoWidth': isVideo ? (videoWidth > 0 ? videoWidth : 0) : 0,
        'videoHeight': isVideo ? (videoHeight > 0 ? videoHeight : 0) : 0,
        'thumbnailUrl': effectiveThumbnailUrl,
        'posterUrl': isVideo ? '' : effectiveThumbnailUrl,
        'processingStatus': isVideo ? 'processing' : 'ready',
        'playback': {
          'type': isVideo ? 'none' : 'mp4',
          'url': isVideo ? '' : mediaUrl,
        },
        'variants': <String, String>{},
        'authorUsername': ownerUsername,
        'authorPhotoUrl': ownerPhotoUrl,
        'caption': trimmedCaption,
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
        text: trimmedCaption,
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
      final postRef = _firestore.collection('posts').doc(postId);
      final postDoc = await postRef.get();
      if (!postDoc.exists) {
        throw Exception('Post bulunamadı');
      }
      final postData = postDoc.data() ?? <String, dynamic>{};
      final ownerId = (postData['userId'] ?? '').toString();
      if (ownerId != userId) {
        final canModerate = await _isAdminOrDeveloper(userId);
        if (!canModerate) {
          throw Exception('Bu postu silme yetkin yok');
        }
      }
      final mediaUrl = (postData['imageUrl'] ?? '').toString().trim();
      final thumbnailUrl = (postData['thumbnailUrl'] ?? '').toString().trim();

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
      mainBatch.delete(postRef);
      mainBatch.update(_firestore.collection('users').doc(ownerId), {
        'postCount': FieldValue.increment(-1),
      });
      await mainBatch.commit();

      // Storage cleanup best-effort: URL'den tekil dosya sil.
      if (mediaUrl.isNotEmpty) {
        try {
          await _storageService.deleteFileByUrl(mediaUrl);
        } catch (_) {
          // Firestore silme başarılıysa storage hatası akışı bozmasın.
        }
      }
      if (thumbnailUrl.isNotEmpty && thumbnailUrl != mediaUrl) {
        try {
          await _storageService.deleteFileByUrl(thumbnailUrl);
        } catch (_) {
          // Best-effort cleanup.
        }
      }
    } catch (e) {
      throw Exception('Post silinemedi: $e');
    }
  }

  /// Eski video postlarda eksik thumbnail alanını doldurur (kalıcı backfill).
  /// Sadece giriş yapan kullanıcının kendi postları için çalıştırılmalıdır.
  Future<Map<String, int>> backfillMissingVideoThumbnailsForUser({
    required String userId,
    int maxPosts = 200,
  }) async {
    if (userId.isEmpty) {
      return {
        'scanned': 0,
        'updated': 0,
        'failed': 0,
      };
    }

    if (kIsWeb) {
      throw Exception(
        'Video thumbnail backfill webde desteklenmiyor. Android/iOS üzerinde çalıştırın.',
      );
    }

    int scanned = 0;
    int updated = 0;
    int failed = 0;

    final snapshot = await _firestore
        .collection('posts')
        .where('userId', isEqualTo: userId)
        .where('mediaType', isEqualTo: 'video')
        .limit(maxPosts)
        .get();

    for (final doc in snapshot.docs) {
      scanned++;
      final data = doc.data();
      final videoUrl = (data['imageUrl'] ?? '').toString().trim();
      final currentThumb = (data['thumbnailUrl'] ?? '').toString().trim();

      if (videoUrl.isEmpty || currentThumb.isNotEmpty) {
        continue;
      }

      try {
        final bytes = await VideoThumbnail.thumbnailData(
          video: videoUrl,
          imageFormat: ImageFormat.JPEG,
          maxWidth: 480,
          quality: 65,
          timeMs: 0,
        ).timeout(const Duration(seconds: 12));

        if (bytes == null || bytes.isEmpty) {
          failed++;
          continue;
        }

        final uploadedThumbUrl = await _storageService.uploadPostThumbnailBytes(
          bytes: bytes,
          userId: userId,
          postId: doc.id,
        );

        await doc.reference.update({
          'thumbnailUrl': uploadedThumbUrl,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        updated++;
      } catch (_) {
        failed++;
      }
    }

    return {
      'scanned': scanned,
      'updated': updated,
      'failed': failed,
    };
  }

  /// Post açıklamasını güncelle
  Future<void> updatePostCaption({
    required String postId,
    required String userId,
    required String caption,
  }) async {
    final trimmedCaption = caption.trim();
    if (trimmedCaption.length > _maxPostCaptionLength) {
      throw Exception(
        'Açıklama en fazla $_maxPostCaptionLength karakter olabilir',
      );
    }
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
        final canModerate = await _isAdminOrDeveloper(userId);
        if (!canModerate) {
          throw Exception('Bu postu düzenleme yetkin yok');
        }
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
        final user = await getUser(userId);
        final blockedIds = await _getBlockedUserIdsOnce(userId);
        final followedUserIds = followsSnapshot.docs
            .map((doc) => doc.data()['followingId'] as String)
            .where((id) => !blockedIds.contains(id))
            .toList();

        final feedUserIds = <String>{userId, ...followedUserIds}.toList();

        if (feedUserIds.isEmpty) {
          yield <PostModel>[];
          continue;
        }

        final List<PostModel> allPosts = <PostModel>[];
        final batchCount =
            (feedUserIds.length / _whereInBatchSize).ceil().clamp(1, 9999);
        final perBatchLimit =
            (24 / batchCount).ceil().clamp(4, 12);
        for (int i = 0; i < feedUserIds.length; i += _whereInBatchSize) {
          final end = (i + _whereInBatchSize) > feedUserIds.length
              ? feedUserIds.length
              : (i + _whereInBatchSize);
          final batchIds = feedUserIds.sublist(i, end);

          final postsSnapshot = await _firestore
              .collection('posts')
              .where('userId', whereIn: batchIds)
              .orderBy('createdAt', descending: true)
              .limit(perBatchLimit)
              .get();

          allPosts.addAll(
            postsSnapshot.docs
                .map((doc) => PostModel.fromDocument(doc))
                .where((post) => !blockedIds.contains(post.userId)),
          );
        }

        allPosts.sort((a, b) {
          final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bDate.compareTo(aDate);
        });
        final isFirstDayUser =
            user?.createdAt != null &&
            DateTime.now().difference(user!.createdAt!).inHours < 24;
        final onboardingInterests = user?.onboardingInterests ?? const <String>[];

        if (isFirstDayUser) {
          final mixed = await _buildColdStartFeed(
            userId: userId,
            followPosts: allPosts,
            onboardingInterests: onboardingInterests,
            limit: 20,
          );
          yield mixed;
        } else {
          final ranked = await rankPostsForUser(
            userId: userId,
            posts: allPosts,
            followingIds: followedUserIds.toSet(),
            limit: 20,
          );
          yield ranked;
        }
      } catch (_) {
        yield <PostModel>[];
      }
    }
  }

  /// Kullanıcının postlarını getir (sunucu taraflı sıralama)
  /// posts koleksiyonunda userId+createdAt composite index gerekir
  Stream<List<PostModel>> getUserPosts(String userId) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    return _firestore
        .collection('posts')
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .asyncMap((snapshot) async {
          if (currentUserId.isNotEmpty &&
              currentUserId != userId &&
              await _isBlockedBetween(currentUserId, userId)) {
            return <PostModel>[];
          }
          return snapshot.docs.map((doc) => PostModel.fromDocument(doc)).toList();
        });
  }

  /// Kullanıcının etiketlendiği postları getir.
  Stream<List<PostModel>> getTaggedPosts(String userId) {
    if (userId.isEmpty) return Stream.value(<PostModel>[]);
    return _firestore
        .collection('posts')
        .where('taggedUserIds', arrayContains: userId)
        .snapshots()
        .asyncMap((snapshot) async {
          final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
          final blockedIds = currentUserId.isEmpty
              ? <String>{}
              : await _getBlockedUserIdsOnce(currentUserId);
          final posts = snapshot.docs
              .map((doc) => PostModel.fromDocument(doc))
              .where(
                (post) =>
                    post.imageUrl.isNotEmpty &&
                    (currentUserId.isEmpty ||
                        post.userId == currentUserId ||
                        !blockedIds.contains(post.userId)),
              )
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
        .asyncMap((snapshot) async {
          final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
          final blockedIds = currentUserId.isEmpty
              ? <String>{}
              : await _getBlockedUserIdsOnce(currentUserId);
          final posts = snapshot.docs
              .map((doc) => PostModel.fromDocument(doc))
              .where(
                (post) =>
                    post.imageUrl.isNotEmpty &&
                    (currentUserId.isEmpty ||
                        post.userId == currentUserId ||
                        !blockedIds.contains(post.userId)),
              )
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
    final page = await getExplorePostsPage(
      lastDocument: lastDocument,
      limit: limit,
    );
    return page.posts;
  }

  Future<ExplorePostsPage> getExplorePostsPage({
    DocumentSnapshot? lastDocument,
    int limit = 30,
  }) async {
    try {
      final effectiveLimit = limit <= 0 ? 30 : limit;
      // Explore icin daha genis havuz cekip kullaniciya gore sirala.
      final candidateLimit = lastDocument == null
          ? math.max(effectiveLimit * 3, 60)
          : effectiveLimit;

      Query query = _firestore
          .collection('posts')
          .orderBy('createdAt', descending: true)
          .limit(candidateLimit);
      if (lastDocument != null) {
        query = query.startAfterDocument(lastDocument);
      }
      final snapshot = await query.get();
      final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
      final blockedIds = currentUserId.isEmpty
          ? <String>{}
          : await _getBlockedUserIdsOnce(currentUserId);

      final posts = snapshot.docs
          .map((doc) => PostModel.fromDocument(doc))
          .where(
            (post) =>
                currentUserId.isEmpty ||
                post.userId == currentUserId ||
                !blockedIds.contains(post.userId),
          )
          .toList();

      if (currentUserId.isEmpty) {
        return ExplorePostsPage(
          posts: posts.take(effectiveLimit).toList(),
          lastDocument: snapshot.docs.isNotEmpty ? snapshot.docs.last : null,
          hasMore: snapshot.docs.length >= candidateLimit,
        );
      }

      final ranked = await rankPostsForUser(
        userId: currentUserId,
        posts: posts,
        limit: effectiveLimit,
      );

      return ExplorePostsPage(
        posts: ranked,
        lastDocument: snapshot.docs.isNotEmpty ? snapshot.docs.last : null,
        hasMore: snapshot.docs.length >= candidateLimit,
      );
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
    final page = await getReelPostsPage(
      lastDocument: lastDocument,
      limit: limit,
    );
    return page.posts;
  }

  /// Reels için sayfali sonuc (posts + cursor + hasMore)
  Future<ReelPostsPage> getReelPostsPage({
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
      final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
      final blockedIds = currentUserId.isEmpty
          ? <String>{}
          : await _getBlockedUserIdsOnce(currentUserId);
      final posts = snapshot.docs
          .map((doc) => PostModel.fromDocument(doc))
          .where(
            (post) =>
                post.imageUrl.isNotEmpty &&
                post.isReadyForPlayback &&
                (currentUserId.isEmpty ||
                    post.userId == currentUserId ||
                    !blockedIds.contains(post.userId)),
          )
          .toList();
      final hasMore = snapshot.docs.length >= limit;
      final newCursor = snapshot.docs.isNotEmpty ? snapshot.docs.last : null;
      return ReelPostsPage(
        posts: posts,
        lastDocument: newCursor,
        hasMore: hasMore,
      );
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
      final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
      final blockedIds = currentUserId.isEmpty
          ? <String>{}
          : await _getBlockedUserIdsOnce(currentUserId);
      return snapshot.docs
          .map((doc) => PostModel.fromDocument(doc))
          .where(
            (post) =>
                currentUserId.isEmpty ||
                post.userId == currentUserId ||
                !blockedIds.contains(post.userId),
          )
          .toList();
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
      final post = PostModel.fromDocument(doc);
      final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
      if (currentUserId.isNotEmpty &&
          currentUserId != post.userId &&
          await _isBlockedBetween(currentUserId, post.userId)) {
        return null;
      }
      return post;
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
    if (postId.trim().isEmpty || userId.trim().isEmpty) {
      throw Exception('Yorum için gerekli bilgiler eksik');
    }
    final trimmedText = text.trim();
    if (trimmedText.isEmpty) {
      throw Exception('Yorum metni boş olamaz');
    }
    if (trimmedText.length > InputLimits.commentMax) {
      throw Exception(
        'Yorum en fazla ${InputLimits.commentMax} karakter olabilir',
      );
    }

    try {
      final commentRef = _firestore.collection('comments').doc();
      final postRef = _firestore.collection('posts').doc(postId);

      // Kritik adım: Yorumu mutlaka kaydet.
      await commentRef.set({
        'commentId': commentRef.id,
        'postId': postId,
        'userId': userId,
        'text': trimmedText,
        'likes': 0,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Sayaç güncelleme best-effort: başarısız olsa da yorum gönderimi başarısız sayılmaz.
      try {
        await postRef.update({
          'commentCount': FieldValue.increment(1),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } catch (_) {}

      // Bildirim ve mentionlar da best-effort.
      try {
        final postSnap = await postRef.get();
        if (postSnap.exists) {
          final postData = postSnap.data() ?? <String, dynamic>{};
          final postOwnerId = (postData['userId'] ?? '').toString().trim();
          if (postOwnerId.isNotEmpty && postOwnerId != userId) {
            await _createNotification(
              recipientId: postOwnerId,
              senderId: userId,
              type: 'comment',
              postId: postId,
              commentText: trimmedText,
            );
          }

          await _notifyMentions(
            senderId: userId,
            text: trimmedText,
            postId: postId,
            mentionSource: 'comment',
            excludeRecipientIds: {
              if (postOwnerId.isNotEmpty) postOwnerId,
            },
          );
        }
      } catch (_) {}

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
      if (await _isBlockedBetween(followerId, followingId)) {
        throw Exception('Bu kullanıcı ile etkileşim engellendi');
      }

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
  Future<void> unfollowUser(
    String followerId,
    String followingId, {
    bool notify = true,
  }) async {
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

      if (notify) {
        // Bildirim gönder
        await _createNotification(
          recipientId: followingId,
          senderId: followerId,
          type: 'unfollow',
        );
      }
    } catch (e) {
      throw Exception('Takipten çıkma işlemi başarısız: $e');
    }
  }

  /// Bir takipçiyi takipçi listesinden çıkar (remove follower).
  Future<void> removeFollower(String ownerUserId, String followerUserId) async {
    try {
      if (ownerUserId.isEmpty || followerUserId.isEmpty) {
        throw Exception('Takipçi çıkarma için kullanıcı bilgisi eksik');
      }
      if (ownerUserId == followerUserId) return;
      await unfollowUser(
        followerUserId,
        ownerUserId,
        notify: false,
      );
    } catch (e) {
      throw Exception('Takipçi çıkarılamadı: $e');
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
        .asyncMap((snapshot) async {
          final ids = snapshot.docs
              .map((doc) => doc.data()['followerId'] as String)
              .toList();
          final blockedIds = await _getBlockedUserIdsOnce(userId);
          return ids.where((id) => !blockedIds.contains(id)).toList();
        });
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
        .asyncMap((snapshot) async {
          final ids = snapshot.docs
              .map((doc) => doc.data()['followingId'] as String)
              .toList();
          final blockedIds = await _getBlockedUserIdsOnce(userId);
          return ids.where((id) => !blockedIds.contains(id)).toList();
        });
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
      final blockedIds = await _getBlockedUserIdsOnce(userId);
      final directFollowingSnapshot = await _firestore
          .collection('follows')
          .where('followerId', isEqualTo: userId)
          .get();

      final directFollowingIds = directFollowingSnapshot.docs
          .map((doc) => (doc.data()['followingId'] ?? '').toString())
          .where(
            (id) => id.isNotEmpty && id != userId && !blockedIds.contains(id),
          )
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
          if (blockedIds.contains(candidateId)) continue;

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
          .where((id) => id.isNotEmpty)
          .toList();
      final blockedUsers = <UserModel>[];
      for (final blockedId in blockedIds) {
        final userDoc = await _firestore.collection('users').doc(blockedId).get();
        if (!userDoc.exists) continue;
        blockedUsers.add(UserModel.fromDocument(userDoc));
      }
      return blockedUsers;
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
    if (await _isBlockedBetween(currentUserId, otherUserId)) {
      throw Exception('Bu kullanıcıyla mesajlaşamazsın');
    }

    try {
      final threadId = _buildDmThreadId(currentUserId, otherUserId);
      final threadRef = _firestore.collection('dm_threads').doc(threadId);
      await threadRef.set({
        'participants': [currentUserId, otherUserId],
        'lastMessage': '',
        'lastSenderId': '',
        'deletedFor': {
          currentUserId: false,
          otherUserId: false,
        },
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
        .asyncMap((snapshot) async {
          final blockedIds = await _getBlockedUserIdsOnce(currentUserId);
          final threadModels = snapshot.docs
              .map((doc) => DmThreadModel.fromDocument(doc))
              .where((thread) {
                if (thread.isDeletedFor(currentUserId)) return false;
                final otherId = thread.otherParticipant(currentUserId);
                return otherId.isNotEmpty && !blockedIds.contains(otherId);
              })
              .toList();
          if (threadModels.isEmpty) return <DmThreadModel>[];

          final otherIds = threadModels
              .map((t) => t.otherParticipant(currentUserId))
              .where((id) => id.isNotEmpty)
              .toSet()
              .toList();
          final existingIds = <String>{};
          for (int i = 0; i < otherIds.length; i += _whereInBatchSize) {
            final end = (i + _whereInBatchSize) > otherIds.length
                ? otherIds.length
                : i + _whereInBatchSize;
            final batchIds = otherIds.sublist(i, end);
            final usersSnap = await _firestore
                .collection('users')
                .where(FieldPath.documentId, whereIn: batchIds)
                .get();
            existingIds.addAll(usersSnap.docs.map((d) => d.id));
          }
          return threadModels
              .where((t) => existingIds.contains(t.otherParticipant(currentUserId)))
              .toList();
        });
  }

  Stream<List<DmMessageModel>> getDmMessages(String threadId) {
    if (threadId.isEmpty) return Stream.value(<DmMessageModel>[]);
    return _firestore
        .collection('dm_threads')
        .doc(threadId)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .asyncMap((snapshot) async {
          final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
          DateTime? clearedAtForCurrentUser;
          if (currentUserId.isNotEmpty) {
            final threadDoc =
                await _firestore.collection('dm_threads').doc(threadId).get();
            final data = threadDoc.data() ?? <String, dynamic>{};
            final participantsRaw =
                data['participants'] as List<dynamic>? ?? <dynamic>[];
            final participants = participantsRaw.map((e) => e.toString()).toList();
            final otherUserId = participants.firstWhere(
              (id) => id != currentUserId,
              orElse: () => '',
            );
            if (otherUserId.isNotEmpty &&
                await _isBlockedBetween(currentUserId, otherUserId)) {
              return <DmMessageModel>[];
            }

            final clearedAtRaw =
                data['clearedAt'] as Map<String, dynamic>? ?? <String, dynamic>{};
            final clearedAtTs = clearedAtRaw[currentUserId] as Timestamp?;
            clearedAtForCurrentUser = clearedAtTs?.toDate();
          }

          final messages = snapshot.docs
              .map((doc) => DmMessageModel.fromDocument(doc))
              .toList();
          if (clearedAtForCurrentUser == null) {
            return messages;
          }
          return messages.where((message) {
            if (message.createdAt == null) return true;
            return message.createdAt!.isAfter(clearedAtForCurrentUser!);
          }).toList();
        });
  }

  Future<void> sendDmMessage({
    required String threadId,
    required String senderId,
    required String text,
  }) async {
    final trimmedText = text.trim();
    if (threadId.isEmpty || senderId.isEmpty || trimmedText.isEmpty) return;
    if (trimmedText.length > InputLimits.dmMessageMax) {
      throw Exception(
        'Mesaj en fazla ${InputLimits.dmMessageMax} karakter olabilir',
      );
    }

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
      if (otherUserId.isNotEmpty &&
          await _isBlockedBetween(senderId, otherUserId)) {
        throw Exception('Bu kullanıcıyla mesajlaşamazsın');
      }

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
        'deletedFor': {
          senderId: false,
          if (otherUserId.isNotEmpty) otherUserId: false,
        },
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

  Future<void> sendDmProfileMessage({
    required String threadId,
    required String senderId,
    required String profileUserId,
    required String profileUsername,
    String? profilePhotoUrl,
  }) async {
    if (threadId.isEmpty ||
        senderId.isEmpty ||
        profileUserId.isEmpty ||
        profileUsername.trim().isEmpty) {
      return;
    }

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
      if (otherUserId.isNotEmpty &&
          await _isBlockedBetween(senderId, otherUserId)) {
        throw Exception('Bu kullanıcıyla mesajlaşamazsın');
      }

      final batch = _firestore.batch();
      final normalizedPhotoUrl = (profilePhotoUrl ?? '').trim();

      batch.set(messageRef, {
        'senderId': senderId,
        'text': '$profileUsername profili paylaşıldı',
        'type': 'profile',
        'sharedProfileUserId': profileUserId,
        'sharedProfileUsername': profileUsername.trim(),
        'sharedProfilePhotoUrl': normalizedPhotoUrl,
        'createdAt': FieldValue.serverTimestamp(),
        'readBy': [senderId],
      });

      batch.set(threadRef, {
        'lastMessage': 'Profil paylaşıldı',
        'lastSenderId': senderId,
        'deletedFor': {
          senderId: false,
          if (otherUserId.isNotEmpty) otherUserId: false,
        },
        'lastMessageAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (otherUserId.isNotEmpty) {
        batch.set(threadRef, {
          'unreadCount': {otherUserId: FieldValue.increment(1)},
        }, SetOptions(merge: true));
      }

      await batch.commit();
    } catch (e) {
      throw Exception('Profil mesajı gönderilemedi: $e');
    }
  }

  Future<void> sendDmPostMessage({
    required String threadId,
    required String senderId,
    required String postId,
    required String postOwnerId,
    required String postOwnerUsername,
    required String mediaType,
    required String mediaUrl,
    String? thumbnailUrl,
    String? caption,
  }) async {
    if (threadId.isEmpty ||
        senderId.isEmpty ||
        postId.isEmpty ||
        postOwnerId.isEmpty ||
        postOwnerUsername.trim().isEmpty ||
        mediaType.trim().isEmpty ||
        mediaUrl.trim().isEmpty) {
      return;
    }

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
      if (otherUserId.isNotEmpty &&
          await _isBlockedBetween(senderId, otherUserId)) {
        throw Exception('Bu kullanıcıyla mesajlaşamazsın');
      }

      final normalizedThumb = (thumbnailUrl ?? '').trim();
      final normalizedCaption = (caption ?? '').trim();
      final normalizedMediaType = mediaType.trim().toLowerCase();
      final batch = _firestore.batch();

      batch.set(messageRef, {
        'senderId': senderId,
        'text': 'Post paylaşıldı',
        'type': 'post',
        'sharedPostId': postId,
        'sharedPostOwnerId': postOwnerId,
        'sharedPostOwnerUsername': postOwnerUsername.trim(),
        'sharedPostMediaType': normalizedMediaType,
        'sharedPostMediaUrl': mediaUrl.trim(),
        'sharedPostThumbnailUrl': normalizedThumb,
        'sharedPostCaption': normalizedCaption,
        'createdAt': FieldValue.serverTimestamp(),
        'readBy': [senderId],
      });

      batch.set(threadRef, {
        'lastMessage': normalizedMediaType == 'video'
            ? 'Video paylaşıldı'
            : 'Post paylaşıldı',
        'lastSenderId': senderId,
        'deletedFor': {
          senderId: false,
          if (otherUserId.isNotEmpty) otherUserId: false,
        },
        'lastMessageAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (otherUserId.isNotEmpty) {
        batch.set(threadRef, {
          'unreadCount': {otherUserId: FieldValue.increment(1)},
        }, SetOptions(merge: true));
      }

      await batch.commit();
    } catch (e) {
      throw Exception('Post mesajı gönderilemedi: $e');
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

  Future<void> deleteDmThreadForUser({
    required String threadId,
    required String currentUserId,
  }) async {
    if (threadId.isEmpty || currentUserId.isEmpty) return;

    try {
      final threadRef = _firestore.collection('dm_threads').doc(threadId);
      final threadDoc = await threadRef.get();
      if (!threadDoc.exists) return;

      final data = threadDoc.data() ?? <String, dynamic>{};
      final participantsRaw =
          data['participants'] as List<dynamic>? ?? <dynamic>[];
      final participants = participantsRaw.map((e) => e.toString()).toList();
      if (!participants.contains(currentUserId)) return;

      final deletedForRaw =
          data['deletedFor'] as Map<String, dynamic>? ?? <String, dynamic>{};
      final deletedFor = deletedForRaw.map(
        (key, value) => MapEntry(key, value == true),
      );
      deletedFor[currentUserId] = true;

      final everyoneDeleted = participants.isNotEmpty &&
          participants.every((participantId) => deletedFor[participantId] == true);

      if (everyoneDeleted) {
        final messagesSnap = await threadRef.collection('messages').get();
        const int batchLimit = 499;
        for (int i = 0; i < messagesSnap.docs.length; i += batchLimit) {
          final end = (i + batchLimit) > messagesSnap.docs.length
              ? messagesSnap.docs.length
              : i + batchLimit;
          final batch = _firestore.batch();
          for (final doc in messagesSnap.docs.sublist(i, end)) {
            batch.delete(doc.reference);
          }
          await batch.commit();
        }
        await threadRef.delete();
        return;
      }

      await threadRef.set({
        'deletedFor': deletedFor.map((key, value) => MapEntry(key, value)),
        'clearedAt': {
          currentUserId: FieldValue.serverTimestamp(),
        },
        'unreadCount': {currentUserId: 0},
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      throw Exception('Sohbet silinemedi: $e');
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

  Future<Set<String>> _getFollowingIdsOnce(String userId) async {
    if (userId.isEmpty) return <String>{};
    final snapshot = await _firestore
        .collection('follows')
        .where('followerId', isEqualTo: userId)
        .get();
    return snapshot.docs
        .map((doc) => (doc.data()['followingId'] ?? '').toString())
        .where((id) => id.isNotEmpty)
        .toSet();
  }

  Future<void> trackPostBehaviorSignal({
    required String userId,
    required String postId,
    required String signalType, // open | watch | skip | hide
    int watchMilliseconds = 0,
  }) async {
    if (userId.isEmpty || postId.isEmpty) return;
    if (signalType != 'open' &&
        signalType != 'watch' &&
        signalType != 'skip' &&
        signalType != 'hide') {
      return;
    }

    try {
      final docRef = _firestore
          .collection('user_post_signals')
          .doc('${userId}_$postId');

      final updates = <String, dynamic>{
        'userId': userId,
        'postId': postId,
        'lastSignalType': signalType,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (signalType == 'open') {
        updates['openCount'] = FieldValue.increment(1);
      }
      if (signalType == 'watch') {
        updates['watchMsTotal'] = FieldValue.increment(
          watchMilliseconds > 0 ? watchMilliseconds : 0,
        );
      }
      if (signalType == 'skip') {
        updates['skipCount'] = FieldValue.increment(1);
      }
      if (signalType == 'hide') {
        updates['isHidden'] = true;
      }

      await docRef.set(updates, SetOptions(merge: true));
    } catch (_) {
      // Davranış sinyali kritik değil; hata olursa sessizce geç.
    }
  }

  Future<void> trackFeedEvent({
    required String userId,
    required String eventType, // impression | open_post | open_reel | open_profile
    String? postId,
    String? targetUserId,
    String source = 'home_feed',
    Map<String, dynamic> metadata = const <String, dynamic>{},
  }) async {
    if (userId.isEmpty || eventType.trim().isEmpty) return;
    try {
      await _firestore.collection('user_feed_events').add({
        'userId': userId,
        'eventType': eventType,
        'postId': postId,
        'targetUserId': targetUserId,
        'source': source,
        'metadata': metadata,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Ölçüm kritik değil.
    }
  }

  Future<Set<String>> _getHiddenPostIds(String userId) async {
    if (userId.isEmpty) return <String>{};
    try {
      final snapshot = await _firestore
          .collection('user_post_signals')
          .where('userId', isEqualTo: userId)
          .limit(200)
          .get();
      return snapshot.docs
          .where((doc) => doc.data()['isHidden'] == true)
          .map((doc) => (doc.data()['postId'] ?? '').toString())
          .where((id) => id.isNotEmpty)
          .toSet();
    } catch (_) {
      return <String>{};
    }
  }

  Future<double> _getVideoAffinity(String userId) async {
    if (userId.isEmpty) return 0.5;
    try {
      final signalsSnapshot = await _firestore
          .collection('user_post_signals')
          .where('userId', isEqualTo: userId)
          .limit(120)
          .get();
      if (signalsSnapshot.docs.isEmpty) return 0.5;

      final signalByPostId = <String, Map<String, dynamic>>{};
      for (final doc in signalsSnapshot.docs) {
        final data = doc.data();
        final postId = (data['postId'] ?? '').toString();
        if (postId.isEmpty) continue;
        signalByPostId[postId] = data;
      }
      if (signalByPostId.isEmpty) return 0.5;

      final postIds = signalByPostId.keys.toList();
      final videoPostIds = <String>[];
      for (int i = 0; i < postIds.length; i += _whereInBatchSize) {
        final end = (i + _whereInBatchSize) > postIds.length
            ? postIds.length
            : (i + _whereInBatchSize);
        final batch = postIds.sublist(i, end);
        final postsSnapshot = await _firestore
            .collection('posts')
            .where(FieldPath.documentId, whereIn: batch)
            .get();
        for (final doc in postsSnapshot.docs) {
          final post = PostModel.fromDocument(doc);
          if (post.mediaType == 'video') {
            videoPostIds.add(post.postId);
          }
        }
      }

      if (videoPostIds.isEmpty) return 0.5;

      double score = 0;
      for (final postId in videoPostIds) {
        final data = signalByPostId[postId] ?? const <String, dynamic>{};
        final watchMs = (data['watchMsTotal'] as num?)?.toDouble() ?? 0;
        final skipCount = (data['skipCount'] as num?)?.toDouble() ?? 0;
        final openCount = (data['openCount'] as num?)?.toDouble() ?? 0;
        final hiddenPenalty = data['isHidden'] == true ? 2.0 : 0.0;

        score += (watchMs / 3000.0) + (openCount * 0.2) - (skipCount * 0.8) - hiddenPenalty;
      }

      final normalized = ((score / videoPostIds.length) + 1.5) / 3.0;
      return normalized.clamp(0.0, 1.0);
    } catch (_) {
      return 0.5;
    }
  }

  /// Kullanıcının etkileşimlerinden ilgi hashtag setini üretir.
  Future<Set<String>> getUserInterestHashtags(
    String userId, {
    int interactionLimit = 40,
    int maxTags = 20,
  }) async {
    if (userId.isEmpty) return <String>{};

    try {
      final Map<String, double> postWeights = <String, double>{};

      final likesSnapshot = await _firestore
          .collection('likes')
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .limit(interactionLimit)
          .get();
      for (final doc in likesSnapshot.docs) {
        final postId = (doc.data()['postId'] ?? '').toString();
        if (postId.isEmpty) continue;
        postWeights[postId] = math.max(postWeights[postId] ?? 0, 1.5);
      }

      final savesSnapshot = await _firestore
          .collection('saves')
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .limit(interactionLimit)
          .get();
      for (final doc in savesSnapshot.docs) {
        final postId = (doc.data()['postId'] ?? '').toString();
        if (postId.isEmpty) continue;
        postWeights[postId] = math.max(postWeights[postId] ?? 0, 2.0);
      }

      final commentsSnapshot = await _firestore
          .collection('comments')
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .limit(interactionLimit)
          .get();
      for (final doc in commentsSnapshot.docs) {
        final postId = (doc.data()['postId'] ?? '').toString();
        if (postId.isEmpty) continue;
        postWeights[postId] = math.max(postWeights[postId] ?? 0, 2.5);
      }

      final behaviorSnapshot = await _firestore
          .collection('user_post_signals')
          .where('userId', isEqualTo: userId)
          .limit(interactionLimit * 2)
          .get();

      for (final doc in behaviorSnapshot.docs) {
        final data = doc.data();
        final postId = (data['postId'] ?? '').toString();
        if (postId.isEmpty) continue;

        final isHidden = data['isHidden'] == true;
        if (isHidden) {
          postWeights[postId] = 0;
          continue;
        }

        final watchMs = (data['watchMsTotal'] as num?)?.toDouble() ?? 0;
        final skipCount = (data['skipCount'] as num?)?.toDouble() ?? 0;
        final openCount = (data['openCount'] as num?)?.toDouble() ?? 0;

        final watchWeight = math.min(3.0, watchMs / 5000.0);
        final skipPenalty = math.min(2.0, skipCount * 0.7);
        final openWeight = math.min(2.0, openCount * 0.4);
        final total = math.max(0.0, watchWeight + openWeight - skipPenalty);

        if (total > (postWeights[postId] ?? 0)) {
          postWeights[postId] = total;
        }
      }

      final Map<String, double> tagScores = <String, double>{};

      final interactedPostIds = postWeights.keys.toList();
      for (int i = 0; i < interactedPostIds.length; i += _whereInBatchSize) {
        final end = (i + _whereInBatchSize) > interactedPostIds.length
            ? interactedPostIds.length
            : (i + _whereInBatchSize);
        final batch = interactedPostIds.sublist(i, end);

        final postsSnapshot = await _firestore
            .collection('posts')
            .where(FieldPath.documentId, whereIn: batch)
            .get();

        for (final doc in postsSnapshot.docs) {
          final post = PostModel.fromDocument(doc);
          final weight = postWeights[post.postId] ?? 1.0;
          for (final tag in post.hashtags) {
            final normalized = tag.trim().toLowerCase();
            if (normalized.isEmpty) continue;
            tagScores[normalized] = (tagScores[normalized] ?? 0) + weight;
          }
        }
      }

      final ownPostsSnapshot = await _firestore
          .collection('posts')
          .where('userId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .limit(20)
          .get();

      for (final doc in ownPostsSnapshot.docs) {
        final post = PostModel.fromDocument(doc);
        for (final tag in post.hashtags) {
          final normalized = tag.trim().toLowerCase();
          if (normalized.isEmpty) continue;
          tagScores[normalized] = (tagScores[normalized] ?? 0) + 1.0;
        }
      }

      if (tagScores.isEmpty) return <String>{};
      final sortedTags = tagScores.keys.toList()
        ..sort((a, b) => (tagScores[b] ?? 0).compareTo(tagScores[a] ?? 0));
      return sortedTags.take(maxTags).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  double _scorePostForUser({
    required PostModel post,
    required DateTime now,
    required Set<String> followingIds,
    required Set<String> interestHashtags,
    required double videoAffinity,
  }) {
    final createdAt = post.createdAt ?? now;
    final ageHours = now.difference(createdAt).inHours.toDouble();
    final freshness = math.max(0.0, 1.0 - (ageHours / 72.0));

    final engagement = (math.log(post.likes + 1) * 8.0) +
        (math.log(post.commentCount + 1) * 12.0);
    final socialBoost = followingIds.contains(post.userId) ? 6.0 : 0.0;

    final postTags = post.hashtags.map((e) => e.toLowerCase()).toSet();
    final tagMatches = postTags.intersection(interestHashtags).length;
    final hashtagBoost = math.min(12.0, tagMatches * 4.0);
    final mediaBoost = post.mediaType == 'video'
        ? (videoAffinity * 8.0)
        : ((1.0 - videoAffinity) * 4.0);

    final tieBreaker = (post.postId.hashCode.abs() % 97) / 1000.0;
    return (freshness * 40.0) +
        engagement +
        socialBoost +
        hashtagBoost +
        mediaBoost +
        tieBreaker;
  }

  Future<List<PostModel>> _fetchRecentTrendingPosts({
    required int limit,
  }) async {
    try {
      final snapshot = await _firestore
          .collection('posts')
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get();
      final posts = snapshot.docs.map((d) => PostModel.fromDocument(d)).toList();
      posts.sort((a, b) {
        final aEng = a.likes + (a.commentCount * 2);
        final bEng = b.likes + (b.commentCount * 2);
        if (aEng != bEng) return bEng.compareTo(aEng);
        final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bDate.compareTo(aDate);
      });
      return posts;
    } catch (_) {
      return <PostModel>[];
    }
  }

  Future<List<PostModel>> _fetchOnboardingInterestPosts({
    required List<String> onboardingInterests,
    required int limit,
  }) async {
    final tags = onboardingInterests
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty)
        .toSet()
        .take(10)
        .toList();
    if (tags.isEmpty) return <PostModel>[];

    try {
      final snapshot = await _firestore
          .collection('posts')
          .where('hashtags', arrayContainsAny: tags)
          .limit(limit)
          .get();
      final posts = snapshot.docs.map((d) => PostModel.fromDocument(d)).toList();
      posts.sort((a, b) {
        final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bDate.compareTo(aDate);
      });
      return posts;
    } catch (_) {
      return <PostModel>[];
    }
  }

  Future<List<PostModel>> _buildColdStartFeed({
    required String userId,
    required List<PostModel> followPosts,
    required List<String> onboardingInterests,
    int limit = 20,
  }) async {
    final interestPool = await _fetchOnboardingInterestPosts(
      onboardingInterests: onboardingInterests,
      limit: 80,
    );
    final trendingPool = await _fetchRecentTrendingPosts(limit: 80);

    final interestTarget = math.max(1, (limit * 0.7).round());
    final trendTarget = math.max(1, limit - interestTarget);

    final result = <PostModel>[];
    final seen = <String>{};

    void addFrom(List<PostModel> source, int count) {
      for (final post in source) {
        if (seen.contains(post.postId)) continue;
        seen.add(post.postId);
        result.add(post);
        if (result.length >= count) break;
      }
    }

    addFrom(interestPool, interestTarget);
    final afterInterestCount = result.length;
    addFrom(trendingPool, afterInterestCount + trendTarget);
    addFrom(followPosts, limit);

    if (result.length < limit) {
      addFrom([...interestPool, ...trendingPool, ...followPosts], limit);
    }

    final ranked = await rankPostsForUser(
      userId: userId,
      posts: result,
      limit: limit,
      seedHashtags: onboardingInterests.toSet(),
    );
    return ranked.take(limit).toList();
  }

  Future<List<PostModel>> rankPostsForUser({
    required String userId,
    required List<PostModel> posts,
    Set<String>? followingIds,
    int? limit,
    Set<String>? seedHashtags,
  }) async {
    if (posts.isEmpty) return <PostModel>[];

    final hiddenPostIds = await _getHiddenPostIds(userId);
    final filteredPosts = posts
        .where((post) => !hiddenPostIds.contains(post.postId))
        .toList();
    if (filteredPosts.isEmpty) return <PostModel>[];

    final followSet = followingIds ?? await _getFollowingIdsOnce(userId);
    final interestTags = {
      ...await getUserInterestHashtags(userId),
      ...(seedHashtags ?? const <String>{}),
    };
    final videoAffinity = await _getVideoAffinity(userId);
    final now = DateTime.now();

    final scored = filteredPosts
        .map(
          (post) => MapEntry(
            post,
            _scorePostForUser(
              post: post,
              now: now,
              followingIds: followSet,
              interestHashtags: interestTags,
              videoAffinity: videoAffinity,
            ),
          ),
        )
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final result = <PostModel>[];
    final overflow = <PostModel>[];
    final userCounts = <String, int>{};
    final maxSameAuthorInFirstPass = 2;
    final target = limit ?? scored.length;

    for (final entry in scored) {
      final authorCount = userCounts[entry.key.userId] ?? 0;
      if (authorCount >= maxSameAuthorInFirstPass) {
        overflow.add(entry.key);
        continue;
      }
      result.add(entry.key);
      userCounts[entry.key.userId] = authorCount + 1;
      if (result.length >= target) break;
    }

    if (result.length < target) {
      for (final post in overflow) {
        result.add(post);
        if (result.length >= target) break;
      }
    }

    return result.take(target).toList();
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
    final currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (currentUserId.isEmpty) {
      return allPosts.take(limit).toList();
    }
    return rankPostsForUser(
      userId: currentUserId,
      posts: allPosts,
      limit: limit,
    );
  }

  // ==================== ACCOUNT DELETION ====================

  /// Kullanıcının tüm Firestore verilerini siler (Auth silme öncesinde çağırılır)
  Future<void> deleteUserData(String userId) async {
    if (userId.isEmpty) throw Exception('Kullanıcı ID eksik');

    const int batchLimit = 499;
    final errors = <String>[];

    Future<void> safeRun(String step, Future<void> Function() action) async {
      try {
        await action();
      } catch (e) {
        errors.add('$step -> $e');
      }
    }

    // 1. Postları ve bağımlılarını sil
    await safeRun('posts', () async {
      final postsSnap = await _firestore
          .collection('posts')
          .where('userId', isEqualTo: userId)
          .get();
      for (final doc in postsSnap.docs) {
        await safeRun('post:${doc.id}', () => deletePost(doc.id, userId));
      }
    });

    // 2. Toplu silinebilecek dokümanları topla (kurala takılanlar atlanır)
    final allDocs = <QueryDocumentSnapshot<Map<String, dynamic>>>[];

    await safeRun('likes', () async {
      final snap = await _firestore
          .collection('likes')
          .where('userId', isEqualTo: userId)
          .get();
      allDocs.addAll(snap.docs);
    });

    await safeRun('comments', () async {
      final snap = await _firestore
          .collection('comments')
          .where('userId', isEqualTo: userId)
          .get();
      allDocs.addAll(snap.docs);
    });

    await safeRun('stories', () async {
      final snap = await _firestore
          .collection('stories')
          .where('userId', isEqualTo: userId)
          .get();
      allDocs.addAll(snap.docs);
    });

    await safeRun('saves', () async {
      final snap = await _firestore
          .collection('saves')
          .where('userId', isEqualTo: userId)
          .get();
      allDocs.addAll(snap.docs);
    });

    await safeRun('blocks', () async {
      final snap = await _firestore
          .collection('blocks')
          .where('blockerId', isEqualTo: userId)
          .get();
      allDocs.addAll(snap.docs);
    });

    // Follow ilişkilerini kesin sil. Sayaçlar için ayrıca best-effort update yap.
    await safeRun('following-remove-links', () async {
      final snap = await _firestore
          .collection('follows')
          .where('followerId', isEqualTo: userId)
          .get();
      for (final doc in snap.docs) {
        final followingId = (doc.data()['followingId'] ?? '').toString();
        if (followingId.isEmpty || followingId == userId) continue;
        await safeRun('follow-delete:${doc.id}', () async {
          await doc.reference.delete();
        });
        await safeRun('dec-followers:$followingId', () async {
          await _firestore.collection('users').doc(followingId).update({
            'followers': FieldValue.increment(-1),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        });
      }
    });

    await safeRun('followers-remove-links', () async {
      final snap = await _firestore
          .collection('follows')
          .where('followingId', isEqualTo: userId)
          .get();
      for (final doc in snap.docs) {
        final followerId = (doc.data()['followerId'] ?? '').toString();
        if (followerId.isEmpty || followerId == userId) continue;
        await safeRun('follow-delete:${doc.id}', () async {
          await doc.reference.delete();
        });
        await safeRun('dec-following:$followerId', () async {
          await _firestore.collection('users').doc(followerId).update({
            'following': FieldValue.increment(-1),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        });
      }
    });

    await safeRun('notifications', () async {
      final snap = await _firestore
          .collection('notifications')
          .where('recipientId', isEqualTo: userId)
          .get();
      allDocs.addAll(snap.docs);
    });

    // 3. Batch delete + fallback single delete
    final seenPaths = <String>{};
    final uniqueDocs = allDocs.where((doc) => seenPaths.add(doc.reference.path));

    final uniqueList = uniqueDocs.toList();
    for (int i = 0; i < uniqueList.length; i += batchLimit) {
      final end = (i + batchLimit) > uniqueList.length
          ? uniqueList.length
          : i + batchLimit;
      final part = uniqueList.sublist(i, end);
      await safeRun('batch:$i-$end', () async {
        final deleteBatch = _firestore.batch();
        for (final doc in part) {
          deleteBatch.delete(doc.reference);
        }
        await deleteBatch.commit();
      });
    }

    for (final doc in uniqueList) {
      await safeRun('single:${doc.reference.path}', () async {
        await doc.reference.delete();
      });
    }

    // 4. DM temizliği:
    // Silinen kullanıcının dahil olduğu tüm thread ve mesajları fiziksel olarak sil.
    await safeRun('dm-cleanup', () async {
      final dmThreadsSnap = await _firestore
          .collection('dm_threads')
          .where('participants', arrayContains: userId)
          .get();

      for (final threadDoc in dmThreadsSnap.docs) {
        await safeRun('dm-delete-messages:${threadDoc.id}', () async {
          final messagesSnap = await threadDoc.reference.collection('messages').get();
          for (int i = 0; i < messagesSnap.docs.length; i += batchLimit) {
            final end = (i + batchLimit) > messagesSnap.docs.length
                ? messagesSnap.docs.length
                : i + batchLimit;
            final batch = _firestore.batch();
            for (final msg in messagesSnap.docs.sublist(i, end)) {
              batch.delete(msg.reference);
            }
            await batch.commit();
          }
        });

        await safeRun('dm-delete-thread:${threadDoc.id}', () async {
          await threadDoc.reference.delete();
        });
      }
    });

    // 5. Kullanıcı dokümanını sil (kritik adım)
    try {
      await _firestore.collection('users').doc(userId).delete();
    } catch (e) {
      throw Exception('Kullanıcı profili silinemedi: $e');
    }

    // Auth silme sürecini engellemesin diye kalan temizleme hatalarını logla.
    if (errors.isNotEmpty) {
      // ignore: avoid_print
      print('deleteUserData warnings (${errors.length}): ${errors.take(5).toList()}');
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
