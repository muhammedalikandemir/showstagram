// ============================================================
// Güncelleyen: Bilal
// Admin/Developer Rol Sistemi Entegrasyonu
// ============================================================

import 'package:cloud_firestore/cloud_firestore.dart';

/// Kullanıcı rolleri
enum UserRole {
  user,      // Normal kullanıcı
  admin,     // Admin (tüm yetkiler)
  developer  // Developer (admin + geliştirme araçları)
}

/// Kullanıcı veri modeli
class UserModel {
  final String uid;
  final String username;
  final String email;
  final String displayName;
  final String bio;
  final String photoUrl;
  final int followers;
  final int following;
  final int postCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool isOnline;
  final DateTime? lastActiveAt;
  final List<String> onboardingInterests;
  final DateTime? onboardingCompletedAt;
  final UserRole role;
  final bool isVerified;
  final bool requiresEmailVerification;

  UserModel({
    required this.uid,
    required this.username,
    required this.email,
    required this.displayName,
    this.bio = '',
    this.photoUrl = '',
    this.followers = 0,
    this.following = 0,
    this.postCount = 0,
    this.createdAt,
    this.updatedAt,
    this.isOnline = false,
    this.lastActiveAt,
    this.onboardingInterests = const [],
    this.onboardingCompletedAt,
    this.role = UserRole.user,
    this.isVerified = false,
    this.requiresEmailVerification = false,
  });

  /// Firestore document'ten UserModel oluştur
  factory UserModel.fromDocument(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    
    return UserModel(
      uid: data['uid'] ?? '',
      username: data['username'] ?? '',
      email: data['email'] ?? '',
      displayName: data['displayName'] ?? '',
      bio: data['bio'] ?? '',
      photoUrl: data['photoUrl'] ?? '',
      followers: data['followers'] ?? 0,
      following: data['following'] ?? 0,
      postCount: data['postCount'] ?? 0,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      isOnline: data['isOnline'] ?? false,
      lastActiveAt: (data['lastActiveAt'] as Timestamp?)?.toDate(),
      onboardingInterests:
          (data['onboardingInterests'] as List<dynamic>? ?? const [])
              .map((e) => e.toString().toLowerCase())
              .where((e) => e.isNotEmpty)
              .toList(),
      onboardingCompletedAt:
          (data['onboardingCompletedAt'] as Timestamp?)?.toDate(),
      role: _parseRole(data['role']),
      isVerified: data['isVerified'] ?? false,
      requiresEmailVerification:
          data['requiresEmailVerification'] ?? false,
    );
  }

  /// Role string'ini enum'a çevir
  static UserRole _parseRole(dynamic roleData) {
    if (roleData == null) return UserRole.user;
    final roleStr = roleData.toString().toLowerCase();
    switch (roleStr) {
      case 'admin':
        return UserRole.admin;
      case 'developer':
        return UserRole.developer;
      default:
        return UserRole.user;
    }
  }

  /// JSON'dan UserModel oluştur
  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      uid: json['uid'] ?? '',
      username: json['username'] ?? '',
      email: json['email'] ?? '',
      displayName: json['displayName'] ?? '',
      bio: json['bio'] ?? '',
      photoUrl: json['photoUrl'] ?? '',
      followers: json['followers'] ?? 0,
      following: json['following'] ?? 0,
      postCount: json['postCount'] ?? 0,
      createdAt: json['createdAt'] != null 
          ? DateTime.parse(json['createdAt'])
          : null,
      updatedAt: json['updatedAt'] != null 
          ? DateTime.parse(json['updatedAt'])
          : null,
      isOnline: json['isOnline'] ?? false,
      lastActiveAt: json['lastActiveAt'] != null
          ? DateTime.parse(json['lastActiveAt'])
          : null,
      onboardingInterests:
          (json['onboardingInterests'] as List<dynamic>? ?? const [])
              .map((e) => e.toString().toLowerCase())
              .where((e) => e.isNotEmpty)
              .toList(),
      onboardingCompletedAt: json['onboardingCompletedAt'] != null
          ? DateTime.parse(json['onboardingCompletedAt'])
          : null,
      role: _parseRole(json['role']),
      isVerified: json['isVerified'] ?? false,
      requiresEmailVerification:
          json['requiresEmailVerification'] ?? false,
    );
  }

  /// UserModel'i Map'e çevir
  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'username': username,
      'email': email,
      'displayName': displayName,
      'bio': bio,
      'photoUrl': photoUrl,
      'followers': followers,
      'following': following,
      'postCount': postCount,
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
      'isOnline': isOnline,
      'lastActiveAt': lastActiveAt?.toIso8601String(),
      'onboardingInterests': onboardingInterests,
      'onboardingCompletedAt': onboardingCompletedAt?.toIso8601String(),
      'role': role.name,
      'isVerified': isVerified,
      'requiresEmailVerification': requiresEmailVerification,
    };
  }

  /// Firestore'a kaydetmek için Map oluştur
  Map<String, dynamic> toFirestore() {
    return {
      'uid': uid,
      'username': username,
      'email': email,
      'displayName': displayName,
      'bio': bio,
      'photoUrl': photoUrl,
      'followers': followers,
      'following': following,
      'postCount': postCount,
      'updatedAt': FieldValue.serverTimestamp(),
      'isOnline': isOnline,
      'lastActiveAt': FieldValue.serverTimestamp(),
      'onboardingInterests': onboardingInterests,
      'onboardingCompletedAt': onboardingCompletedAt == null
          ? null
          : Timestamp.fromDate(onboardingCompletedAt!),
      'role': role.name,
      'isVerified': isVerified,
      'requiresEmailVerification': requiresEmailVerification,
    };
  }

  /// Admin mi kontrol et
  bool get isAdmin => role == UserRole.admin || role == UserRole.developer;
  
  /// Developer mi kontrol et
  bool get isDeveloper => role == UserRole.developer;

  /// UserModel kopyası oluştur (güncelleme için)
  UserModel copyWith({
    String? uid,
    String? username,
    String? email,
    String? displayName,
    String? bio,
    String? photoUrl,
    int? followers,
    int? following,
    int? postCount,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isOnline,
    DateTime? lastActiveAt,
    List<String>? onboardingInterests,
    DateTime? onboardingCompletedAt,
    UserRole? role,
    bool? isVerified,
    bool? requiresEmailVerification,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      username: username ?? this.username,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      bio: bio ?? this.bio,
      photoUrl: photoUrl ?? this.photoUrl,
      followers: followers ?? this.followers,
      following: following ?? this.following,
      postCount: postCount ?? this.postCount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isOnline: isOnline ?? this.isOnline,
      lastActiveAt: lastActiveAt ?? this.lastActiveAt,
      onboardingInterests: onboardingInterests ?? this.onboardingInterests,
      onboardingCompletedAt:
          onboardingCompletedAt ?? this.onboardingCompletedAt,
      role: role ?? this.role,
      isVerified: isVerified ?? this.isVerified,
      requiresEmailVerification:
          requiresEmailVerification ?? this.requiresEmailVerification,
    );
  }

  @override
  String toString() {
    return 'UserModel(uid: $uid, username: $username, displayName: $displayName)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserModel && other.uid == uid;
  }

  @override
  int get hashCode => uid.hashCode;
}
