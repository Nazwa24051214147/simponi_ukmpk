import 'dart:convert';
import 'package:http/http.dart' as http;

import '../../core/constants/api_constants.dart';
import '../models/attendance_model.dart';
import 'storage_service.dart';

class AttendanceService {
  final StorageService _storage = StorageService();

  Future<Map<String, String>> _headers() async {
    final token = await _storage.getToken();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Uri _uri(String path) => Uri.parse('${ApiConstants.baseUrl}$path');

  void _throwIfError(http.Response res, String fallback) {
    if (res.statusCode >= 200 && res.statusCode < 300) return;
    Map<String, dynamic> body = {};
    try {
      body = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {}
    final msg = body['message'] as String? ?? fallback;
    throw Exception(msg);
  }

  // ----------------------------------------------------------------
  // Ambil sesi presensi + daftar presensi untuk satu jadwal
  // GET /api/schedules/{scheduleId}/attendance-session
  // ----------------------------------------------------------------
  Future<AttendanceSessionModel?> getSession(int scheduleId) async {
    final res = await http.get(
      _uri(ApiConstants.scheduleAttendanceSession(scheduleId)),
      headers: await _headers(),
    );
    if (res.statusCode == 404) return null;
    _throwIfError(res, 'Gagal mengambil sesi presensi.');
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final data = body['data'];
    if (data == null) return null;

    // Data adalah schedule dengan nested attendance_session
    final scheduleMap = data as Map<String, dynamic>;
    final sessionMap = scheduleMap['attendance_session'] as Map<String, dynamic>?;
    if (sessionMap == null) return null;

    // Gabungkan info jadwal ke dalam session
    sessionMap['schedule'] = scheduleMap;
    return AttendanceSessionModel.fromJson(sessionMap);
  }

  // ----------------------------------------------------------------
  // Buka sesi presensi baru
  // POST /api/schedules/{scheduleId}/attendance-session
  // ----------------------------------------------------------------
  Future<AttendanceSessionModel> openSession(int scheduleId) async {
    final res = await http.post(
      _uri(ApiConstants.scheduleAttendanceSession(scheduleId)),
      headers: await _headers(),
    );
    _throwIfError(res, 'Gagal membuka sesi presensi.');
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return AttendanceSessionModel.fromJson(
        body['data'] as Map<String, dynamic>);
  }

  // ----------------------------------------------------------------
  // Toggle buka/tutup sesi presensi
  // PATCH /api/schedules/{scheduleId}/attendance-session/toggle
  // ----------------------------------------------------------------
  Future<AttendanceSessionModel> toggleSession(int scheduleId) async {
    final res = await http.patch(
      _uri(ApiConstants.scheduleAttendanceSessionToggle(scheduleId)),
      headers: await _headers(),
    );
    _throwIfError(res, 'Gagal mengubah status sesi presensi.');
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return AttendanceSessionModel.fromJson(
        body['data'] as Map<String, dynamic>);
  }

  // ----------------------------------------------------------------
  // Verifikasi kode presensi (kode 8 karakter)
  // POST /api/attendance-sessions/verify-code
  // ----------------------------------------------------------------
  Future<Map<String, dynamic>> verifyCode(String code) async {
    final res = await http.post(
      _uri(ApiConstants.verifyAttendanceCode),
      headers: await _headers(),
      body: jsonEncode({'code': code.trim().toUpperCase()}),
    );
    _throwIfError(res, 'Kode presensi tidak valid.');
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  // ----------------------------------------------------------------
  // Check-in mandiri oleh anggota
  // POST /api/attendance-sessions/{sessionId}/check-in
  // ----------------------------------------------------------------
  Future<AttendanceModel> checkIn(int sessionId) async {
    final res = await http.post(
      _uri(ApiConstants.attendanceSessionCheckIn(sessionId)),
      headers: await _headers(),
    );
    _throwIfError(res, 'Gagal melakukan presensi.');
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return AttendanceModel.fromJson(body['data'] as Map<String, dynamic>);
  }

  // ----------------------------------------------------------------
  // Ambil daftar presensi satu sesi
  // GET /api/attendance-sessions/{sessionId}/attendances
  // ----------------------------------------------------------------
  Future<List<AttendanceModel>> listAttendances(int sessionId) async {
    final res = await http.get(
      _uri(ApiConstants.sessionAttendances(sessionId)),
      headers: await _headers(),
    );
    _throwIfError(res, 'Gagal mengambil daftar presensi.');
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final list = body['data'] as List<dynamic>? ?? [];
    return list
        .map((e) => AttendanceModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  // ----------------------------------------------------------------
  // Tambah/update presensi manual untuk anggota tertentu (oleh panitia)
  // POST /api/attendance-sessions/{sessionId}/attendances
  // ----------------------------------------------------------------
  Future<AttendanceModel> storeAttendance({
    required int sessionId,
    required int memberId,
    required String status,
  }) async {
    final res = await http.post(
      _uri(ApiConstants.sessionAttendances(sessionId)),
      headers: await _headers(),
      body: jsonEncode({'member_id': memberId, 'status': status}),
    );
    _throwIfError(res, 'Gagal menyimpan presensi.');
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return AttendanceModel.fromJson(body['data'] as Map<String, dynamic>);
  }

  // ----------------------------------------------------------------
  // Update status presensi satu anggota
  // PATCH /api/attendance-sessions/{sessionId}/attendances/{attendanceId}
  // ----------------------------------------------------------------
  Future<AttendanceModel> updateAttendance({
    required int sessionId,
    required int attendanceId,
    required String status,
  }) async {
    final res = await http.patch(
      _uri(ApiConstants.sessionAttendanceDetail(sessionId, attendanceId)),
      headers: await _headers(),
      body: jsonEncode({'status': status}),
    );
    _throwIfError(res, 'Gagal memperbarui status presensi.');
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return AttendanceModel.fromJson(body['data'] as Map<String, dynamic>);
  }

  // ----------------------------------------------------------------
  // Ambil rekapitulasi presensi seluruh jadwal/sesi per Program Kerja
  // GET /api/programs/{programId}/attendance-recap
  // ----------------------------------------------------------------
  Future<ProgramAttendanceRecapModel> getProgramRecap(int programId) async {
    final res = await http.get(
      _uri(ApiConstants.programAttendanceRecap(programId)),
      headers: await _headers(),
    );
    _throwIfError(res, 'Gagal mengambil rekap presensi program kerja.');
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    return ProgramAttendanceRecapModel.fromJson(
        body['data'] as Map<String, dynamic>);
  }
}
