import 'dart:convert';
import 'package:http/http.dart' as http;

import '../../core/constants/api_constants.dart';
import 'storage_service.dart';

class AdminDashboardStats {
  final int totalAccounts;
  final int activeAccounts;
  final int inactiveAccounts;
  final int totalDivisions;
  final int totalPrograms;
  final List<Map<String, dynamic>> recentAccounts;

  AdminDashboardStats({
    required this.totalAccounts,
    required this.activeAccounts,
    required this.inactiveAccounts,
    required this.totalDivisions,
    required this.totalPrograms,
    required this.recentAccounts,
  });

  factory AdminDashboardStats.empty() {
    return AdminDashboardStats(
      totalAccounts: 0,
      activeAccounts: 0,
      inactiveAccounts: 0,
      totalDivisions: 0,
      totalPrograms: 0,
      recentAccounts: [],
    );
  }

  factory AdminDashboardStats.fromJson(Map<String, dynamic> json) {
    final rawRecent = json['recent_accounts'] as List<dynamic>? ?? [];
    final List<Map<String, dynamic>> recent = [];

    for (final item in rawRecent) {
      if (item is Map<String, dynamic>) {
        final roles = item['roles'] as List<dynamic>?;
        final roleName = roles
                ?.map((r) => r is Map ? r['name'] : r.toString())
                .firstOrNull ??
            'anggota';

        recent.add({
          'id': item['id'],
          'name': item['name'] ?? '',
          'email': item['email'] ?? '',
          'is_active': item['is_active'] == true || item['is_active'] == 1,
          'profile_photo': item['profile_photo'],
          'role': roleName,
        });
      }
    }

    return AdminDashboardStats(
      totalAccounts: json['total_accounts'] is int
          ? json['total_accounts'] as int
          : int.tryParse(json['total_accounts']?.toString() ?? '') ?? 0,
      activeAccounts: json['active_accounts'] is int
          ? json['active_accounts'] as int
          : int.tryParse(json['active_accounts']?.toString() ?? '') ?? 0,
      inactiveAccounts: json['inactive_accounts'] is int
          ? json['inactive_accounts'] as int
          : int.tryParse(json['inactive_accounts']?.toString() ?? '') ?? 0,
      totalDivisions: json['total_divisions'] is int
          ? json['total_divisions'] as int
          : int.tryParse(json['total_divisions']?.toString() ?? '') ?? 0,
      totalPrograms: json['total_programs'] is int
          ? json['total_programs'] as int
          : int.tryParse(json['total_programs']?.toString() ?? '') ?? 0,
      recentAccounts: recent,
    );
  }
}

class DashboardService {
  final StorageService _storageService;

  DashboardService({StorageService? storageService})
      : _storageService = storageService ?? StorageService();

  Future<AdminDashboardStats> getAdminStats() async {
    final token = await _storageService.getToken();
    if (token == null) {
      return AdminDashboardStats.empty();
    }

    final headers = {
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };

    // 1. Coba panggil dedicated endpoint dashboard admin
    try {
      final response = await http.get(
        Uri.parse('${ApiConstants.baseUrl}${ApiConstants.adminDashboard}'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final dynamic body = jsonDecode(response.body);
        if (body is Map<String, dynamic> &&
            body['data'] is Map<String, dynamic>) {
          return AdminDashboardStats.fromJson(
            body['data'] as Map<String, dynamic>,
          );
        }
      }
    } catch (_) {
      // Jika terjadi kendala jaringan pada endpoint dashboard, lanjutkan ke fallback agregasi
    }

    // 2. Fallback agregasi dinamis via endpoint standar tanpa bias pagination
    try {
      final futures = await Future.wait([
        http.get(
          Uri.parse(
            '${ApiConstants.baseUrl}${ApiConstants.adminAccounts}?per_page=100',
          ),
          headers: headers,
        ),
        http.get(
          Uri.parse('${ApiConstants.baseUrl}${ApiConstants.divisions}'),
          headers: headers,
        ),
        http.get(
          Uri.parse('${ApiConstants.baseUrl}${ApiConstants.programs}'),
          headers: headers,
        ),
      ]);

      final accountsRes = futures[0];
      final divisionsRes = futures[1];
      final programsRes = futures[2];

      int totalAccounts = 0;
      int activeAccounts = 0;
      int inactiveAccounts = 0;
      final List<Map<String, dynamic>> recentAccounts = [];

      if (accountsRes.statusCode == 200) {
        final dynamic body = jsonDecode(accountsRes.body);
        if (body is Map<String, dynamic> &&
            body['data'] is Map<String, dynamic>) {
          final data = body['data'] as Map<String, dynamic>;
          totalAccounts = data['total'] is int
              ? data['total'] as int
              : int.tryParse(data['total']?.toString() ?? '') ?? 0;

          final lastPage = data['last_page'] is int
              ? data['last_page'] as int
              : int.tryParse(data['last_page']?.toString() ?? '') ?? 1;

          void processPageItems(List<dynamic> list) {
            for (final item in list) {
              if (item is Map<String, dynamic>) {
                final isActive =
                    item['is_active'] == true || item['is_active'] == 1;
                if (isActive) {
                  activeAccounts++;
                } else {
                  inactiveAccounts++;
                }

                if (recentAccounts.length < 5) {
                  final roles = item['roles'] as List<dynamic>?;
                  recentAccounts.add({
                    'id': item['id'],
                    'name': item['name'] ?? '',
                    'email': item['email'] ?? '',
                    'is_active': isActive,
                    'profile_photo': item['profile_photo'],
                    'role': roles
                            ?.map((r) => r is Map ? r['name'] : r.toString())
                            .firstOrNull ??
                        'anggota',
                  });
                }
              }
            }
          }

          processPageItems(data['data'] as List<dynamic>? ?? []);

          for (int p = 2; p <= lastPage; p++) {
            final pageRes = await http.get(
              Uri.parse(
                '${ApiConstants.baseUrl}${ApiConstants.adminAccounts}?per_page=100&page=$p',
              ),
              headers: headers,
            );
            if (pageRes.statusCode == 200) {
              final dynamic pBody = jsonDecode(pageRes.body);
              if (pBody is Map<String, dynamic> &&
                  pBody['data'] is Map<String, dynamic>) {
                final pData = pBody['data'] as Map<String, dynamic>;
                processPageItems(pData['data'] as List<dynamic>? ?? []);
              }
            }
          }
        }
      }

      int totalDivisions = 0;
      if (divisionsRes.statusCode == 200) {
        final dynamic body = jsonDecode(divisionsRes.body);
        if (body is Map<String, dynamic> && body['data'] is List<dynamic>) {
          totalDivisions = (body['data'] as List<dynamic>).length;
        }
      }

      int totalPrograms = 0;
      if (programsRes.statusCode == 200) {
        final dynamic body = jsonDecode(programsRes.body);
        if (body is Map<String, dynamic> && body['data'] is List<dynamic>) {
          totalPrograms = (body['data'] as List<dynamic>).length;
        }
      }

      return AdminDashboardStats(
        totalAccounts: totalAccounts,
        activeAccounts: activeAccounts,
        inactiveAccounts: inactiveAccounts,
        totalDivisions: totalDivisions,
        totalPrograms: totalPrograms,
        recentAccounts: recentAccounts,
      );
    } catch (_) {
      // Fallback ke empty jika semua request gagal
    }

    return AdminDashboardStats.empty();
  }
}
