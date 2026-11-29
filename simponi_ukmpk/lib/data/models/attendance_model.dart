import 'package:flutter/material.dart';

/// Helper parsing int
int _parseInt(dynamic v) =>
    v is int ? v : int.tryParse(v?.toString() ?? '0') ?? 0;

/// Model sesi presensi (1 jadwal → 1 sesi)
class AttendanceSessionModel {
  final int id;
  final int scheduleId;
  final String code;
  final String qrToken;
  final String? openedAt;
  final String? closedAt;
  final String status; // Open | Closed
  final List<AttendanceModel> attendances;

  // Info jadwal (dari nested)
  final String? scheduleTitle;
  final String? scheduleDate;
  final String? programName;
  final String? divisionName;

  const AttendanceSessionModel({
    required this.id,
    required this.scheduleId,
    required this.code,
    required this.qrToken,
    this.openedAt,
    this.closedAt,
    required this.status,
    this.attendances = const [],
    this.scheduleTitle,
    this.scheduleDate,
    this.programName,
    this.divisionName,
  });

  bool get isOpen => status == 'Open';

  /// Statistik ringkasan kehadiran
  int get totalHadir => attendances.where((a) => a.status == 'Hadir').length;
  int get totalIzin => attendances.where((a) => a.status == 'Izin').length;
  int get totalSakit => attendances.where((a) => a.status == 'Sakit').length;
  int get totalAlpha => attendances.where((a) => a.status == 'Alpha').length;
  int get totalPeserta => attendances.length;

  factory AttendanceSessionModel.fromJson(Map<String, dynamic> json) {
    final schedule = json['schedule'] as Map<String, dynamic>?;
    final program = schedule?['program'] as Map<String, dynamic>?;
    final division = program?['division'] as Map<String, dynamic>?;

    final rawAttendances = json['attendances'];
    final List<AttendanceModel> attendanceList = rawAttendances is List
        ? rawAttendances
            .map((e) => AttendanceModel.fromJson(e as Map<String, dynamic>))
            .toList()
        : [];

    return AttendanceSessionModel(
      id: _parseInt(json['id']),
      scheduleId: _parseInt(json['schedule_id']),
      code: json['code'] as String? ?? '',
      qrToken: json['qr_token'] as String? ?? '',
      openedAt: json['opened_at'] as String?,
      closedAt: json['closed_at'] as String?,
      status: json['status'] as String? ?? 'Closed',
      attendances: attendanceList,
      scheduleTitle: schedule?['title'] as String?,
      scheduleDate: schedule?['date'] != null
          ? schedule!['date'].toString().split('T').first
          : null,
      programName: program?['name'] as String?,
      divisionName: division?['name'] as String?,
    );
  }
}

/// Model satu record kehadiran anggota
class AttendanceModel {
  final int id;
  final int attendanceSessionId;
  final int memberId;
  final String status; // Hadir | Izin | Sakit | Alpha
  final String? checkInAt;
  final String? method; // QR | Manual
  final String memberName;
  final String? memberNim;
  final String? memberDivision;

  const AttendanceModel({
    required this.id,
    required this.attendanceSessionId,
    required this.memberId,
    required this.status,
    this.checkInAt,
    this.method,
    required this.memberName,
    this.memberNim,
    this.memberDivision,
  });

