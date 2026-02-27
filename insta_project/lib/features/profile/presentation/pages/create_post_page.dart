import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:video_thumbnail/video_thumbnail.dart';

import '../../../../services/database_service.dart';
import '../../../../services/storage_service.dart';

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
  static const Duration _maxVideoDuration = Duration(seconds: 20);
  static const int _maxVideoBytes = 20 * 1024 * 1024; // 20 MB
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
  bool _isUploading = false;

  @override
  void dispose() {
    _captionController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final picked = await _imagePicker.pickImage(source: source);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() {
      _selectedMedia = picked;
      _selectedMediaType = 'image';
      _previewBytes = bytes;
    });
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
    });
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
      if (_selectedMediaType == 'video') {
        final length = await _selectedMedia!.length();
        if (length > _maxVideoBytes) {
          throw Exception(
            'Video çok büyük (${(length / (1024 * 1024)).toStringAsFixed(1)} MB). '
            'Lütfen 20 MB altı ve 20 sn altı bir video seçin.',
          );
        }
      }
      final draftPostId = DateTime.now().millisecondsSinceEpoch.toString();
      final mediaUrl = await _storageService.uploadPostMedia(
        file: _selectedMedia!,
        userId: widget.userId,
        postId: draftPostId,
      );
      String thumbnailUrl = mediaUrl;
      if (_selectedMediaType == 'video') {
        try {
          final thumbBytes = await VideoThumbnail.thumbnailData(
            video: _selectedMedia!.path,
            imageFormat: ImageFormat.JPEG,
            maxWidth: 720,
            quality: 70,
          );
          if (thumbBytes != null && thumbBytes.isNotEmpty) {
            thumbnailUrl = await _storageService.uploadPostThumbnailBytes(
              bytes: thumbBytes,
              userId: widget.userId,
              postId: draftPostId,
            );
          }
        } catch (_) {
          // Thumbnail üretimi başarısız olsa da paylaşım devam etsin.
        }
      }

      await _databaseService.createPost(
        userId: widget.userId,
        mediaUrl: mediaUrl,
        mediaType: _selectedMediaType,
        caption: _captionController.text.trim(),
        thumbnailUrl: thumbnailUrl,
      );

      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _selectedMediaType == 'video'
                ? 'Video post paylaşıldı'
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
            maxLength: 2200,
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
}
