import 'package:flutter_test/flutter_test.dart';
import 'package:simponi_ukmpk/data/models/committee_model.dart';

void main() {
  group('Committee Feature Models Test', () {
    test('CommitteeMemberModel parses correctly from json', () {
      final json = {
        'id': 10,
        'member_id': 3,
        'name': 'Saskia Nuraini Novayanti',
        'nim': '24000000002',
        'phone': '081234567890',
        'division': 'Pendidikan',
        'position': 'Kepala Divisi',
        'role_title': 'Steering Committee (SC)',
        'is_automatic': true,
      };

      final model = CommitteeMemberModel.fromJson(json);

      expect(model.assignmentId, 10);
      expect(model.memberId, 3);
      expect(model.name, 'Saskia Nuraini Novayanti');
      expect(model.nim, '24000000002');
      expect(model.divisionName, 'Pendidikan');
      expect(model.isAutomatic, isTrue);
      expect(model.isCoordinator, isFalse);
    });

    test('SectionModel maps assignments, coordinators, and members cleanly', () {
      final json = {
        'id': 1,
        'program_id': 5,
        'name': 'Acara',
        'description': 'Mengatur susunan kegiatan',
        'total_members': 2,
        'assignments': [
          {
            'id': 101,
            'member_id': 2,
            'name': 'Fitria Rahmadani',
            'nim': '25000000001',
            'assignment_name': 'Koordinator Acara',
            'is_coordinator': true,
          },
          {
            'id': 102,
            'member_id': 5,
            'name': 'Alifa Balqis Azzahra',
            'nim': '25000000004',
            'assignment_name': 'Anggota Sie',
            'is_coordinator': false,
          },
        ],
      };

      final section = SectionModel.fromJson(json);

      expect(section.id, 1);
      expect(section.name, 'Acara');
      expect(section.assignments.length, 2);
      expect(section.coordinators.length, 1);
      expect(section.coordinators.first.name, 'Fitria Rahmadani');
      expect(section.members.length, 1);
      expect(section.members.first.name, 'Alifa Balqis Azzahra');
    });

    test('CommitteeStructureModel parses complete committee hierarchy', () {
      final json = {
        'program_id': 5,
        'program_name': 'AKSARA 2026',
        'division_name': 'Pendidikan',
        'total_committee_count': 3,
        'steering_committee': [
          {
            'member_id': 3,
            'name': 'Saskia Nuraini',
            'role_title': 'Steering Committee (SC)',
            'is_automatic': true,
          }
        ],
        'person_in_charge': {
          'member_id': 2,
          'name': 'Fitria Rahmadani',
          'nim': '25000000001',
          'role_title': 'Ketua Pelaksana (PIC)',
        },
        'sections': [
          {
            'id': 1,
            'program_id': 5,
            'name': 'Humas',
            'assignments': [],
          }
        ],
        'general_assignments': [],
      };

      final structure = CommitteeStructureModel.fromJson(json);

      expect(structure.programId, 5);
      expect(structure.programName, 'AKSARA 2026');
      expect(structure.divisionName, 'Pendidikan');
      expect(structure.steeringCommittee.length, 1);
      expect(structure.steeringCommittee.first.isAutomatic, isTrue);
      expect(structure.pic, isNotNull);
      expect(structure.pic!.name, 'Fitria Rahmadani');
      expect(structure.sections.length, 1);
      expect(structure.sections.first.name, 'Humas');
      expect(structure.totalCommitteeCount, 3);
    });
  });
}
