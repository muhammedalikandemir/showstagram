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
  return Uint8List.fromList(img.encodeJpg(processed, quality: payload.quality));
}

class CreatePostPage extends StatefulWidget {
  const CreatePostPage({super.key, required this.userId});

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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDark
          ? const Color(0xFF0F0F0F)
          : const Color(0xFFF7F8FC),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Medya Seç',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              _buildMediaSourceTile(
                icon: Icons.photo_camera,
                label: 'Kameradan Fotoğraf',
                onTap: () {
                  Navigator.of(context).pop();
                  _pickImage(ImageSource.camera);
                },
              ),
              const SizedBox(height: 8),
              _buildMediaSourceTile(
                icon: Icons.photo_library,
                label: 'Galeriden Fotoğraf',
                onTap: () {
                  Navigator.of(context).pop();
                  _pickImage(ImageSource.gallery);
                },
              ),
              const SizedBox(height: 8),
              _buildMediaSourceTile(
                icon: Icons.videocam,
                label: 'Kameradan Video',
                onTap: () {
                  Navigator.of(context).pop();
                  _pickVideo(ImageSource.camera);
                },
              ),
              const SizedBox(height: 8),
              _buildMediaSourceTile(
                icon: Icons.video_library,
                label: 'Galeriden Video',
                onTap: () {
                  Navigator.of(context).pop();
                  _pickVideo(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMediaSourceTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? const Color(0xFF0F0F0F) : Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: const Color(0xFF5C0002).withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: const Color(0xFF5C0002)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF5C0002)),
            ],
          ),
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
        throw Exception(
          'Açıklama en fazla $_maxCaptionLength karakter olabilir',
        );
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
      final draftPostId = FirebaseFirestore.instance
          .collection('posts')
          .doc()
          .id;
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
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final panelColor = isDark
        ? const Color(0xFF0A0A0A)
        : const Color(0xFFF5F6FA);
    final borderColor = const Color(0xFF5C0002).withValues(alpha: 0.45);

    return Scaffold(
      backgroundColor: isDark ? Colors.black : const Color(0xFFF1F2F7),
      appBar: AppBar(
        centerTitle: true,
        title: Text(
          _selectedMediaType == 'video' ? 'Video Paylaş' : 'Post Paylaş',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GestureDetector(
            onTap: _isUploading ? null : _openSourceSelector,
            child: Container(
              height: 320,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: panelColor,
                border: Border.all(color: borderColor, width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF5C0002).withValues(alpha: 0.10),
                    blurRadius: 18,
                    spreadRadius: 0.4,
                  ),
                ],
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
                            size: 52,
                            color: const Color(0xFF5C0002),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _selectedMedia == null
                                ? 'Fotoğraf veya video seçmek için dokun'
                                : 'Video seçildi: ${_selectedMedia!.name}',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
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
            cursorColor: const Color(0xFF5C0002),
            maxLength: _maxCaptionLength,
            minLines: 2,
            maxLines: 5,
            style: theme.textTheme.bodyLarge,
            decoration: InputDecoration(
              labelText: 'Açıklama',
              hintText: 'Bir şeyler yaz...',
              labelStyle: const TextStyle(color: Color(0xFF5C0002)),
              floatingLabelStyle: const TextStyle(
                color: Color(0xFF5C0002),
                fontWeight: FontWeight.w700,
              ),
              filled: true,
              fillColor: panelColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: borderColor),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: borderColor),
              ),
              focusedBorder: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(14)),
                borderSide: BorderSide(color: Color(0xFF5C0002), width: 1.6),
              ),
              counterStyle: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: _isUploading ? null : _sharePost,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF5C0002),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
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
