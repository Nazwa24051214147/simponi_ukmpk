import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../../core/constants/api_constants.dart';
import 'storage_service.dart';

class ProfilePhotoService {
  ProfilePhotoService._();

  static const String _profilePhotoEndpoint = '/api/profile/photo';
  static const String defaultPhotoAsset = 'assets/images/profile_default.png';
  static const int _maxPhotoBytes = 2 * 1024 * 1024; // 2 MB

  static final ValueNotifier<Uint8List?> photoBytes =
      ValueNotifier<Uint8List?>(null);

  static final Map<String, Uint8List> _photoCache = {};
  static final Map<String, Future<Uint8List?>> _inFlightFetches = {};

  static final ImagePicker _picker = ImagePicker();
  static final StorageService _storage = StorageService();

  static String _normalize(String value) {
    return value
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }

  static Future<Map<String, String>> _authHeaders() async {
    final token = await _storage.getToken();
    return {
      'Accept': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  static String _extractErrorMessage(http.Response res, String fallback) {
    try {
      final dynamic body = jsonDecode(res.body);
      if (body is Map<String, dynamic>) {
        if (body['errors'] is Map<String, dynamic>) {
          final errors = body['errors'] as Map<String, dynamic>;
          if (errors.isNotEmpty) {
            final first = errors.values.first;
            if (first is List && first.isNotEmpty) {
              return first.first.toString();
            }
          }
        }
        if (body['message'] != null && body['message'].toString().isNotEmpty) {
          return body['message'].toString();
        }
      }
    } catch (_) {}
    return fallback;
  }

  static String? _resolvePhotoUrl(Map<String, dynamic> userMap) {
    final rawPath =
        userMap['profile_photo']?.toString().trim().replaceAll('\\', '/');
    if (rawPath != null && rawPath.isNotEmpty) {
      if (rawPath.startsWith('http://') || rawPath.startsWith('https://')) {
        return _normalizeBaseUrl(rawPath);
      }
      final cleanPath = rawPath.startsWith('/') ? rawPath.substring(1) : rawPath;
      final storagePath =
          cleanPath.startsWith('storage/') ? cleanPath : 'storage/$cleanPath';
      return '${ApiConstants.baseUrl}/$storagePath';
    }

    final rawUrl = userMap['profile_photo_url']?.toString().trim();
    if (rawUrl != null && rawUrl.isNotEmpty) {
      return _normalizeBaseUrl(rawUrl);
    }

    return null;
  }

  static String _normalizeBaseUrl(String url) {
    final parsed = Uri.tryParse(url);
    final base = Uri.tryParse(ApiConstants.baseUrl);
    if (parsed == null || base == null || !parsed.hasAuthority) {
      return url;
    }
    if (parsed.host == 'localhost' || parsed.host == '127.0.0.1') {
      return parsed
          .replace(
            scheme: base.scheme,
            host: base.host,
            port: base.hasPort ? base.port : null,
          )
          .toString();
    }
    return url;
  }

  /// Memuat foto profil akun yang sedang login dari Laravel API.
  static Future<void> loadPhoto({
    String? userKey,
  }) async {
    final token = await _storage.getToken();
    if (token == null || token.isEmpty) {
      photoBytes.value = null;
      return;
    }

    try {
      final authHeaders = {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      };

      final userRes = await http.get(
        Uri.parse('${ApiConstants.baseUrl}${ApiConstants.user}'),
        headers: authHeaders,
      );

      if (userRes.statusCode == 401) {
        photoBytes.value = null;
        return;
      }

      String? fallbackPhotoUrl;
      if (userRes.statusCode == 200) {
        final dynamic decoded = jsonDecode(userRes.body);
        if (decoded is Map<String, dynamic>) {
          final userMap = decoded['data'] is Map<String, dynamic>
              ? decoded['data'] as Map<String, dynamic>
              : decoded;

          fallbackPhotoUrl = _resolvePhotoUrl(userMap);
          if (fallbackPhotoUrl == null) {
            photoBytes.value = null;
            return;
          }
        }
      }

      // Prioritaskan endpoint API agar CORS & autentikasi konsisten di semua platform.
      try {
        final apiPhotoRes = await http.get(
          Uri.parse('${ApiConstants.baseUrl}$_profilePhotoEndpoint'),
          headers: {
            'Accept': '*/*',
            'Authorization': 'Bearer $token',
          },
        );

        if (apiPhotoRes.statusCode == 200 &&
            apiPhotoRes.bodyBytes.isNotEmpty) {
          photoBytes.value = apiPhotoRes.bodyBytes;
          return;
        }

        if (apiPhotoRes.statusCode == 404) {
          photoBytes.value = null;
          return;
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('ProfilePhotoService API photo fallback: $e');
        }
      }

      if (fallbackPhotoUrl != null) {
        final imageRes = await http.get(Uri.parse(fallbackPhotoUrl));
        if (imageRes.statusCode == 200 && imageRes.bodyBytes.isNotEmpty) {
          photoBytes.value = imageRes.bodyBytes;
          return;
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('ProfilePhotoService.loadPhoto error: $e');
      }
    }
  }

  static String? resolveStorageUrl(String? rawPath) {
    final cleaned = rawPath?.trim().replaceAll('\\', '/');
    if (cleaned == null || cleaned.isEmpty) {
      return null;
    }
    if (cleaned.startsWith('http://') || cleaned.startsWith('https://')) {
      return _normalizeBaseUrl(cleaned);
    }
    final withoutLeadingSlash =
        cleaned.startsWith('/') ? cleaned.substring(1) : cleaned;
    final storagePath = withoutLeadingSlash.startsWith('storage/')
        ? withoutLeadingSlash
        : 'storage/$withoutLeadingSlash';
    return '${ApiConstants.baseUrl}/$storagePath';
  }

  /// Mengambil byte foto profil pengguna tertentu dari Laravel Storage / API.
  static Future<Uint8List?> fetchUserPhotoBytes({
    int? userId,
    String? profilePhotoPath,
  }) async {
    final normalizedPath = profilePhotoPath?.trim().replaceAll('\\', '/');
    if (normalizedPath == null || normalizedPath.isEmpty) {
      return null;
    }

    final cacheKey = '${userId ?? ''}:$normalizedPath';
    final cached = _photoCache[cacheKey];
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }

    final existingFuture = _inFlightFetches[cacheKey];
    if (existingFuture != null) {
      return existingFuture;
    }

    final future = _fetchUserPhotoBytesInternal(
      userId: userId,
      profilePhotoPath: normalizedPath,
      cacheKey: cacheKey,
    );
    _inFlightFetches[cacheKey] = future;

    try {
      return await future;
    } finally {
      _inFlightFetches.remove(cacheKey);
    }
  }

  static Future<Uint8List?> _fetchUserPhotoBytesInternal({
    required int? userId,
    required String profilePhotoPath,
    required String cacheKey,
  }) async {
    final token = await _storage.getToken();

    if (userId != null && token != null && token.isNotEmpty) {
      try {
        final uri = Uri.parse('${ApiConstants.baseUrl}$_profilePhotoEndpoint')
            .replace(queryParameters: {'user_id': userId.toString()});
        final res = await http.get(
          uri,
          headers: {
            'Accept': '*/*',
            'Authorization': 'Bearer $token',
          },
        );

        if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
          _photoCache[cacheKey] = res.bodyBytes;
          return res.bodyBytes;
        }
        if (res.statusCode == 404) {
          return null;
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('ProfilePhotoService.fetchUserPhotoBytes API fallback: $e');
        }
      }
    }

    final storageUrl = resolveStorageUrl(profilePhotoPath);
    if (storageUrl == null) {
      return null;
    }

    try {
      final res = await http.get(Uri.parse(storageUrl));
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        _photoCache[cacheKey] = res.bodyBytes;
        return res.bodyBytes;
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('ProfilePhotoService.fetchUserPhotoBytes storage error: $e');
      }
    }

    return null;
  }

