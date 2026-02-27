import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

/// Firebase Storage işlemlerini yöneten servis sınıfı
class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  // ==================== UPLOAD OPERATIONS ====================

  /// Profil fotoğrafı yükle
  /// [file] - Yüklenecek dosya
  /// [userId] - Kullanıcı ID'si
  /// Returns: Yüklenen dosyanın URL'i
  Future<String> uploadProfileImage({
    required XFile file,
    required String userId,
  }) async {
    try {
      final String fileName =
          'profile_${DateTime.now().millisecondsSinceEpoch}${_extractExtension(file.path)}';
      final Reference storageRef = _storage
          .ref()
          .child('profile_images')
          .child(userId)
          .child(fileName);

      // Metadata belirle
      final profileContentType = _resolveProfileImageContentType(file);
      final SettableMetadata metadata = SettableMetadata(
        contentType: profileContentType,
        customMetadata: {
          'userId': userId,
          'uploadedAt': DateTime.now().toIso8601String(),
        },
      );
      debugPrint(
        '[ProfileUpload] uid=$userId contentType=$profileContentType path=${file.path}',
      );

      // Dosyayı yükle
      final UploadTask uploadTask;
      if (kIsWeb) {
        final bytes = await file.readAsBytes();
        uploadTask = storageRef.putData(bytes, metadata);
      } else {
        uploadTask = storageRef.putFile(File(file.path), metadata);
      }
      
      // Yükleme ilerlemesini izle (opsiyonel)
      uploadTask.snapshotEvents.listen((TaskSnapshot snapshot) {
        final progress = (snapshot.bytesTransferred / snapshot.totalBytes) * 100;
        debugPrint('Yükleme ilerlemesi: ${progress.toStringAsFixed(2)}%');
      });

      // Yükleme tamamlanana kadar bekle
      final TaskSnapshot snapshot = await uploadTask;
      
      // Download URL'ini al
      final String downloadUrl = await snapshot.ref.getDownloadURL();
      return downloadUrl;
    } on FirebaseException catch (e) {
      throw Exception(
        'Profil fotoğrafı yüklenemedi [${e.code}]: ${e.message}',
      );
    } catch (e) {
      throw Exception('Profil fotoğrafı yüklenemedi: $e');
    }
  }

  /// Post için medya dosyası yükle (fotoğraf veya video)
  Future<String> uploadPostMedia({
    required XFile file,
    required String userId,
    required String postId,
  }) async {
    try {
      final uploadWatch = Stopwatch()..start();
      final mimeType = file.mimeType;
      final effectiveExtension = _extractExtension(file.path);
      final extension = effectiveExtension.isNotEmpty
          ? effectiveExtension
          : _extensionFromMimeType(mimeType);
      final String fileName =
          'post_${DateTime.now().millisecondsSinceEpoch}$extension';
      final Reference storageRef = _storage
          .ref()
          .child('posts')
          .child(userId)
          .child(postId)
          .child(fileName);

      final SettableMetadata metadata = SettableMetadata(
        contentType: mimeType ?? _getContentType(file.path),
        customMetadata: {
          'userId': userId,
          'postId': postId,
          'uploadedAt': DateTime.now().toIso8601String(),
        },
      );

      final UploadTask uploadTask;
      int fileSizeBytes = 0;
      if (kIsWeb) {
        final bytes = await file.readAsBytes();
        fileSizeBytes = bytes.length;
        uploadTask = storageRef.putData(bytes, metadata);
      } else {
        fileSizeBytes = await file.length();
        uploadTask = storageRef.putFile(File(file.path), metadata);
      }
      debugPrint(
        '[VideoUpload] start postId=$postId sizeMB='
        '${(fileSizeBytes / (1024 * 1024)).toStringAsFixed(2)} '
        'mime=${mimeType ?? 'unknown'}',
      );
      
      // Yükleme ilerlemesini izle
      uploadTask.snapshotEvents.listen((TaskSnapshot snapshot) {
        final progress = (snapshot.bytesTransferred / snapshot.totalBytes) * 100;
        debugPrint('Post yükleme: ${progress.toStringAsFixed(2)}%');
      });

      final TaskSnapshot snapshot = await uploadTask;
      final String downloadUrl = await snapshot.ref.getDownloadURL();
      debugPrint(
        '[VideoUpload] done postId=$postId '
        'ms=${uploadWatch.elapsedMilliseconds}',
      );
      
      return downloadUrl;
    } on FirebaseException catch (e) {
      throw Exception('Post medyası yüklenemedi: ${e.message}');
    } catch (e) {
      throw Exception('Post medyası yüklenemedi: $e');
    }
  }

  Future<String> uploadPostThumbnailBytes({
    required Uint8List bytes,
    required String userId,
    required String postId,
  }) async {
    try {
      final fileName = 'thumb_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final storageRef = _storage
          .ref()
          .child('posts')
          .child(userId)
          .child(postId)
          .child(fileName);

      final metadata = SettableMetadata(
        contentType: 'image/jpeg',
        customMetadata: {
          'userId': userId,
          'postId': postId,
          'type': 'thumbnail',
          'uploadedAt': DateTime.now().toIso8601String(),
        },
      );

      final snapshot = await storageRef.putData(bytes, metadata);
      return snapshot.ref.getDownloadURL();
    } on FirebaseException catch (e) {
      throw Exception('Video kapağı yüklenemedi: ${e.message}');
    } catch (e) {
      throw Exception('Video kapağı yüklenemedi: $e');
    }
  }

  Future<String> uploadPostImageBytes({
    required Uint8List bytes,
    required String userId,
    required String postId,
    required String variant, // thumb | full
  }) async {
    try {
      final fileName =
          '${variant}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final storageRef = _storage
          .ref()
          .child('posts')
          .child(userId)
          .child(postId)
          .child(fileName);

      final metadata = SettableMetadata(
        contentType: 'image/jpeg',
        customMetadata: {
          'userId': userId,
          'postId': postId,
          'variant': variant,
          'uploadedAt': DateTime.now().toIso8601String(),
        },
      );

      final snapshot = await storageRef.putData(bytes, metadata);
      return snapshot.ref.getDownloadURL();
    } on FirebaseException catch (e) {
      throw Exception('Post görseli yüklenemedi: ${e.message}');
    } catch (e) {
      throw Exception('Post görseli yüklenemedi: $e');
    }
  }

  /// Story için medya dosyası yükle
  Future<String> uploadStoryMedia({
    required XFile file,
    required String userId,
    required String storyId,
  }) async {
    try {
      final mimeType = file.mimeType;
      final effectiveExtension = _extractExtension(file.path);
      final extension = effectiveExtension.isNotEmpty
          ? effectiveExtension
          : _extensionFromMimeType(mimeType);
      final String fileName =
          'story_${DateTime.now().millisecondsSinceEpoch}$extension';
      final Reference storageRef = _storage
          .ref()
          .child('stories')
          .child(userId)
          .child(storyId)
          .child(fileName);

      final SettableMetadata metadata = SettableMetadata(
        contentType: mimeType ?? _getContentType(file.path),
        customMetadata: {
          'userId': userId,
          'storyId': storyId,
          'uploadedAt': DateTime.now().toIso8601String(),
        },
      );

      final UploadTask uploadTask;
      if (kIsWeb) {
        final bytes = await file.readAsBytes();
        uploadTask = storageRef.putData(bytes, metadata);
      } else {
        uploadTask = storageRef.putFile(File(file.path), metadata);
      }
      final TaskSnapshot snapshot = await uploadTask;
      final String downloadUrl = await snapshot.ref.getDownloadURL();
      
      return downloadUrl;
    } on FirebaseException catch (e) {
      throw Exception('Story yüklenemedi: ${e.message}');
    } catch (e) {
      throw Exception('Story yüklenemedi: $e');
    }
  }

  String _extensionFromMimeType(String? mimeType) {
    switch (mimeType) {
      case 'image/jpeg':
        return '.jpg';
      case 'image/png':
        return '.png';
      case 'image/webp':
        return '.webp';
      case 'video/mp4':
        return '.mp4';
      case 'video/webm':
        return '.webm';
      default:
        return '';
    }
  }

  // ==================== DELETE OPERATIONS ====================

  /// URL'den dosya sil
  Future<void> deleteFileByUrl(String fileUrl) async {
    try {
      final Reference ref = _storage.refFromURL(fileUrl);
      await ref.delete();
    } on FirebaseException catch (e) {
      if (e.code == 'object-not-found') {
        debugPrint('Dosya zaten silinmiş: $fileUrl');
      } else {
        throw Exception('Dosya silinemedi: ${e.message}');
      }
    } catch (e) {
      throw Exception('Dosya silinemedi: $e');
    }
  }

  /// Post'a ait tüm dosyaları sil
  Future<void> deletePostMedia(String userId, String postId) async {
    try {
      final Reference postRef = _storage
          .ref()
          .child('posts')
          .child(userId)
          .child(postId);
      
      final ListResult result = await postRef.listAll();
      
      // Tüm dosyaları sil
      for (Reference ref in result.items) {
        await ref.delete();
      }
      debugPrint('Post medyaları silindi: $postId');
    } on FirebaseException catch (e) {
      throw Exception('Post medyaları silinemedi: ${e.message}');
    }
  }

  /// Story'e ait tüm dosyaları sil
  Future<void> deleteStoryMedia(String userId, String storyId) async {
    try {
      final Reference storyRef = _storage
          .ref()
          .child('stories')
          .child(userId)
          .child(storyId);
      
      final ListResult result = await storyRef.listAll();
      
      for (Reference ref in result.items) {
        await ref.delete();
      }
      debugPrint('Story medyaları silindi: $storyId');
    } on FirebaseException catch (e) {
      throw Exception('Story medyaları silinemedi: ${e.message}');
    }
  }

  // ==================== HELPER METHODS ====================

  /// Dosya uzantısına göre content type belirle
  String _getContentType(String filePath) {
    final String extension = _extractExtension(filePath).toLowerCase();
    
    switch (extension) {
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.png':
        return 'image/png';
      case '.gif':
        return 'image/gif';
      case '.webp':
        return 'image/webp';
      case '.heic':
        return 'image/heic';
      case '.heif':
        return 'image/heif';
      case '.mp4':
        return 'video/mp4';
      case '.mov':
        return 'video/quicktime';
      case '.avi':
        return 'video/x-msvideo';
      default:
        return 'application/octet-stream';
    }
  }

  String _resolveProfileImageContentType(XFile file) {
    final mime = (file.mimeType ?? '').trim().toLowerCase();
    if (mime.startsWith('image/')) {
      return mime;
    }
    final fromPath = _getContentType(file.path);
    if (fromPath.startsWith('image/')) {
      return fromPath;
    }
    // Profil seçimi image_picker.pickImage ile geliyor; güvenli fallback.
    return 'image/jpeg';
  }

  /// Dosya boyutunu kontrol et (MB cinsinden)
  bool isFileSizeValid(File file, int maxSizeMB) {
    final int fileSizeInBytes = file.lengthSync();
    final double fileSizeInMB = fileSizeInBytes / (1024 * 1024);
    return fileSizeInMB <= maxSizeMB;
  }

  /// Dosya tipini kontrol et (image veya video)
  String getMediaType(String filePath) {
    final String extension = _extractExtension(filePath).toLowerCase();
    
    if (['.jpg', '.jpeg', '.png', '.gif', '.webp'].contains(extension)) {
      return 'image';
    } else if (['.mp4', '.mov', '.avi'].contains(extension)) {
      return 'video';
    } else {
      return 'unknown';
    }
  }

  /// Yükleme ilerlemesini stream olarak al
  Stream<double> getUploadProgress(UploadTask uploadTask) {
    return uploadTask.snapshotEvents.map((snapshot) {
      return (snapshot.bytesTransferred / snapshot.totalBytes) * 100;
    });
  }

  /// Web'de Platform erişimi gerektirmeden dosya uzantısı çıkarır.
  String _extractExtension(String filePath) {
    final normalized = filePath.trim();
    final lastDot = normalized.lastIndexOf('.');
    if (lastDot < 0 || lastDot == normalized.length - 1) return '';
    return normalized.substring(lastDot);
  }
}
