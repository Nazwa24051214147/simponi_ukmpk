import 'package:flutter/material.dart';

class ScheduleModel {
  final int id;
  final int programId;
  final String title;
  final String? description;
  final String date;
  final String scheduleType;
  final String startTime;
  final String endTime;
  final String? location;
  final String? programName;
  final String? divisionName;
  final int? divisionId;
  final bool hasAttendanceSession;

  const ScheduleModel({
    required this.id,
    required this.programId,
    required this.title,
    this.description,
    required this.date,
    required this.scheduleType,
    required this.startTime,
    required this.endTime,
    this.location,
    this.programName,
    this.divisionName,
    this.divisionId,
    this.hasAttendanceSession = false,
  });

  String get timeRange {
    final start = startTime.length >= 5 ? startTime.substring(0, 5) : startTime;
    final end = endTime.length >= 5 ? endTime.substring(0, 5) : endTime;
    return '$start - $end WIB';
  }

  Color get typeColor {
    switch (scheduleType.toLowerCase()) {
      case 'online':
        return Colors.blue;
      case 'offline':
        return Colors.green;
      case 'hybrid':
        return Colors.purple;
      default:
        return Colors.teal;
    }
  }

  factory ScheduleModel.fromJson(Map<String, dynamic> json) {
    final prog = json['program'] as Map<String, dynamic>?;
    final div = prog?['division'] as Map<String, dynamic>?;
    final attSession = json['attendance_session'];

    return ScheduleModel(
      id: json['id'] is int ? json['id'] as int : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      programId: json['program_id'] is int
          ? json['program_id'] as int
          : int.tryParse(json['program_id']?.toString() ?? '0') ?? 0,
      title: json['title'] as String? ?? 'Kegiatan',
      description: json['description'] as String?,
      date: json['date'] != null
          ? json['date'].toString().split('T').first
          : '',
      scheduleType: json['schedule_type'] as String? ?? 'Offline',
      startTime: json['start_time'] as String? ?? '00:00',
      endTime: json['end_time'] as String? ?? '00:00',
      location: json['location'] as String?,
      programName: prog?['name'] as String?,
      divisionName: div?['name'] as String?,
      divisionId: prog?['division_id'] is int
          ? prog!['division_id'] as int
          : int.tryParse(prog?['division_id']?.toString() ?? ''),
      hasAttendanceSession: attSession != null,
    );
  }
}
