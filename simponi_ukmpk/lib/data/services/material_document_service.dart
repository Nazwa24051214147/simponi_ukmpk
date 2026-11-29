import 'dart:convert';
import 'package:http/http.dart' as http;

import '../../core/constants/api_constants.dart';
import '../models/material_document_model.dart';
import 'storage_service.dart';

class MaterialDocumentService {
  final StorageService _storage = StorageService();

  Future<Map<String, String>> _headers() async {
    final token = await _storage.getToken();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<Map<String, String>> _multipartHeaders() async {
    final token = await _storage.getToken();
    return {
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Uri _uri(String path, [Map<String, dynamic>? queryParams]) {
    final uri = Uri.parse('${ApiConstants.baseUrl}$path');
    if (queryParams != null && queryParams.isNotEmpty) {
      final cleanParams = <String, String>{};
      queryParams.forEach((key, value) {
        if (value != null && value.toString().isNotEmpty) {
          cleanParams[key] = value.toString();
        }
      });
      return uri.replace(queryParameters: cleanParams);
    }
    return uri;
  }

  void _throwIfError(http.Response res, String fallback) {
    if (res.statusCode >= 200 && res.statusCode < 300) return;
    Map<String, dynamic> body = {};
    try {
      body = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    final msg = body['message'] as String? ?? fallback;
    throw Exception(msg);
  }

  // ==========================================================================
  // MATERI KEGIATAN
  // ==========================================================================

  /// Mengambil daftar materi proker
  Future<List<MaterialModel>> getMaterials({
    int? programId,
    String? search,
  }) async {
    final path = programId != null
        ? ApiConstants.programMaterials(programId)
        : ApiConstants.materials;

    final uri = _uri(path, {
      if (programId != null) 'program_id': programId,
      if (search != null) 'search': search,
    });

    final res = await http.get(uri, headers: await _headers());
    _throwIfError(res, 'Gagal mengambil daftar materi kegiatan.');
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final list = body['data'] as List<dynamic>? ?? [];
    return list
        .map((m) => MaterialModel.fromJson(m as Map<String, dynamic>))
        .toList();
  }

  /// Unggah file materi baru
  Future<MaterialModel> uploadMaterial({
    required int programId,
    required String title,
    String? description,
    String? filePath,
    List<int>? fileBytes,
    String? fileName,
  }) async {
    final uri = _uri(ApiConstants.programMaterials(programId));
    final request = http.MultipartRequest('POST', uri);
    request.headers.addAll(await _multipartHeaders());

    request.fields['title'] = title;
    if (description != null && description.isNotEmpty) {
      request.fields['description'] = description;
    }

    if (fileBytes != null && fileName != null) {
      request.files.add(
        http.MultipartFile.fromBytes('file', fileBytes, filename: fileName),
      );
    } else if (filePath != null && filePath.isNotEmpty) {
      request.files.add(await http.MultipartFile.fromPath('file', filePath));
    } else {
      throw Exception('Berkas file materi wajib dipilih.');
    }

    final streamed = await request.send();
    final res = await http.Response.fromStream(streamed);
    _throwIfError(res, 'Gagal mengunggah materi kegiatan.');

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return MaterialModel.fromJson(body['data'] as Map<String, dynamic>);
  }

  /// Hapus file materi
  Future<void> deleteMaterial({
    required int programId,
    required int materialId,
  }) async {
    final uri = _uri(ApiConstants.programMaterialDetail(programId, materialId));
    final res = await http.delete(uri, headers: await _headers());
    _throwIfError(res, 'Gagal menghapus materi kegiatan.');
  }

  // ==========================================================================
  // DOKUMEN PROKER
  // ==========================================================================

  /// Mengambil daftar dokumen proker
  Future<List<DocumentModel>> getDocuments({
    int? programId,
    String? category,
    String? search,
  }) async {
    final path = programId != null
        ? ApiConstants.programDocuments(programId)
        : ApiConstants.documents;

    final uri = _uri(path, {
      if (programId != null) 'program_id': programId,
      if (category != null && category != 'Semua') 'category': category,
      if (search != null) 'search': search,
    });

    final res = await http.get(uri, headers: await _headers());
    _throwIfError(res, 'Gagal mengambil daftar dokumen proker.');
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final list = body['data'] as List<dynamic>? ?? [];
    return list
        .map((d) => DocumentModel.fromJson(d as Map<String, dynamic>))
        .toList();
  }

  /// Unggah dokumen administrasi baru
  Future<DocumentModel> uploadDocument({
    required int programId,
    required String title,
    String? description,
    required String category,
    required String visibility,
    int? sectionId,
    List<int>? accessMemberIds,
    String? filePath,
    List<int>? fileBytes,
    String? fileName,
  }) async {
    final uri = _uri(ApiConstants.programDocuments(programId));
    final request = http.MultipartRequest('POST', uri);
    request.headers.addAll(await _multipartHeaders());

    request.fields['title'] = title;
    request.fields['category'] = category;
    request.fields['visibility'] = visibility;
    if (description != null && description.isNotEmpty) {
      request.fields['description'] = description;
    }
    if (sectionId != null) {
      request.fields['section_id'] = sectionId.toString();
    }
    if (accessMemberIds != null && accessMemberIds.isNotEmpty) {
      for (int i = 0; i < accessMemberIds.length; i++) {
        request.fields['access_member_ids[$i]'] = accessMemberIds[i].toString();
      }
    }

    if (fileBytes != null && fileName != null) {
      request.files.add(
        http.MultipartFile.fromBytes('file', fileBytes, filename: fileName),
      );
    } else if (filePath != null && filePath.isNotEmpty) {
      request.files.add(await http.MultipartFile.fromPath('file', filePath));
    } else {
      throw Exception('Berkas file dokumen wajib dipilih.');
    }

    final streamed = await request.send();
    final res = await http.Response.fromStream(streamed);
    _throwIfError(res, 'Gagal mengunggah dokumen proker.');

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return DocumentModel.fromJson(body['data'] as Map<String, dynamic>);
  }

  /// Hapus dokumen proker
  Future<void> deleteDocument({
    required int programId,
    required int documentId,
  }) async {
    final uri = _uri(ApiConstants.programDocumentDetail(programId, documentId));
    final res = await http.delete(uri, headers: await _headers());
    _throwIfError(res, 'Gagal menghapus dokumen proker.');
  }

  /// Unduh berkas fisik (mengembalikan bytes atau stream)
  Future<List<int>> downloadMaterialBytes(int programId, int materialId) async {
    final uri = _uri(ApiConstants.programMaterialDownload(programId, materialId));
    final res = await http.get(uri, headers: await _headers());
    _throwIfError(res, 'Gagal mengunduh berkas materi.');
    return res.bodyBytes;
  }

  Future<List<int>> downloadDocumentBytes(int programId, int documentId) async {
    final uri = _uri(ApiConstants.programDocumentDownload(programId, documentId));
    final res = await http.get(uri, headers: await _headers());
    _throwIfError(res, 'Gagal mengunduh berkas dokumen.');
    return res.bodyBytes;
  }
}
