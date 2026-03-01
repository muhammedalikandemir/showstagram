import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:typed_data';

import '../../../../core/constants/input_limits.dart';
import '../../../../services/database_service.dart';
import '../../../../services/storage_service.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({
    super.key,
    required this.userId,
    required this.initialUsername,
    required this.initialDisplayName,
    required this.initialBio,
    required this.initialPhotoUrl,
  });

  final String userId;
  final String initialUsername;
  final String initialDisplayName;
  final String initialBio;
  final String initialPhotoUrl;

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  static const int _maxProfileImageBytes = 10 * 1024 * 1024; // storage.rules

  final _formKey = GlobalKey<FormState>();
  final DatabaseService _databaseService = DatabaseService();
  final StorageService _storageService = StorageService();
  final ImagePicker _imagePicker = ImagePicker();

  late final TextEditingController _usernameController;
  late final TextEditingController _displayNameController;
  late final TextEditingController _bioController;

  XFile? _selectedProfileImage;
  Uint8List? _selectedProfileImageBytes;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(text: widget.initialUsername);
    _displayNameController = TextEditingController(
      text: widget.initialDisplayName,
    );
    _bioController = TextEditingController(text: widget.initialBio);
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _displayNameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _pickProfileImage(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1080,
        maxHeight: 1080,
        imageQuality: 82,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();

      setState(() {
        _selectedProfileImage = picked;
        _selectedProfileImageBytes = bytes;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Fotoğraf seçilemedi: $e'),
          backgroundColor: const Color(0xFFD81B3A),
        ),
      );
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final username = _usernameController.text.trim().toLowerCase();
      final displayName = _displayNameController.text.trim();
      final bio = _bioController.text.trim();
      String? photoUrl;

      final isAvailable = await _databaseService.isUsernameAvailable(
        username,
        excludingUserId: widget.userId,
      );

      if (!isAvailable) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bu kullanıcı adı zaten kullanılıyor'),
            backgroundColor: const Color(0xFFD81B3A),
          ),
        );
        return;
      }

      if (_selectedProfileImage != null) {
        final imageSize = await _selectedProfileImage!.length();
        if (imageSize >= _maxProfileImageBytes) {
          throw Exception(
            'Profil fotoğrafı çok büyük (${(imageSize / (1024 * 1024)).toStringAsFixed(1)} MB). '
            'Lütfen daha küçük bir görsel seçin.',
          );
        }
        photoUrl = await _storageService.uploadProfileImage(
          file: _selectedProfileImage!,
          userId: widget.userId,
        );
      }

      final updateData = <String, dynamic>{};

      final initialUsername = widget.initialUsername.trim().toLowerCase();
      final initialDisplayName = widget.initialDisplayName.trim();
      final initialBio = widget.initialBio.trim();

      if (username != initialUsername) {
        updateData['username'] = username;
      }
      if (displayName != initialDisplayName) {
        updateData['displayName'] = displayName;
      }
      if (bio != initialBio) {
        updateData['bio'] = bio;
      }

      if (photoUrl != null && photoUrl.isNotEmpty) {
        updateData['photoUrl'] = photoUrl;
      }

      if (updateData.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Değişiklik bulunamadı')));
        Navigator.of(context).pop(false);
        return;
      }

      await _databaseService.updateUser(widget.userId, updateData);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profil güncellendi'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: const Color(0xFFD81B3A)),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _saveProfile,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFFD81B3A),
            ),
            child: const Text(
              'Kaydet',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Profil Fotoğrafı',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                CircleAvatar(
                  radius: 38,
                  backgroundColor:
                      (_selectedProfileImageBytes == null &&
                          widget.initialPhotoUrl.isEmpty)
                      ? const Color(0xFFD81B3A)
                      : null,
                  backgroundImage: _selectedProfileImageBytes != null
                      ? MemoryImage(_selectedProfileImageBytes!)
                      : widget.initialPhotoUrl.isNotEmpty
                      ? NetworkImage(widget.initialPhotoUrl)
                      : null,
                  child:
                      (_selectedProfileImageBytes == null &&
                          widget.initialPhotoUrl.isEmpty)
                      ? const Icon(Icons.person, size: 30, color: Colors.white)
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _isSaving
                              ? null
                              : () => _pickProfileImage(ImageSource.camera),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFD81B3A),
                            side: const BorderSide(color: Color(0xFFD81B3A)),
                          ),
                          icon: const Icon(Icons.photo_camera),
                          label: const Text('Kameradan Çek'),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _isSaving
                              ? null
                              : () => _pickProfileImage(ImageSource.gallery),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFD81B3A),
                            side: const BorderSide(color: Color(0xFFD81B3A)),
                          ),
                          icon: const Icon(Icons.photo_library),
                          label: const Text('Galeriden Seç'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _usernameController,
              maxLength: InputLimits.usernameMax,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Kullanıcı adı',
                hintText: 'kullaniciadi',
              ),
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) return 'Kullanıcı adı gerekli';
                if (text.length < InputLimits.usernameMin) {
                  return 'En az ${InputLimits.usernameMin} karakter olmalı';
                }
                if (text.length > InputLimits.usernameMax) {
                  return 'En fazla ${InputLimits.usernameMax} karakter olmalı';
                }
                if (text.contains(' ')) return 'Boşluk içeremez';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _displayNameController,
              maxLength: InputLimits.displayNameMax,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'İsim',
                hintText: 'Ad Soyad',
              ),
              validator: (value) {
                final trimmed = value?.trim() ?? '';
                if (trimmed.isEmpty) {
                  return 'İsim gerekli';
                }
                if (trimmed.length > InputLimits.displayNameMax) {
                  return 'İsim en fazla ${InputLimits.displayNameMax} karakter olmalı';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _bioController,
              maxLines: 3,
              maxLength: InputLimits.bioMax,
              decoration: const InputDecoration(
                labelText: 'Bio',
                hintText: 'Kendinden bahset',
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveProfile,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD81B3A),
                  foregroundColor: Colors.white,
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Değişiklikleri Kaydet'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
