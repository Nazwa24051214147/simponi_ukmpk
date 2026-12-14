import 'dart:convert';
import 'package:http/http.dart' as http;

import '../../core/constants/api_constants.dart';
import '../models/committee_model.dart';
import '../models/program_model.dart';
import 'storage_service.dart';

class ProgramService {
  final StorageService _storageService;

  ProgramService({StorageService? storageService})
      : _storageService = storageService ?? StorageService();

  Future<List<ProgramModel>> getPrograms({
    String? search,
    int? divisionId,
    String? status,
  }) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final queryParams = <String, String>{};
    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }
    if (divisionId != null && divisionId > 0) {
      queryParams['division_id'] = divisionId.toString();
    }
    if (status != null && status.isNotEmpty && status != 'Semua') {
      queryParams['status'] = status;
    }

    final uri = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programs}')
        .replace(queryParameters: queryParams.isNotEmpty ? queryParams : null);

    final response = await http.get(
      uri,
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    final dynamic body = jsonDecode(response.body);

    if (response.statusCode == 200 && body is Map<String, dynamic>) {
      final list = body['data'] as List<dynamic>? ?? [];
      return list
          .whereType<Map<String, dynamic>>()
          .map((p) => ProgramModel.fromJson(p))
          .toList();
    }

    throw Exception(_parseErrorMessage(body, 'Gagal memuat daftar program kerja.'));
  }

  Future<ProgramModel> getProgramDetail(int id) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final response = await http.get(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programDetail(id)}'),
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    final dynamic body = jsonDecode(response.body);

    if (response.statusCode == 200 && body is Map<String, dynamic>) {
      return ProgramModel.fromJson(body['data'] as Map<String, dynamic>);
    }

    throw Exception(_parseErrorMessage(body, 'Gagal memuat detail program kerja.'));
  }

  Future<ProgramModel> createProgram(Map<String, dynamic> data) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final response = await http.post(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programs}'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(data),
    );

    final dynamic body = jsonDecode(response.body);

    if (response.statusCode == 201 && body is Map<String, dynamic>) {
      return ProgramModel.fromJson(body['data'] as Map<String, dynamic>);
    }

    throw Exception(_parseErrorMessage(body, 'Gagal membuat program kerja baru.'));
  }

  Future<ProgramModel> updateProgram(int id, Map<String, dynamic> data) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final response = await http.put(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programDetail(id)}'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode(data),
    );

    final dynamic body = jsonDecode(response.body);

    if (response.statusCode == 200 && body is Map<String, dynamic>) {
      return ProgramModel.fromJson(body['data'] as Map<String, dynamic>);
    }

    throw Exception(_parseErrorMessage(body, 'Gagal memperbarui program kerja.'));
  }

  Future<void> updateProgramStatus(int id, String status) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final response = await http.patch(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programStatus(id)}'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'status': status}),
    );

    final dynamic body = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return;
    }

    throw Exception(_parseErrorMessage(body, 'Gagal mengubah status program kerja.'));
  }

  Future<void> deleteProgram(int id) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final response = await http.delete(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programDetail(id)}'),
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    final dynamic body = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return;
    }

    throw Exception(_parseErrorMessage(body, 'Gagal menghapus program kerja.'));
  }

  Future<ProgramModel> registerToProgram(int id) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final response = await http.post(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programRegister(id)}'),
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    final dynamic body = jsonDecode(response.body);

    if (response.statusCode == 200 && body is Map<String, dynamic>) {
      return ProgramModel.fromJson(body['data'] as Map<String, dynamic>);
    }

    throw Exception(_parseErrorMessage(body, 'Gagal mendaftar program kerja.'));
  }

  Future<ProgramModel> cancelRegistration(int id, {String? reason}) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final response = await http.post(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programCancelRegistration(id)}'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      }),
    );

    final dynamic body = jsonDecode(response.body);

    if (response.statusCode == 200 && body is Map<String, dynamic>) {
      return ProgramModel.fromJson(body['data'] as Map<String, dynamic>);
    }

    throw Exception(_parseErrorMessage(body, 'Gagal membatalkan pendaftaran.'));
  }

  Future<List<ProgramParticipantModel>> getProgramParticipants(int id) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final response = await http.get(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programParticipants(id)}'),
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    final dynamic body = jsonDecode(response.body);

    if (response.statusCode == 200 && body is Map<String, dynamic>) {
      final list = body['data'] as List<dynamic>? ?? [];
      return list
          .whereType<Map<String, dynamic>>()
          .map((p) => ProgramParticipantModel.fromJson(p))
          .toList();
    }

    throw Exception(_parseErrorMessage(body, 'Gagal memuat daftar pendaftar.'));
  }

  Future<ProgramModel> addProgramParticipant(
    int programId,
    int memberId,
  ) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final response = await http.post(
      Uri.parse(
        '${ApiConstants.baseUrl}${ApiConstants.programParticipants(programId)}',
      ),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'member_id': memberId}),
    );

    final dynamic body = jsonDecode(response.body);

    if ((response.statusCode == 200 || response.statusCode == 201) &&
        body is Map<String, dynamic>) {
      return ProgramModel.fromJson(body['data'] as Map<String, dynamic>);
    }

    throw Exception(
      _parseErrorMessage(body, 'Gagal menambahkan peserta ke program kerja.'),
    );
  }

  // --- KEPANITIAAN PROKER ---

  Future<CommitteeStructureModel> getCommittee(int programId) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final response = await http.get(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programCommittee(programId)}'),
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    final dynamic body = jsonDecode(response.body);

    if (response.statusCode == 200 && body is Map<String, dynamic>) {
      return CommitteeStructureModel.fromJson(body['data'] as Map<String, dynamic>);
    }

    throw Exception(_parseErrorMessage(body, 'Gagal memuat struktur kepanitiaan.'));
  }

  Future<void> addSection({
    required int programId,
    required String name,
    String? description,
  }) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final response = await http.post(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programSections(programId)}'),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'name': name.trim(),
        'description': description?.trim().isEmpty == true ? null : description?.trim(),
      }),
    );

    final dynamic body = jsonDecode(response.body);

    if (response.statusCode == 201 || response.statusCode == 200) {
      return;
    }

    throw Exception(_parseErrorMessage(body, 'Gagal menambahkan seksi kepanitiaan.'));
  }

  Future<void> updateSection({
    required int programId,
    required int sectionId,
    required String name,
    String? description,
  }) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final response = await http.put(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programSectionDetail(programId, sectionId)}'),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'name': name.trim(),
        'description': description?.trim().isEmpty == true ? null : description?.trim(),
      }),
    );

    final dynamic body = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return;
    }

    throw Exception(_parseErrorMessage(body, 'Gagal memperbarui seksi kepanitiaan.'));
  }

  Future<void> deleteSection({
    required int programId,
    required int sectionId,
  }) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final response = await http.delete(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programSectionDetail(programId, sectionId)}'),
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    final dynamic body = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return;
    }

    throw Exception(_parseErrorMessage(body, 'Gagal menghapus seksi kepanitiaan.'));
  }

  Future<void> addAssignment({
    required int programId,
    required int memberId,
    int? sectionId,
    required String assignmentName,
  }) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final response = await http.post(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programAssignments(programId)}'),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'member_id': memberId,
        'section_id': sectionId,
        'assignment_name': assignmentName.trim(),
      }),
    );

    final dynamic body = jsonDecode(response.body);

    if (response.statusCode == 201 || response.statusCode == 200) {
      return;
    }

    throw Exception(_parseErrorMessage(body, 'Gagal menambahkan anggota panitia.'));
  }

  Future<void> updateAssignment({
    required int programId,
    required int assignmentId,
    int? sectionId,
    required String assignmentName,
  }) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final response = await http.put(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programAssignmentDetail(programId, assignmentId)}'),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'section_id': sectionId,
        'assignment_name': assignmentName.trim(),
      }),
    );

    final dynamic body = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return;
    }

    throw Exception(_parseErrorMessage(body, 'Gagal memperbarui data panitia.'));
  }

  Future<void> deleteAssignment({
    required int programId,
    required int assignmentId,
  }) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final response = await http.delete(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programAssignmentDetail(programId, assignmentId)}'),
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    final dynamic body = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return;
    }

    throw Exception(_parseErrorMessage(body, 'Gagal menghapus panitia.'));
  }

  String _parseErrorMessage(dynamic body, String defaultMessage) {
    if (body is Map<String, dynamic>) {
      if (body['message'] != null) {
        return body['message'].toString();
      }
      if (body['errors'] is Map<String, dynamic>) {
        final errors = body['errors'] as Map<String, dynamic>;
        final first = errors.values.first;
        if (first is List && first.isNotEmpty) {
          return first.first.toString();
        }
      }
    }
    return defaultMessage;
  }
}
