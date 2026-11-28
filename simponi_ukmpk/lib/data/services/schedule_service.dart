import 'dart:convert';
import 'package:http/http.dart' as http;

import '../../core/constants/api_constants.dart';
import '../models/schedule_model.dart';
import 'storage_service.dart';

class ScheduleService {
  final StorageService _storageService;

  ScheduleService({StorageService? storageService})
      : _storageService = storageService ?? StorageService();

  Future<List<ScheduleModel>> getSchedules({
    int? programId,
    String? search,
    String? date,
    int? month,
    int? year,
    bool myDivisionOnly = false,
  }) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final queryParams = <String, String>{};
    if (programId != null && programId > 0) {
      queryParams['program_id'] = programId.toString();
    }
    if (search != null && search.trim().isNotEmpty) {
      queryParams['search'] = search.trim();
    }
    if (date != null && date.trim().isNotEmpty) {
      queryParams['date'] = date.trim();
    }
    if (month != null && month > 0) {
      queryParams['month'] = month.toString();
    }
    if (year != null && year > 0) {
      queryParams['year'] = year.toString();
    }
    if (myDivisionOnly) {
      queryParams['my_division_only'] = '1';
    }

    final uri = Uri.parse('${ApiConstants.baseUrl}${ApiConstants.schedules}')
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
          .map((s) => ScheduleModel.fromJson(s))
          .toList();
    }

    throw Exception(_parseErrorMessage(body, 'Gagal memuat daftar jadwal kegiatan.'));
  }

  Future<List<ScheduleModel>> getProgramSchedules(int programId) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final response = await http.get(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programSchedules(programId)}'),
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
          .map((s) => ScheduleModel.fromJson(s))
          .toList();
    }

    throw Exception(_parseErrorMessage(body, 'Gagal memuat jadwal program kerja.'));
  }

  Future<ScheduleModel> createSchedule({
    required int programId,
    required String title,
    String? description,
    required String date,
    required String scheduleType,
    required String startTime,
    required String endTime,
    String? location,
  }) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final response = await http.post(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programSchedules(programId)}'),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'title': title.trim(),
        'description': description?.trim().isEmpty == true ? null : description?.trim(),
        'date': date,
        'schedule_type': scheduleType,
        'start_time': startTime,
        'end_time': endTime,
        'location': location?.trim().isEmpty == true ? null : location?.trim(),
      }),
    );

    final dynamic body = jsonDecode(response.body);

    if (response.statusCode == 201 && body is Map<String, dynamic>) {
      return ScheduleModel.fromJson(body['data'] as Map<String, dynamic>);
    }

    throw Exception(_parseErrorMessage(body, 'Gagal menambahkan jadwal kegiatan.'));
  }

  Future<ScheduleModel> updateSchedule({
    required int programId,
    required int scheduleId,
    required String title,
    String? description,
    required String date,
    required String scheduleType,
    required String startTime,
    required String endTime,
    String? location,
  }) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final response = await http.put(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programScheduleDetail(programId, scheduleId)}'),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'title': title.trim(),
        'description': description?.trim().isEmpty == true ? null : description?.trim(),
        'date': date,
        'schedule_type': scheduleType,
        'start_time': startTime,
        'end_time': endTime,
        'location': location?.trim().isEmpty == true ? null : location?.trim(),
      }),
    );

    final dynamic body = jsonDecode(response.body);

    if (response.statusCode == 200 && body is Map<String, dynamic>) {
      return ScheduleModel.fromJson(body['data'] as Map<String, dynamic>);
    }

    throw Exception(_parseErrorMessage(body, 'Gagal memperbarui jadwal kegiatan.'));
  }

  Future<void> deleteSchedule({
    required int programId,
    required int scheduleId,
  }) async {
    final token = await _storageService.getToken();
    if (token == null) {
      throw Exception('Sesi tidak ditemukan. Silakan login kembali.');
    }

    final response = await http.delete(
      Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programScheduleDetail(programId, scheduleId)}'),
      headers: {
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    final dynamic body = jsonDecode(response.body);

    if (response.statusCode == 200) {
      return;
    }

    throw Exception(_parseErrorMessage(body, 'Gagal menghapus jadwal kegiatan.'));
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
