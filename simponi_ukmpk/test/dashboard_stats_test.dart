import 'package:flutter_test/flutter_test.dart';
import 'package:simponi_ukmpk/data/services/dashboard_service.dart';

void main() {
  group('AdminDashboardStats Tests', () {
    test('AdminDashboardStats parses all fields correctly from JSON', () {
      final json = {
        'total_accounts': 12,
        'active_accounts': 10,
        'inactive_accounts': 2,
        'total_divisions': 7,
        'total_programs': 4,
        'recent_accounts': [
          {
            'id': 1,
            'name': 'Budi Santoso',
            'email': 'budi@unesa.ac.id',
            'is_active': true,
            'roles': [
              {'id': 1, 'name': 'admin'},
            ],
          },
        ],
      };

      final stats = AdminDashboardStats.fromJson(json);

      expect(stats.totalAccounts, 12);
      expect(stats.activeAccounts, 10);
      expect(stats.inactiveAccounts, 2);
      expect(stats.totalDivisions, 7);
      expect(stats.totalPrograms, 4);
      expect(stats.recentAccounts.length, 1);
      expect(stats.recentAccounts.first['name'], 'Budi Santoso');
      expect(stats.recentAccounts.first['role'], 'admin');
    });

    test('AdminDashboardStats handles string numbers cleanly', () {
      final json = {
        'total_accounts': '15',
        'active_accounts': '14',
        'inactive_accounts': '1',
        'total_divisions': '7',
        'total_programs': '3',
        'recent_accounts': [],
      };

      final stats = AdminDashboardStats.fromJson(json);

      expect(stats.totalAccounts, 15);
      expect(stats.activeAccounts, 14);
      expect(stats.inactiveAccounts, 1);
      expect(stats.totalDivisions, 7);
      expect(stats.totalPrograms, 3);
    });

    test('AdminDashboardStats.empty initializes with zeroes and empty lists', () {
      final empty = AdminDashboardStats.empty();

      expect(empty.totalAccounts, 0);
      expect(empty.activeAccounts, 0);
      expect(empty.inactiveAccounts, 0);
      expect(empty.totalDivisions, 0);
      expect(empty.totalPrograms, 0);
      expect(empty.recentAccounts, isEmpty);
    });
  });
}
