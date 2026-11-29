import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simponi_ukmpk/data/models/attendance_model.dart';

void main() {
  group('Attendance Feature Models Test', () {
    test('AttendanceModel parses correctly from json', () {
      final json = {
        'id': 1,
        'attendance_session_id': 10,
        'member_id': 5,
        'status': 'Hadir',
        'check_in_at': '2026-11-29T08:30:00Z',
        'method': 'QR',
        'member': {
          'nim': '12345678',
          'user': {'name': 'Budi Santoso'},
          'division': {'name': 'Kestari'},
        },
      };

      final model = AttendanceModel.fromJson(json);

      expect(model.id, 1);
      expect(model.attendanceSessionId, 10);
      expect(model.memberId, 5);
      expect(model.status, 'Hadir');
      expect(model.method, 'QR');
      expect(model.memberName, 'Budi Santoso');
      expect(model.memberNim, '12345678');
      expect(model.memberDivision, 'Kestari');
      expect(model.statusColor, Colors.green);
      expect(model.statusIcon, Icons.check_circle);
    });

    test('AttendanceModel status fallback and alternative colors', () {
      final izin = AttendanceModel(
        id: 2,
        attendanceSessionId: 10,
        memberId: 6,
        status: 'Izin',
        memberName: 'Siti',
        memberNim: '12345679',
        memberDivision: 'Humas',
      );
      expect(izin.statusColor, Colors.orange);
      expect(izin.statusIcon, Icons.info_outline);

      final sakit = AttendanceModel(
        id: 3,
        attendanceSessionId: 10,
        memberId: 7,
        status: 'Sakit',
        memberName: 'Ahmad',
        memberNim: '12345680',
        memberDivision: 'Litbang',
      );
      expect(sakit.statusColor, Colors.blue);
      expect(sakit.statusIcon, Icons.local_hospital_outlined);

      final alpha = AttendanceModel(
        id: 4,
        attendanceSessionId: 10,
        memberId: 8,
        status: 'Alpha',
        memberName: 'Doni',
        memberNim: '12345681',
        memberDivision: 'Kestari',
      );
      expect(alpha.statusColor, Colors.red);
      expect(alpha.statusIcon, Icons.cancel_outlined);
    });

    test('AttendanceSessionModel calculates statistics correctly', () {
      final json = {
        'id': 10,
        'schedule_id': 20,
        'code': 'TESTCODE',
        'qr_token': 'uuid-qr-token',
        'status': 'Open',
        'schedule': {
          'title': 'Rapat Pleno 1',
          'date': '2026-11-29',
          'program': {
            'name': 'Donor Darah Akbar',
            'division': {'name': 'Pengabdian Masyarakat'},
          },
        },
        'attendances': [
          {
            'id': 1,
            'attendance_session_id': 10,
            'member_id': 1,
            'status': 'Hadir',
            'member_name': 'Peserta 1',
          },
          {
            'id': 2,
            'attendance_session_id': 10,
            'member_id': 2,
            'status': 'Hadir',
            'member_name': 'Peserta 2',
          },
          {
            'id': 3,
            'attendance_session_id': 10,
            'member_id': 3,
            'status': 'Izin',
            'member_name': 'Peserta 3',
          },
          {
            'id': 4,
            'attendance_session_id': 10,
            'member_id': 4,
            'status': 'Sakit',
            'member_name': 'Peserta 4',
          },
          {
            'id': 5,
            'attendance_session_id': 10,
            'member_id': 5,
            'status': 'Alpha',
            'member_name': 'Peserta 5',
          },
        ],
      };

      final session = AttendanceSessionModel.fromJson(json);

      expect(session.id, 10);
      expect(session.scheduleId, 20);
      expect(session.code, 'TESTCODE');
      expect(session.isOpen, isTrue);
      expect(session.scheduleTitle, 'Rapat Pleno 1');
      expect(session.programName, 'Donor Darah Akbar');
      expect(session.divisionName, 'Pengabdian Masyarakat');

      expect(session.totalPeserta, 5);
      expect(session.totalHadir, 2);
      expect(session.totalIzin, 1);
      expect(session.totalSakit, 1);
      expect(session.totalAlpha, 1);
    });

    test('ProgramAttendanceRecapModel parses complete recap and sessions history correctly', () {
      final json = {
        'program_id': 15,
        'program_name': 'Pelatihan Relawan Baru',
        'division_name': 'Diklat',
        'total_schedules': 3,
        'total_sessions': 2,
        'summary': {
          'hadir': 8,
          'izin': 1,
          'sakit': 1,
          'alpha': 2,
          'total_records': 12,
          'attendance_rate': 66.7,
        },
        'sessions': [
          {
            'schedule_id': 101,
            'schedule_title': 'Rapat Progress 1',
            'schedule_type': 'Offline',
            'date': '2026-11-20',
            'start_time': '09:00',
            'end_time': '11:00',
            'location': 'Ruang Rapat UKMPK',
            'has_session': true,
            'session_id': 50,
            'session_code': 'PROG1XYZ',
            'session_status': 'Closed',
            'counts': {
              'hadir': 4,
              'izin': 1,
              'sakit': 0,
              'alpha': 1,
              'total': 6,
            },
            'attendances': [
              {
                'id': 1,
                'member_id': 10,
                'name': 'Peserta A',
                'nim': '1111',
                'status': 'Hadir',
                'check_in_at': '2026-11-20T09:05:00Z',
                'method': 'QR',
              },
            ],
          },
          {
            'schedule_id': 102,
            'schedule_title': 'Rapat Progress 2',
            'schedule_type': 'Online',
            'date': '2026-11-25',
            'start_time': '19:00',
            'end_time': '21:00',
            'location': 'Google Meet',
            'has_session': false,
            'session_id': null,
            'session_code': null,
            'session_status': null,
            'counts': {
              'hadir': 0,
              'izin': 0,
              'sakit': 0,
              'alpha': 0,
              'total': 0,
            },
            'attendances': [],
          },
        ],
      };

      final recap = ProgramAttendanceRecapModel.fromJson(json);

      expect(recap.programId, 15);
      expect(recap.programName, 'Pelatihan Relawan Baru');
      expect(recap.divisionName, 'Diklat');
      expect(recap.totalSchedules, 3);
      expect(recap.totalSessions, 2);

      // Summary
      expect(recap.summary.hadir, 8);
      expect(recap.summary.izin, 1);
      expect(recap.summary.sakit, 1);
      expect(recap.summary.alpha, 2);
      expect(recap.summary.totalRecords, 12);
      expect(recap.summary.attendanceRate, 66.7);

      // Sessions
      expect(recap.sessions.length, 2);
      final s1 = recap.sessions[0];
      expect(s1.scheduleId, 101);
      expect(s1.scheduleTitle, 'Rapat Progress 1');
      expect(s1.hasSession, isTrue);
      expect(s1.sessionCode, 'PROG1XYZ');
      expect(s1.sessionStatus, 'Closed');
      expect(s1.hadirCount, 4);
      expect(s1.attendances.length, 1);
      expect(s1.attendances[0].name, 'Peserta A');
      expect(s1.attendances[0].status, 'Hadir');

      final s2 = recap.sessions[1];
      expect(s2.scheduleId, 102);
      expect(s2.scheduleTitle, 'Rapat Progress 2');
      expect(s2.hasSession, isFalse);
    });
  });
}
