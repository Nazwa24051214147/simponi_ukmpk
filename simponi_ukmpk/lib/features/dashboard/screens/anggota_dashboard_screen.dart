import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../../core/widgets/simponi_bottom_nav.dart';
import '../../../data/models/program_model.dart';
import '../../../data/services/program_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../../program_kerja/screens/program_kerja_detail_screen.dart';
import '../widgets/dashboard_header.dart';
import '../widgets/quick_menu_grid.dart';
import '../widgets/section_title.dart';
import '../widgets/summary_card.dart';

class AnggotaDashboardScreen extends StatefulWidget {
  const AnggotaDashboardScreen({super.key});

  @override
  State<AnggotaDashboardScreen> createState() => _AnggotaDashboardScreenState();
}

class _AnggotaDashboardScreenState extends State<AnggotaDashboardScreen> {
  final ProgramService _programService = ProgramService();
  bool _isLoadingPrograms = true;
  List<ProgramModel> _allPrograms = [];

  @override
  void initState() {
    super.initState();
    _loadPrograms();
  }

  Future<void> _loadPrograms() async {
    setState(() => _isLoadingPrograms = true);
    try {
      final list = await _programService.getPrograms();
      if (mounted) {
        setState(() {
          _allPrograms = list;
          _isLoadingPrograms = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingPrograms = false);
      }
    }
  }

  Future<void> _handleLogout(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari Akun?'),
        content: const Text('Apakah Anda yakin ingin logout dari SIMPONI?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.softTerracotta,
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirm == true && context.mounted) {
      await context.read<AuthProvider>().logout();
      if (context.mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          AppRoutes.login,
          (route) => false,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final member = user?.member;
    final divisionName = member?.divisionName ?? 'UKMPK UNESA';
    final userMemberId = member?.id;

    // Filter program yang diikuti oleh anggota saat ini
    final registeredPrograms = _allPrograms.where((p) {
      if (userMemberId == null) return false;
      return p.participants.any((part) => part.memberId == userMemberId && part.isActive);
    }).toList();

    final quickMenuItems = [
      QuickMenuItem(
        title: 'Program Kerja',
        icon: Icons.assignment_outlined,
        color: AppTheme.deepNavy,
        onTap: () => Navigator.of(context).pushNamed(AppRoutes.programKerja),
      ),
      QuickMenuItem(
        title: 'Presensi',
        icon: Icons.qr_code_scanner_outlined,
        color: AppTheme.softTerracotta,
        onTap: () => Navigator.of(context).pushNamed(AppRoutes.presensi),
      ),
      QuickMenuItem(
        title: 'Kegiatan UKM',
        icon: Icons.event_available_outlined,
        color: AppTheme.teal,
        onTap: () => Navigator.of(context).pushNamed(AppRoutes.programKerja),
      ),
      QuickMenuItem(
        title: 'Jadwal Agenda',
        icon: Icons.calendar_month_outlined,
        color: AppTheme.teal,
        onTap: () => Navigator.of(context).pushNamed(AppRoutes.jadwal),
      ),
      QuickMenuItem(
        title: 'Materi/Dokumen',
        icon: Icons.folder_shared_outlined,
        color: AppTheme.deepNavy,
        onTap: () => Navigator.of(context).pushNamed(AppRoutes.materi),
      ),
      QuickMenuItem(
        title: 'Informasi Divisi',
        icon: Icons.groups_outlined,
        color: AppTheme.teal,
        onTap: () => Navigator.of(context).pushNamed(AppRoutes.divisi),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('SIMPONI UKMPK'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: 'Profil Saya',
            onPressed: () => Navigator.of(context).pushNamed(AppRoutes.profil),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () => _handleLogout(context),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait([
            auth.init(),
            _loadPrograms(),
          ]);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.all(
            MediaQuery.sizeOf(context).width >= 600 ? 24.0 : 16.0,
          ),
          child: ResponsiveCenter(
            maxWidth: 1000,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
              // Header Profil Anggota
              DashboardHeader(
                user: user,
                roleBadgeText: 'ANGGOTA / STAFF',
                roleBadgeColor: AppTheme.teal,
                onProfileTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.profil),
              ),
              const SizedBox(height: 20),

              // Status Keanggotaan & Proker
              const SectionTitle(title: 'Ringkasan Anggota'),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: SummaryCard(
                        title: 'Program Kerja',
                        value: _isLoadingPrograms
                            ? '...'
                            : '${_allPrograms.length}',
                        icon: Icons.assignment_outlined,
                        color: AppTheme.deepNavy,
                        subtitle: 'Seluruh UKMPK',
                        onTap: () =>
                            Navigator.of(context).pushNamed(AppRoutes.programKerja),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SummaryCard(
                        title: 'Proker Diikuti',
                        value: _isLoadingPrograms
                            ? '...'
                            : '${registeredPrograms.length}',
                        icon: Icons.how_to_reg_outlined,
                        color: AppTheme.teal,
                        subtitle: 'Peserta aktif',
                        onTap: () =>
                            Navigator.of(context).pushNamed(AppRoutes.programKerja),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: SummaryCard(
                        title: 'Divisi Saya',
                        value: divisionName,
                        icon: Icons.apartment_outlined,
                        color: AppTheme.deepNavy,
                        subtitle: member?.position ?? 'Staff',
                        onTap: () =>
                            Navigator.of(context).pushNamed(AppRoutes.divisi),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SummaryCard(
                        title: 'Status Akun',
                        value: member?.status ?? 'Active',
                        icon: Icons.verified_user_outlined,
                        color: AppTheme.teal,
                        subtitle: 'UKMPK UNESA',
                        onTap: () =>
                            Navigator.of(context).pushNamed(AppRoutes.profil),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Akses Cepat Menu
              const SectionTitle(title: 'Akses Cepat'),
              QuickMenuGrid(items: quickMenuItems),
              const SizedBox(height: 24),

              // Daftar Program Kerja yang Diikuti atau Tersedia
              SectionTitle(
                title: 'Program Kerja untuk Anda',
                actionText: 'Lihat Semua Proker',
                onActionTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.programKerja),
              ),
              if (_isLoadingPrograms) ...[
                const Card(
                  elevation: 1,
                  child: Padding(
                    padding: EdgeInsets.all(24.0),
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
              ] else if (registeredPrograms.isNotEmpty) ...[
                Card(
                  elevation: 1,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: registeredPrograms.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, idx) {
                      final p = registeredPrograms[idx];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppTheme.teal.withValues(alpha: 0.15),
                          child: const Icon(
                            Icons.check_circle_outline,
                            color: AppTheme.teal,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          p.name,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.deepNavy,
                          ),
                        ),
                        subtitle: Text(
                          '${p.divisionName} â€¢ ${p.statusLabel}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: const Icon(Icons.chevron_right, size: 20),
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ProgramKerjaDetailScreen(
                                programId: p.id,
                                initialName: p.name,
                              ),
                            ),
                          );
                          _loadPrograms();
                        },
                      );
                    },
                  ),
                ),
              ] else ...[
                Card(
                  elevation: 1,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.assignment_outlined,
                          size: 40,
                          color: AppTheme.teal,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Jelajahi Program Kerja UKMPK',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.deepNavy,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _allPrograms.isNotEmpty
                              ? 'Tersedia ${_allPrograms.length} program kerja yang dapat Anda lihat dan ikuti.'
                              : 'Lihat seluruh program kerja dan daftar sebagai peserta.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.deepNavy,
                          ),
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton.icon(
                          icon: const Icon(Icons.arrow_forward, size: 16),
                          label: const Text('Buka Daftar Seluruh Proker'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.deepNavy,
                          ),
                          onPressed: () => Navigator.of(context)
                              .pushNamed(AppRoutes.programKerja),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
            ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: const SimponiBottomNav(currentIndex: 0),
    );
  }
}

