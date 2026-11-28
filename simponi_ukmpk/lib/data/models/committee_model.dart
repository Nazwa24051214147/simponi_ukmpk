class CommitteeMemberModel {
  final int? assignmentId;
  final int memberId;
  final String name;
  final String? nim;
  final String? phone;
  final String? divisionName;
  final String? position;
  final String roleTitle;
  final bool isCoordinator;
  final bool isAutomatic;

  const CommitteeMemberModel({
    this.assignmentId,
    required this.memberId,
    required this.name,
    this.nim,
    this.phone,
    this.divisionName,
    this.position,
    required this.roleTitle,
    this.isCoordinator = false,
    this.isAutomatic = false,
  });

  factory CommitteeMemberModel.fromJson(Map<String, dynamic> json) {
    return CommitteeMemberModel(
      assignmentId: json['id'] is int ? json['id'] as int : int.tryParse(json['id']?.toString() ?? ''),
      memberId: json['member_id'] is int
          ? json['member_id'] as int
          : int.tryParse(json['member_id']?.toString() ?? '0') ?? 0,
      name: json['name'] as String? ?? 'Anggota',
      nim: json['nim'] as String?,
      phone: json['phone'] as String?,
      divisionName: json['division'] as String?,
      position: json['position'] as String?,
      roleTitle: json['role_title'] as String? ?? json['assignment_name'] as String? ?? 'Panitia',
      isCoordinator: json['is_coordinator'] == true ||
          (json['assignment_name']?.toString().toLowerCase().contains('koordinator') ?? false),
      isAutomatic: json['is_automatic'] == true,
    );
  }
}

class SectionModel {
  final int id;
  final int programId;
  final String name;
  final String? description;
  final List<CommitteeMemberModel> assignments;
  final List<CommitteeMemberModel> coordinators;
  final List<CommitteeMemberModel> members;
  final int totalMembers;

  const SectionModel({
    required this.id,
    required this.programId,
    required this.name,
    this.description,
    this.assignments = const [],
    this.coordinators = const [],
    this.members = const [],
    this.totalMembers = 0,
  });

  factory SectionModel.fromJson(Map<String, dynamic> json) {
    final allAssignments = (json['assignments'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map((a) => CommitteeMemberModel.fromJson(a))
        .toList();

    final coords = (json['coordinators'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map((a) => CommitteeMemberModel.fromJson(a))
        .toList();

    final mems = (json['members'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map((a) => CommitteeMemberModel.fromJson(a))
        .toList();

    return SectionModel(
      id: json['id'] is int ? json['id'] as int : int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      programId: json['program_id'] is int
          ? json['program_id'] as int
          : int.tryParse(json['program_id']?.toString() ?? '0') ?? 0,
      name: json['name'] as String? ?? 'Seksi',
      description: json['description'] as String?,
      assignments: allAssignments,
      coordinators: coords.isNotEmpty ? coords : allAssignments.where((a) => a.isCoordinator).toList(),
      members: mems.isNotEmpty ? mems : allAssignments.where((a) => !a.isCoordinator).toList(),
      totalMembers: json['total_members'] is int
          ? json['total_members'] as int
          : (allAssignments.isNotEmpty ? allAssignments.length : 0),
    );
  }
}

class CommitteeStructureModel {
  final int programId;
  final String programName;
  final String? divisionName;
  final List<CommitteeMemberModel> steeringCommittee;
  final CommitteeMemberModel? pic;
  final List<SectionModel> sections;
  final List<CommitteeMemberModel> generalAssignments;
  final int totalCommitteeCount;

  const CommitteeStructureModel({
    required this.programId,
    required this.programName,
    this.divisionName,
    this.steeringCommittee = const [],
    this.pic,
    this.sections = const [],
    this.generalAssignments = const [],
    this.totalCommitteeCount = 0,
  });

  factory CommitteeStructureModel.fromJson(Map<String, dynamic> json) {
    final scList = (json['steering_committee'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map((m) => CommitteeMemberModel.fromJson(m))
        .toList();

    final picJson = json['person_in_charge'] as Map<String, dynamic>?;
    final picModel = picJson != null ? CommitteeMemberModel.fromJson(picJson) : null;

    final secList = (json['sections'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map((s) => SectionModel.fromJson(s))
        .toList();

    final genList = (json['general_assignments'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map((g) => CommitteeMemberModel.fromJson(g))
        .toList();

    return CommitteeStructureModel(
      programId: json['program_id'] is int
          ? json['program_id'] as int
          : int.tryParse(json['program_id']?.toString() ?? '0') ?? 0,
      programName: json['program_name'] as String? ?? '',
      divisionName: json['division_name'] as String?,
      steeringCommittee: scList,
      pic: picModel,
      sections: secList,
      generalAssignments: genList,
      totalCommitteeCount: json['total_committee_count'] is int
          ? json['total_committee_count'] as int
          : (scList.length + (picModel != null ? 1 : 0) + genList.length),
    );
  }
}
