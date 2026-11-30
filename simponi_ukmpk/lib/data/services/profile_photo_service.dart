
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProfilePhotoService {
  ProfilePhotoService._();

  static const String _photoKey = 'simponi_profile_photo';

  static final ValueNotifier<Uint8List?> photoBytes =
      ValueNotifier<Uint8List?>(null);

  static final ImagePicker _picker = ImagePicker();

  /// Memuat foto profil yang sudah tersimpan.
  static Future<void> loadPhoto() async {
    final prefs = await SharedPreferences.getInstance();
    final savedPhoto = prefs.getString(_photoKey);

    if (savedPhoto == null || savedPhoto.isEmpty) {
      photoBytes.value = null;
      return;
    }

    try {
      photoBytes.value = base64Decode(savedPhoto);
    } catch (e) {
      photoBytes.value = null;
      await prefs.remove(_photoKey);
    }
  }

  /// Memilih foto dari galeri dan menyimpannya.
  static Future<bool> changePhoto() async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1200,
    );

    if (image == null) {
      return false;
    }

    final Uint8List bytes = await image.readAsBytes();

    final prefs = await SharedPreferences.getInstance();

    await prefs.setString(
      _photoKey,
      base64Encode(bytes),
    );

    photoBytes.value = bytes;

    return true;
  }

  /// Menghapus foto profil.
  static Future<void> removePhoto() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(_photoKey);

    photoBytes.value = null;
  }

  /// Mengambil foto untuk ditampilkan pada widget.
  static ImageProvider getImageProvider({
    String fallbackAsset = 'assets/images/profil_nazwa.png',
    }) {
    final bytes = photoBytes.value;

    if (bytes != null && bytes.isNotEmpty) {
        return MemoryImage(bytes);
    }

    return AssetImage(fallbackAsset);
    }
}
