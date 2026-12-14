import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class ProgramParticipantModel {
  final int registrationId;
  final int programId;
  final int memberId;
  final String status;
  final String registrationType;
  final String? registeredAt;
  final String? withdrawnAt;
  final String? withdrawalReason;
  final String userName;
  final String? userEmail;
  final String memberNim;
  final String? memberPhone;
  final String? divisionName;

  const ProgramParticipantModel({
    required this.registrationId,
    required this.programId,
    required this.memberId,
    required this.status,
    required this.registrationType,
    this.registeredAt,
    this.withdrawnAt,
    this.withdrawalReason,
    required this.userName,
    this.userEmail,
    required this.memberNim,
    this.memberPhone,
    this.divisionName,
  });

  bool get isActive =>
      withdrawnAt == null &&
      !['Ditolak', 'Dibatalkan', 'Rejected', 'Cancelled', 'Withdrawn']
          .contains(status);

  factory ProgramParticipantModel.fromJson(Map<String, dynamic> json) {
    final pivot = json['pivot'] as Map<String, dynamic>?;
    final user = json['user'] as Map<String, dynamic>?;
    final division = json['division'] as Map<String, dynamic>?;

    final regId = json['registration_id'] is int
        ? json['registration_id'] as int
        : (pivot?['id'] is int
            ? pivot!['id'] as int
            : int.tryParse(json['registration_id']?.toString() ??
                    pivot?['id']?.toString() ??
                    '') ??
                0);

    final progId = json['program_id'] is int
        ? json['program_id'] as int
        : (pivot?['program_id'] is int
            ? pivot!['program_id'] as int
            : int.tryParse(json['program_id']?.toString() ??
                    pivot?['program_id']?.toString() ??
                    '') ??
                0);

    final memId = json['member_id'] is int
        ? json['member_id'] as int
        : (json['id'] is int
            ? json['id'] as int
            : (pivot?['member_id'] is int
                ? pivot!['member_id'] as int
                : int.tryParse(json['member_id']?.toString() ??
                        json['id']?.toString() ??
                        pivot?['member_id']?.toString() ??
                        '') ??
                    0));

    final st = json['status']?.toString() ??
        pivot?['status']?.toString() ??
        'Accepted';

    final regType = json['registration_type']?.toString() ??
        pivot?['registration_type']?.toString() ??
        'Internal';

    final regAt = json['registered_at']?.toString() ??
        pivot?['registered_at']?.toString();

    final withAt = json['withdrawn_at']?.toString() ??
        pivot?['withdrawn_at']?.toString();

    final withReason = json['withdrawal_reason']?.toString() ??
        pivot?['withdrawal_reason']?.toString();

    final uName = json['user_name']?.toString() ??
        user?['name']?.toString() ??
        json['name']?.toString() ??
        'Anggota';

    final uEmail = json['user_email']?.toString() ?? user?['email']?.toString();

    final mNim = json['member_nim']?.toString() ??
        json['nim']?.toString() ??
        '-';

    final mPhone = json['member_phone']?.toString() ??
        json['phone']?.toString();

    final divName = json['division_name']?.toString() ??
        division?['name']?.toString();

    return ProgramParticipantModel(
      registrationId: regId,
      programId: progId,
      memberId: memId,
      status: st,
      registrationType: regType,
      registeredAt: regAt,
      withdrawnAt: withAt,
      withdrawalReason: withReason,
      userName: uName,
      userEmail: uEmail,
      memberNim: mNim,
      memberPhone: mPhone,
      divisionName: divName,
    );
  }
}

class ProgramModel {
  final int id;
  final int divisionId;
  final String divisionName;
  final int? picId;
  final String? picName;
  final String? picNim;
  final String name;
  final String? description;
  final int? quota;
  final String registrationType;
  final String? registrationStart;
  final String? registrationEnd;
  final String? startDate;
  final String? endDate;
  final String? location;
  final String status;
  final int membersCount;
  final int committeeCount;
  final int schedulesCount;
  final List<ProgramParticipantModel> participants;

  ProgramModel({
    required this.id,
    required this.divisionId,
    required this.divisionName,
    this.picId,
    this.picName,
    this.picNim,
    required this.name,
    this.description,
    this.quota,
    this.registrationType = 'Internal',
    this.registrationStart,
    this.registrationEnd,
    this.startDate,
    this.endDate,
    this.location,
    this.status = 'Planned',
    this.membersCount = 0,
    this.committeeCount = 0,
    this.schedulesCount = 0,
    this.participants = const [],
  });

  String get statusLabel {
    switch (status) {
      case 'Preparation':
        return 'Persiapan';
      case 'Ongoing':
        return 'Berlangsung';
      case 'Completed':
        return 'Selesai';
      case 'Cancelled':
        return 'Dibatalkan';
      case 'Planned':
      default:
        return 'Perencanaan';
    }
  }

  Color get statusColor {
    switch (status) {
      case 'Preparation':
        return AppTheme.teal;
      case 'Ongoing':
        return Colors.green.shade700;
      case 'Completed':
        return AppTheme.deepNavy;
      case 'Cancelled':
        return AppTheme.softTerracotta;
      case 'Planned':
      default:
        return Colors.blueGrey;
    }
  }

  factory ProgramModel.fromJson(Map<String, dynamic> json) {
    final division = json['division'] as Map<String, dynamic>?;
    final pic = json['pic'] as Map<String, dynamic>?;
    final picUser = pic?['user'] as Map<String, dynamic>?;

    final rawMembers = json['members'] as List<dynamic>? ?? [];
    final participantsList = rawMembers
        .whereType<Map<String, dynamic>>()
        .map((m) => ProgramParticipantModel.fromJson(m))
        .toList();

    return ProgramModel(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      divisionId: json['division_id'] is int
          ? json['division_id'] as int
          : int.tryParse(json['division_id']?.toString() ?? '0') ?? 0,
      divisionName: division?['name']?.toString() ?? 'Divisi',
      picId: json['pic_id'] is int
          ? json['pic_id'] as int
          : int.tryParse(json['pic_id']?.toString() ?? ''),
      picName: picUser?['name']?.toString(),
      picNim: pic?['nim']?.toString(),
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      quota: json['quota'] is int
          ? json['quota'] as int
          : int.tryParse(json['quota']?.toString() ?? ''),
      registrationType: json['registration_type']?.toString() ?? 'Internal',
      registrationStart: json['registration_start']?.toString(),
      registrationEnd: json['registration_end']?.toString(),
      startDate: json['start_date']?.toString(),
      endDate: json['end_date']?.toString(),
      location: json['location']?.toString(),
      status: json['status']?.toString() ?? 'Planned',
      membersCount: json['members_count'] is int
          ? json['members_count'] as int
          : (int.tryParse(json['members_count']?.toString() ?? '') ??
              participantsList.where((p) => p.isActive).length),
      committeeCount: json['committee_count'] is int
          ? json['committee_count'] as int
          : int.tryParse(json['committee_count']?.toString() ?? '0') ?? 0,
      schedulesCount: int.tryParse(
            json['schedules_count']?.toString() ?? '0',
          ) ??
          0,
      participants: participantsList,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'division_id': divisionId,
      'pic_id': picId,
      'name': name,
      'description': description,
      'quota': quota,
      'registration_type': registrationType,
      'registration_start': registrationStart,
      'registration_end': registrationEnd,
      'start_date': startDate,
      'end_date': endDate,
      'location': location,
      'status': status,
    };
  }
}