  /// Memilih dan mengunggah foto profil akun yang sedang login ke Laravel API.
  static Future<bool> changePhoto() async {
    final token = await _storage.getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Sesi login tidak ditemukan. Silakan login kembali.');
    }

    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1200,
    );

    if (image == null) {
      return false;
    }

    final Uint8List bytes = await image.readAsBytes();
    if (bytes.isEmpty) {
      return false;
    }

    if (bytes.lengthInBytes > _maxPhotoBytes) {
      throw Exception('Ukuran foto profil maksimal 2 MB.');
    }

    final fileName = image.name.contains('.')
        ? image.name
        : '${image.name.isNotEmpty ? image.name : 'profile_photo'}.jpg';

    final uri = Uri.parse('${ApiConstants.baseUrl}$_profilePhotoEndpoint');
    final request = http.MultipartRequest('POST', uri);
    request.headers.addAll(await _authHeaders());
    request.files.add(
      http.MultipartFile.fromBytes('photo', bytes, filename: fileName),
    );

    final streamed = await request.send();
    final res = await http.Response.fromStream(streamed);

    if (res.statusCode >= 200 && res.statusCode < 300) {
      _photoCache.clear();
      _inFlightFetches.clear();
      photoBytes.value = bytes;
      return true;
    }

    throw Exception(
      _extractErrorMessage(res, 'Gagal mengunggah foto profil.'),
    );
  }

  /// Menghapus foto profil akun yang sedang login melalui Laravel API.
  static Future<void> removePhoto() async {
    final token = await _storage.getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Sesi login tidak ditemukan. Silakan login kembali.');
    }

    final res = await http.delete(
      Uri.parse('${ApiConstants.baseUrl}$_profilePhotoEndpoint'),
      headers: await _authHeaders(),
    );

    if (res.statusCode >= 200 && res.statusCode < 300) {
      _photoCache.clear();
      _inFlightFetches.clear();
      photoBytes.value = null;
      return;
    }

    throw Exception(
      _extractErrorMessage(res, 'Gagal menghapus foto profil.'),
    );
  }

  /// Mengakhiri sesi foto saat logout tanpa menghapus foto di server.
  static void clearCurrentPhoto() {
    _photoCache.clear();
    _inFlightFetches.clear();
    photoBytes.value = null;
  }

  /// Mengubah nama menjadi format asset profile_nama.png.
  static String getAssetPath(String name) {
    final normalizedName = _normalize(name);

    return 'assets/images/profile_$normalizedName.png';
  }

  /// Mengambil foto profil berdasarkan bytes dari API atau asset fallback.
  static ImageProvider getImageProvider({
    required String name,
  }) {
    final bytes = photoBytes.value;

    if (bytes != null && bytes.isNotEmpty) {
      return MemoryImage(bytes);
    }

    return AssetImage(getAssetPath(name));
  }

  /// Menyediakan foto default jika asset nama tidak tersedia.
  static ImageProvider getDefaultImageProvider() {
    return const AssetImage(defaultPhotoAsset);
  }
}
