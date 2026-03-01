import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:video_player/video_player.dart';

import '../../../../core/constants/input_limits.dart';
import '../../../../services/database_service.dart';
import '../../../../services/storage_service.dart';

class _ImageCompressPayload {
  const _ImageCompressPayload({
    required this.sourceBytes,
    required this.maxLongEdge,
    required this.quality,
  });

  final Uint8List sourceBytes;
  final int maxLongEdge;
  final int quality;
}

Uint8List _compressImageInIsolate(_ImageCompressPayload payload) {
  final decoded = img.decodeImage(payload.sourceBytes);
  if (decoded == null) {
    throw Exception('Gorsel islenemedi');
  }
  final width = decoded.width;
  final height = decoded.height;
  final longEdge = width > height ? width : height;
  final processed = longEdge <= payload.maxLongEdge
      ? decoded
      : width >= height
          ? img.copyResize(decoded, width: payload.maxLongEdge)
          : img.copyResize(decoded, height: payload.maxLongEdge);
  return Uint8List.fromList(
    img.encodeJpg(processed, quality: payload.quality),
  );
}

class CreatePostPage extends StatefulWidget {
  const CreatePostPage({
    super.key,
    required this.userId,
  });

  final String userId;

  @override
  State<CreatePostPage> createState() => _CreatePostPageState();
}

class _CreatePostPageState extends State<CreatePostPage> {
  static const int _maxCaptionLength = InputLimits.postCaptionMax;
  static const Duration _maxVideoDuration = Duration(seconds: 20);
  static const int _maxVideoBytes = 150 * 1024 * 1024; // 150 MB
  static const int _imageFullMaxLongEdge = 2560;
  static const int _imageFullQuality = 88;
  static const int _imageThumbMaxLongEdge = 1080;
  static const int _imageThumbQuality = 84;
  static const CropAspectRatio _fixedPostAspectRatio = CropAspectRatio(
    ratioX: 4,
    ratioY: 5,
  );
  static const Set<String> _supportedVideoExtensions = <String>{
    '.mp4',
    '.m4v',
    '.webm',
  };

  final ImagePicker _imagePicker = ImagePicker();
  final StorageService _storageService = StorageService();
  final DatabaseService _databaseService = DatabaseService();
  final TextEditingController _captionController = TextEditingController();

  XFile? _selectedMedia;
  String _selectedMediaType = 'image';
  Uint8List? _previewBytes;
  Uint8List? _selectedImageBytes;
  bool _isUploading = false;

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(source: source);
      if (picked == null) return;

      XFile effectiveFile = picked;
      try {
        final cropped = await _cropPickedImage(picked);
        if (cropped == null) return;
        effectiveFile = cropped;
      } catch (_) {
        // Cropper açılmazsa akışı kırma; orijinal görselle devam et.
      }

