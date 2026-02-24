// insta_project — Birim Testleri
// Firebase gerektirmeyen saf model ve servis fonksiyonu testleri.

import 'package:flutter_test/flutter_test.dart';
import 'package:insta_project/models/user_model.dart';
import 'package:insta_project/models/post_model.dart';
import 'package:insta_project/services/auth_service.dart';

void main() {
  // ───────────────────────── UserModel ─────────────────────────
  group('UserModel', () {
    test('copyWith değişmeyen alanları korur', () {
      final user = UserModel(
        uid: 'uid1',
        username: 'testuser',
        email: 'test@test.com',
        displayName: 'Test User',
        followers: 5,
        following: 10,
        postCount: 3,
      );
      final updated = user.copyWith(bio: 'Merhaba');

      expect(updated.uid, 'uid1');
      expect(updated.username, 'testuser');
      expect(updated.bio, 'Merhaba');
      expect(updated.followers, 5);
      expect(updated.following, 10);
    });

    test('isAdmin — admin rolü için true döner', () {
      final adminUser = UserModel(
        uid: 'uid2',
        username: 'admin',
        email: 'a@b.com',
        displayName: 'Admin',
        role: UserRole.admin,
      );
      expect(adminUser.isAdmin, isTrue);
      expect(adminUser.isDeveloper, isFalse);
    });

    test('isAdmin — developer rolü için true döner, isDeveloper de true', () {
      final devUser = UserModel(
        uid: 'uid3',
        username: 'dev',
        email: 'd@b.com',
        displayName: 'Dev',
        role: UserRole.developer,
      );
      expect(devUser.isAdmin, isTrue);
      expect(devUser.isDeveloper, isTrue);
    });

    test('isAdmin — normal kullanıcı için false döner', () {
      final normalUser = UserModel(
        uid: 'uid4',
        username: 'user',
        email: 'u@b.com',
        displayName: 'User',
      );
      expect(normalUser.isAdmin, isFalse);
      expect(normalUser.isDeveloper, isFalse);
    });

    test('Eşitlik uid\'e göre belirlenir', () {
      final u1 = UserModel(uid: 'uid1', username: 'a', email: 'a@b.com', displayName: 'A');
      final u2 = UserModel(uid: 'uid1', username: 'b', email: 'b@c.com', displayName: 'B');
      expect(u1, equals(u2));
    });

    test('toJson → fromJson simetrik çalışır', () {
      final user = UserModel(
        uid: 'uid1',
        username: 'testuser',
        email: 'test@test.com',
        displayName: 'Test User',
        bio: 'Biyografi',
        photoUrl: '',
        followers: 5,
        following: 10,
        postCount: 3,
        role: UserRole.admin,
        isVerified: true,
      );
      final restored = UserModel.fromJson(user.toJson());

      expect(restored.uid, user.uid);
      expect(restored.username, user.username);
      expect(restored.email, user.email);
      expect(restored.bio, user.bio);
      expect(restored.role, user.role);
      expect(restored.isVerified, user.isVerified);
      expect(restored.followers, user.followers);
    });

    test('toString temel bilgileri içerir', () {
      final user = UserModel(
        uid: 'uid1',
        username: 'testuser',
        email: 'x@y.com',
        displayName: 'Test',
      );
      expect(user.toString(), contains('uid1'));
      expect(user.toString(), contains('testuser'));
    });
  });

  // ───────────────────────── PostModel ─────────────────────────
  group('PostModel', () {
    test('fromJson doğru parse eder', () {
      final json = {
        'postId': 'p1',
        'userId': 'u1',
        'imageUrl': 'https://example.com/img.jpg',
        'mediaType': 'image',
        'caption': 'Test caption',
        'likes': 42,
        'commentCount': 7,
      };
      final post = PostModel.fromJson(json);

      expect(post.postId, 'p1');
      expect(post.userId, 'u1');
      expect(post.likes, 42);
      expect(post.commentCount, 7);
      expect(post.mediaType, 'image');
      expect(post.caption, 'Test caption');
    });

    test('toJson doğru serialize eder', () {
      final post = PostModel(
        postId: 'p2',
        userId: 'u2',
        imageUrl: 'img.jpg',
        mediaType: 'video',
        caption: 'Merhaba',
        likes: 10,
        commentCount: 2,
      );
      final json = post.toJson();

      expect(json['postId'], 'p2');
      expect(json['mediaType'], 'video');
      expect(json['likes'], 10);
      expect(json['caption'], 'Merhaba');
    });

    test('toJson → fromJson simetrik çalışır', () {
      final post = PostModel(
        postId: 'p3',
        userId: 'u3',
        imageUrl: 'img3.jpg',
        mediaType: 'image',
        caption: 'Deneme',
        likes: 5,
        commentCount: 1,
      );
      final restored = PostModel.fromJson(post.toJson());

      expect(restored.postId, post.postId);
      expect(restored.userId, post.userId);
      expect(restored.mediaType, post.mediaType);
      expect(restored.likes, post.likes);
    });

    test('Eksik alan için varsayılan değerler atanır', () {
      final post = PostModel.fromJson({
        'postId': 'p4',
        'userId': 'u4',
        'imageUrl': '',
        'mediaType': 'image',
      });

      expect(post.caption, '');
      expect(post.likes, 0);
      expect(post.commentCount, 0);
      expect(post.createdAt, isNull);
    });
  });

  // ───────────────────── AuthService (static) ──────────────────
  group('AuthService.isAdminEmail', () {
    test('Tanımlı admin emaili tanır', () {
      expect(AuthService.isAdminEmail('bilalizzettin05@gmail.com'), isTrue);
    });

    test('Yabancı email reddedilir', () {
      expect(AuthService.isAdminEmail('someone@else.com'), isFalse);
      expect(AuthService.isAdminEmail(''), isFalse);
    });

    test('Büyük/küçük harf duyarsız çalışır', () {
      // isAdminEmail toLowerCase() uyguladığı için büyük harfli aynı email de tanınır
      expect(AuthService.isAdminEmail('BILALIZZETTIN05@GMAIL.COM'), isTrue);
      expect(AuthService.isAdminEmail('Random@User.com'), isFalse);
    });
  });
}