  Color get statusColor {
    switch (status) {
      case 'Hadir':
        return Colors.green;
      case 'Izin':
        return Colors.orange;
      case 'Sakit':
        return Colors.blue;
      case 'Alpha':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  IconData get statusIcon {
    switch (status) {
      case 'Hadir':
        return Icons.check_circle;
      case 'Izin':
        return Icons.info_outline;
      case 'Sakit':
        return Icons.local_hospital_outlined;
      case 'Alpha':
        return Icons.cancel_outlined;
      default:
        return Icons.help_outline;
    }
  }

  factory AttendanceModel.fromJson(Map<String, dynamic> json) {
    final member = json['member'] as Map<String, dynamic>?;
    final memberUser = member?['user'] as Map<String, dynamic>?;
    final memberDiv = member?['division'] as Map<String, dynamic>?;

    return AttendanceModel(
      id: _parseInt(json['id']),
      attendanceSessionId: _parseInt(json['attendance_session_id']),
      memberId: _parseInt(json['member_id']),
      status: json['status'] as String? ?? 'Alpha',
      checkInAt: json['check_in_at'] as String?,
      method: json['method'] as String?,
      memberName: memberUser?['name'] as String? ??
          json['member_name'] as String? ??
          'Tidak Diketahui',
      memberNim: member?['nim'] as String? ?? json['member_nim'] as String?,
      memberDivision:
          memberDiv?['name'] as String? ?? json['member_division'] as String?,
    );
  }
}

/// Model rekapitulasi presensi per Program Kerja
class ProgramAttendanceRecapModel {
  final int programId;
  final String programName;
  final String? divisionName;
  final int totalSchedules;
  final int totalSessions;
  final AttendanceRecapSummary summary;
  final List<ScheduleSessionRecapModel> sessions;

  const ProgramAttendanceRecapModel({
    required this.programId,
    required this.programName,
    this.divisionName,
    required this.totalSchedules,
    required this.totalSessions,
    required this.summary,
    required this.sessions,
  });

  factory ProgramAttendanceRecapModel.fromJson(Map<String, dynamic> json) {
    final rawSessions = json['sessions'] as List<dynamic>? ?? [];
    final sessionsList = rawSessions
        .map((s) => ScheduleSessionRecapModel.fromJson(s as Map<String, dynamic>))
        .toList();

    return ProgramAttendanceRecapModel(
      programId: _parseInt(json['program_id']),
      programName: json['program_name'] as String? ?? 'Program Kerja',
      divisionName: json['division_name'] as String?,
      totalSchedules: _parseInt(json['total_schedules']),
      totalSessions: _parseInt(json['total_sessions']),
      summary: AttendanceRecapSummary.fromJson(
          json['summary'] as Map<String, dynamic>? ?? {}),
      sessions: sessionsList,
    );
  }
}

/// Ringkasan angka kehadiran (Hadir, Izin, Sakit, Alpha)
class AttendanceRecapSummary {
  final int hadir;
  final int izin;
  final int sakit;
  final int alpha;
  final int totalRecords;
  final double attendanceRate;

  const AttendanceRecapSummary({
    required this.hadir,
    required this.izin,
    required this.sakit,
    required this.alpha,
    required this.totalRecords,
    required this.attendanceRate,
  });

  factory AttendanceRecapSummary.fromJson(Map<String, dynamic> json) {
    return AttendanceRecapSummary(
      hadir: _parseInt(json['hadir']),
      izin: _parseInt(json['izin']),
      sakit: _parseInt(json['sakit']),
      alpha: _parseInt(json['alpha']),
      totalRecords: _parseInt(json['total_records']),
      attendanceRate: json['attendance_rate'] is num
          ? (json['attendance_rate'] as num).toDouble()
          : double.tryParse(json['attendance_rate']?.toString() ?? '0.0') ?? 0.0,
    );
  }
}

/// Model riwayat per jadwal / sesi pertemuan (Rapat Progress 1, 2, dst.)
class ScheduleSessionRecapModel {
  final int scheduleId;
  final String scheduleTitle;
  final String scheduleType;
  final String date;
  final String startTime;
  final String endTime;
  final String? location;
  final bool hasSession;
  final int? sessionId;
  final String? sessionCode;
  final String? sessionStatus;
  final int hadirCount;
  final int izinCount;
  final int sakitCount;
  final int alphaCount;
  final int totalCount;
  final List<SessionAttendanceItem> attendances;

  const ScheduleSessionRecapModel({
    required this.scheduleId,
    required this.scheduleTitle,
    required this.scheduleType,
    required this.date,
    required this.startTime,
    required this.endTime,
    this.location,
    required this.hasSession,
    this.sessionId,
    this.sessionCode,
    this.sessionStatus,
    required this.hadirCount,
    required this.izinCount,
    required this.sakitCount,
    required this.alphaCount,
    required this.totalCount,
    this.attendances = const [],
  });

  String get timeRange {
    final start = startTime.length >= 5 ? startTime.substring(0, 5) : startTime;
    final end = endTime.length >= 5 ? endTime.substring(0, 5) : endTime;
    return '$start - $end WIB';
  }

  factory ScheduleSessionRecapModel.fromJson(Map<String, dynamic> json) {
    final counts = json['counts'] as Map<String, dynamic>? ?? {};
    final rawAtts = json['attendances'] as List<dynamic>? ?? [];
    final attList = rawAtts
        .map((a) => SessionAttendanceItem.fromJson(a as Map<String, dynamic>))
        .toList();

    return ScheduleSessionRecapModel(
      scheduleId: _parseInt(json['schedule_id']),
      scheduleTitle: json['schedule_title'] as String? ?? 'Kegiatan',
      scheduleType: json['schedule_type'] as String? ?? 'Offline',
      date: json['date'] as String? ?? '',
      startTime: json['start_time'] as String? ?? '00:00',
      endTime: json['end_time'] as String? ?? '00:00',
      location: json['location'] as String?,
      hasSession: json['has_session'] == true,
      sessionId: json['session_id'] as int?,
      sessionCode: json['session_code'] as String?,
      sessionStatus: json['session_status'] as String?,
      hadirCount: _parseInt(counts['hadir']),
      izinCount: _parseInt(counts['izin']),
      sakitCount: _parseInt(counts['sakit']),
      alphaCount: _parseInt(counts['alpha']),
      totalCount: _parseInt(counts['total']),
      attendances: attList,
    );
  }
}

/// Item presensi anggota dalam sesi/jadwal tertentu
class SessionAttendanceItem {
  final int id;
  final int memberId;
  final String name;
  final String? nim;
  final String status;
  final String? checkInAt;
  final String? method;

  const SessionAttendanceItem({
    required this.id,
    required this.memberId,
    required this.name,
    this.nim,
    required this.status,
    this.checkInAt,
    this.method,
  });

  Color get statusColor {
    switch (status) {
      case 'Hadir':
        return Colors.green;
      case 'Izin':
        return Colors.orange;
      case 'Sakit':
        return Colors.blue;
      case 'Alpha':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  factory SessionAttendanceItem.fromJson(Map<String, dynamic> json) {
    return SessionAttendanceItem(
      id: _parseInt(json['id']),
      memberId: _parseInt(json['member_id']),
      name: json['name'] as String? ?? 'Tidak Diketahui',
      nim: json['nim'] as String?,
      status: json['status'] as String? ?? 'Alpha',
      checkInAt: json['check_in_at'] as String?,
      method: json['method'] as String?,
    );
  }
}
