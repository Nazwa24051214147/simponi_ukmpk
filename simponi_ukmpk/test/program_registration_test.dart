import 'package:flutter_test/flutter_test.dart';
import 'package:simponi_ukmpk/data/models/program_model.dart';

void main() {
  group('Program Registration & Participant Tests', () {
    test('ProgramParticipantModel parses correctly from JSON', () {
      final json = {
        'registration_id': 101,
        'program_id': 1,
        'member_id': 2,
        'status': 'Accepted',
        'registration_type': 'Internal',
        'registered_at': '2026-11-28 20:00:00',
        'withdrawn_at': null,
        'withdrawal_reason': null,
        'user_name': 'Fitria Rahmadani',
        'user_email': 'fitria@mhs.unesa.ac.id',
        'member_nim': '25000000001',
        'member_phone': '08123456789',
        'division_name': 'Pendidikan',
      };

      final participant = ProgramParticipantModel.fromJson(json);

      expect(participant.registrationId, 101);
      expect(participant.programId, 1);
      expect(participant.memberId, 2);
      expect(participant.status, 'Accepted');
      expect(participant.isActive, isTrue);
      expect(participant.userName, 'Fitria Rahmadani');
      expect(participant.memberNim, '25000000001');
      expect(participant.divisionName, 'Pendidikan');
    });

    test('ProgramParticipantModel handles withdrawn state cleanly', () {
      final json = {
        'registration_id': 102,
        'program_id': 1,
        'member_id': 3,
        'status': 'Withdrawn',
        'registration_type': 'Internal',
        'registered_at': '2026-11-28 19:00:00',
        'withdrawn_at': '2026-11-28 20:00:00',
        'withdrawal_reason': 'Ada jadwal kuliah pengganti',
        'user_name': 'Budi Utomo',
        'member_nim': '25000000002',
      };

      final participant = ProgramParticipantModel.fromJson(json);

      expect(participant.status, 'Withdrawn');
      expect(participant.withdrawnAt, isNotNull);
      expect(participant.isActive, isFalse);
    });

    test('ProgramModel maps participants list and membersCount', () {
      final json = {
        'id': 1,
        'division_id': 2,
        'division': {'id': 2, 'name': 'Pendidikan'},
        'name': 'AKSARA 2026',
        'quota': 50,
        'status': 'Ongoing',
        'members_count': 2,
        'members': [
          {
            'id': 2,
            'nim': '25000000001',
            'user': {
              'id': 4,
              'name': 'Fitria Rahmadani',
              'email': 'fitria@mhs.unesa.ac.id',
            },
            'division': {'id': 2, 'name': 'Pendidikan'},
            'pivot': {
              'id': 10,
              'program_id': 1,
              'member_id': 2,
              'status': 'Accepted',
              'registration_type': 'Internal',
              'registered_at': '2026-11-28 10:00:00',
              'withdrawn_at': null,
            },
          },
          {
            'id': 5,
            'nim': '25080734167',
            'user': {
              'id': 6,
              'name': 'Alifa Balqis Azzahra',
              'email': 'balqis@mhs.unesa.ac.id',
            },
            'division': {'id': 4, 'name': 'PSDM'},
            'pivot': {
              'id': 11,
              'program_id': 1,
              'member_id': 5,
              'status': 'Accepted',
              'registration_type': 'Internal',
              'registered_at': '2026-11-28 11:00:00',
              'withdrawn_at': null,
            },
          },
        ],
      };

      final program = ProgramModel.fromJson(json);

      expect(program.id, 1);
      expect(program.membersCount, 2);
      expect(program.participants.length, 2);
      expect(program.participants[0].userName, 'Fitria Rahmadani');
      expect(program.participants[0].memberNim, '25000000001');
      expect(program.participants[1].userName, 'Alifa Balqis Azzahra');
      expect(program.participants[1].memberNim, '25080734167');
    });
  });
}