      final bytes = await effectiveFile.readAsBytes();
      if (!mounted) return;
      setState(() {
        _selectedMedia = effectiveFile;
        _selectedMediaType = 'image';
        _previewBytes = bytes;
        _selectedImageBytes = bytes;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Fotoğraf seçilemedi: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _pickVideo(ImageSource source) async {
    final picked = await _imagePicker.pickVideo(
      source: source,
      maxDuration: _maxVideoDuration,
    );
    if (picked == null) return;
    final ext = path.extension(picked.path).toLowerCase();
    if (ext.isNotEmpty && !_supportedVideoExtensions.contains(ext)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bu video formatı desteklenmiyor. Lütfen MP4/M4V/WEBM seçin.',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (!mounted) return;
    setState(() {
      _selectedMedia = picked;
      _selectedMediaType = 'video';
      _previewBytes = null;
      _selectedImageBytes = null;
    });
  }

  Future<XFile?> _cropPickedImage(XFile picked) async {
    if (kIsWeb) return picked;
    final croppedFile = await ImageCropper().cropImage(
      sourcePath: picked.path,
      aspectRatio: _fixedPostAspectRatio,
      compressFormat: ImageCompressFormat.jpg,
      compressQuality: 95,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Fotoğrafı Kırp',
          lockAspectRatio: true,
          hideBottomControls: true,
          initAspectRatio: CropAspectRatioPreset.original,
        ),
        IOSUiSettings(
          title: 'Fotoğrafı Kırp',
          aspectRatioLockEnabled: true,
          resetAspectRatioEnabled: false,
          rotateButtonsHidden: false,
        ),
      ],
    );
    if (croppedFile == null) return null;
    return XFile(croppedFile.path);
  }

  void _openSourceSelector() {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Kameradan Fotoğraf'),
              onTap: () {
                Navigator.of(context).pop();
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Galeriden Fotoğraf'),
              onTap: () {
                Navigator.of(context).pop();
                _pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.videocam),
              title: const Text('Kameradan Video'),
              onTap: () {
                Navigator.of(context).pop();
                _pickVideo(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.video_library),
              title: const Text('Galeriden Video'),
              onTap: () {
                Navigator.of(context).pop();
                _pickVideo(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<Uint8List> _compressImageBytes(
    Uint8List sourceBytes, {
    required int maxLongEdge,
    required int quality,
  }) async {
    return compute(
      _compressImageInIsolate,
      _ImageCompressPayload(
        sourceBytes: sourceBytes,
        maxLongEdge: maxLongEdge,
        quality: quality,
      ),
    );
  }

  Future<void> _sharePost() async {
    if (_selectedMedia == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Lütfen önce bir medya seç'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isUploading = true);

    try {
      final caption = _captionController.text.trim();
      if (caption.length > _maxCaptionLength) {
        throw Exception('Açıklama en fazla $_maxCaptionLength karakter olabilir');
      }
      if (_selectedMediaType == 'video') {
        final length = await _selectedMedia!.length();
        if (length > _maxVideoBytes) {
          throw Exception(
            'Video çok büyük (${(length / (1024 * 1024)).toStringAsFixed(1)} MB). '
            'Lütfen 150 MB altı ve 20 sn altı bir video seçin.',
          );
        }
      }
      final draftPostId = FirebaseFirestore.instance.collection('posts').doc().id;
      String mediaUrl = '';
      String thumbnailUrl = '';
      String imageFullUrl = '';
      String imageThumbUrl = '';
      int videoWidth = 0;
      int videoHeight = 0;

      if (_selectedMediaType == 'image') {
        final originalBytes =
            _selectedImageBytes ?? await _selectedMedia!.readAsBytes();
        final compressed = await Future.wait([
          _compressImageBytes(
            originalBytes,
            maxLongEdge: _imageFullMaxLongEdge,
            quality: _imageFullQuality,
          ),
          _compressImageBytes(
            originalBytes,
            maxLongEdge: _imageThumbMaxLongEdge,
            quality: _imageThumbQuality,
          ),
        ]);
        final fullBytes = compressed[0];
        final thumbBytes = compressed[1];

        final uploaded = await Future.wait([
          _storageService.uploadPostImageBytes(
            bytes: fullBytes,
            userId: widget.userId,
            postId: draftPostId,
            variant: 'full',
          ),
          _storageService.uploadPostImageBytes(
            bytes: thumbBytes,
            userId: widget.userId,
            postId: draftPostId,
            variant: 'thumb',
          ),
        ]);
        final uploadedFullUrl = uploaded[0];
        final uploadedThumbUrl = uploaded[1];
        mediaUrl = uploadedFullUrl;
        thumbnailUrl = uploadedThumbUrl;
        imageFullUrl = uploadedFullUrl;
        imageThumbUrl = uploadedThumbUrl;
      } else {
        final videoSize = await _resolveVideoSize(_selectedMedia!);
        videoWidth = videoSize.$1;
        videoHeight = videoSize.$2;
        mediaUrl = await _storageService.uploadPostMedia(
          file: _selectedMedia!,
          userId: widget.userId,
          postId: draftPostId,
        );
      }

      await _databaseService.createPost(
        postId: draftPostId,
        userId: widget.userId,
        mediaUrl: mediaUrl,
        mediaType: _selectedMediaType,
        caption: caption,
        thumbnailUrl: thumbnailUrl,
        imageFullUrl: imageFullUrl,
        imageThumbUrl: imageThumbUrl,
        videoWidth: videoWidth,
        videoHeight: videoHeight,
      );

      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _selectedMediaType == 'video'
                ? 'Video yüklemeye alındı. İşlenince izlenebilir olacak.'
                : 'Fotoğraf postu paylaşıldı',
          ),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _selectedMediaType == 'video' ? 'Video Paylaş' : 'Post Paylaş',
        ),
        actions: [
          TextButton(
            onPressed: _isUploading ? null : _sharePost,
            child: const Text('Paylaş'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GestureDetector(
            onTap: _isUploading ? null : _openSourceSelector,
            child: Container(
              height: 320,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: Colors.grey.shade200,
              ),
              clipBehavior: Clip.antiAlias,
              child: _previewBytes == null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _selectedMediaType == 'video'
                                ? Icons.videocam_outlined
                                : Icons.add_photo_alternate_outlined,
                            size: 42,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _selectedMedia == null
                                ? 'Fotoğraf veya video seçmek için dokun'
                                : 'Video seçildi: ${_selectedMedia!.name}',
                          ),
                        ],
                      ),
                    )
                  : Image.memory(
                      _previewBytes!,
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                    ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _captionController,
            maxLength: _maxCaptionLength,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Açıklama',
              hintText: 'Bir şeyler yaz...',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 48,
            child: ElevatedButton(
              onPressed: _isUploading ? null : _sharePost,
              child: _isUploading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Paylaş'),
            ),
          ),
        ],
      ),
    );
  }

  Future<(int, int)> _resolveVideoSize(XFile file) async {
    VideoPlayerController? controller;
    try {
      controller = VideoPlayerController.networkUrl(
        kIsWeb ? Uri.parse(file.path) : Uri.file(file.path),
      );
      await controller.initialize();
      final size = controller.value.size;
      final width = size.width.isFinite ? size.width.round() : 0;
      final height = size.height.isFinite ? size.height.round() : 0;
      return (width, height);
    } catch (_) {
      return (0, 0);
    } finally {
      await controller?.dispose();
    }
  }
}
