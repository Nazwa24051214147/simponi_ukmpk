import 'package:flutter/material.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../../data/models/attendance_model.dart';
import '../../../data/services/attendance_service.dart';

String _fmtDate(String? d) {
  if (d == null || d.isEmpty) return '-';
  try {
    final dt = DateTime.parse(d);
    const days = ['', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
    const months = [
      '', 'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
    ];
    return '${days[dt.weekday]}, ${dt.day} ${months[dt.month]} ${dt.year}';
  } catch (_) {
    return d;
  }
}

class RekapPresensiScreen extends StatefulWidget {
  final int programId;
  final String? initialProgramName;

  const RekapPresensiScreen({
    super.key,
    required this.programId,
    this.initialProgramName,
  });

  @override
  State<RekapPresensiScreen> createState() => _RekapPresensiScreenState();
}

class _RekapPresensiScreenState extends State<RekapPresensiScreen> {
  final AttendanceService _attendanceService = AttendanceService();

  ProgramAttendanceRecapModel? _recap;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadRecap();
  }

  Future<void> _loadRecap() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final data = await _attendanceService.getProgramRecap(widget.programId);
      if (mounted) {
        setState(() {
          _recap = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _recap?.programName ?? widget.initialProgramName ?? 'Program Kerja';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rekap Presensi Proker'),
      ),
      body: _buildBody(title),
    );
  }

  Widget _buildBody(String title) {
    if (_isLoading) {
      return const Center(child: LoadingIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: AppTheme.softTerracotta),
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _loadRecap,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (_recap == null) {
      return const Center(
        child: EmptyStateWidget(
          message: 'Data rekap presensi tidak ditemukan.',
          icon: Icons.assignment_outlined,
        ),
      );
    }

    final recap = _recap!;

    return RefreshIndicator(
      onRefresh: _loadRecap,
      child: ResponsiveCenter(
        maxWidth: 900,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Header info proker & ringkasan
            _buildSummaryHeader(recap),
            const SizedBox(height: 20),

            // Judul bagian sesi
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Riwayat Seluruh Pertemuan (${recap.sessions.length})',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.deepNavy,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${recap.totalSessions} sesi dibuka',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
              ],
            ),
          const SizedBox(height: 4),
          Text(
            'Daftar jadwal pertemuan kegiatan proker beserta rekap kehadiran masing-masing sesi.',
            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
          ),
          const SizedBox(height: 12),

          // Daftar sesi jadwal
          if (recap.sessions.isEmpty)
            const EmptyStateWidget(
              message: 'Belum ada jadwal kegiatan pada program kerja ini.',
              icon: Icons.calendar_today_outlined,
            )
          else
            ...recap.sessions.map((s) => _buildSessionItem(s, recap)),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryHeader(ProgramAttendanceRecapModel recap) {
    final s = recap.summary;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.deepNavy.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.analytics_outlined, color: AppTheme.deepNavy, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recap.programName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.deepNavy,
                      ),
                    ),
                    if (recap.divisionName != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Divisi ${recap.divisionName}',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 24),

          // Persentase & total records
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Tingkat Kehadiran Total',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.green[50],
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.green[300]!),
                ),
                child: Text(
                  '${s.attendanceRate}%',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.green[800],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Baris 4 status chips: Hadir, Izin, Sakit, Alpha
          Row(
            children: [
              _buildStatBox('Hadir', s.hadir, Colors.green),
              const SizedBox(width: 8),
              _buildStatBox('Izin', s.izin, Colors.orange),
              const SizedBox(width: 8),
              _buildStatBox('Sakit', s.sakit, Colors.blue),
              const SizedBox(width: 8),
              _buildStatBox('Alpha', s.alpha, Colors.red),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatBox(String label, int count, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$count',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                  color: color.withValues(alpha: 0.9),
                ),
              ),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: Colors.grey[700]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSessionItem(ScheduleSessionRecapModel session, ProgramAttendanceRecapModel recap) {
    final hasSession = session.hasSession;
    final isOpen = session.sessionStatus == 'Open';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 1,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  session.scheduleTitle,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AppTheme.deepNavy,
                  ),
                ),
              ),
              _buildSessionBadge(hasSession, isOpen),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(Icons.calendar_today, size: 13, color: Colors.grey[600]),
                  const SizedBox(width: 4),
                  Text(_fmtDate(session.date),
                      style: TextStyle(fontSize: 12, color: Colors.grey[700])),
                  const SizedBox(width: 10),
                  Icon(Icons.access_time, size: 13, color: Colors.grey[600]),
                  const SizedBox(width: 4),
                  Text(session.timeRange,
                      style: TextStyle(fontSize: 12, color: Colors.grey[700])),
                ],
              ),
              if (session.location?.isNotEmpty == true) ...[
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(Icons.location_on_outlined, size: 13, color: Colors.grey[600]),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        session.location!,
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 6),
              if (hasSession) ...[
                Row(
                  children: [
                    _miniChip('H: ${session.hadirCount}', Colors.green),
                    const SizedBox(width: 6),
                    _miniChip('I: ${session.izinCount}', Colors.orange),
                    const SizedBox(width: 6),
                    _miniChip('S: ${session.sakitCount}', Colors.blue),
                    const SizedBox(width: 6),
                    _miniChip('A: ${session.alphaCount}', Colors.red),
                    if (session.sessionCode?.isNotEmpty == true) ...[
                      const Spacer(),
                      Text(
                        'Kode: ${session.sessionCode}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ],
                  ],
                ),
              ] else ...[
                Text(
                  'Belum ada sesi presensi untuk jadwal ini.',
                  style: TextStyle(fontSize: 11, color: Colors.grey[500], fontStyle: FontStyle.italic),
                ),
              ],
            ],
          ),
          children: [
            const Divider(),
            if (!hasSession) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Sesi belum dibuka panitia.',
                      style: TextStyle(fontSize: 13, color: Colors.grey),
                    ),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.qr_code_scanner, size: 16),
                      label: const Text('Buka Sesi Presensi'),
                      onPressed: () {
                        Navigator.of(context).pushNamed(
                          AppRoutes.presensi,
                          arguments: {
                            'scheduleId': session.scheduleId,
                            'scheduleTitle': session.scheduleTitle,
                          },
                        ).then((_) => _loadRecap());
                      },
                    ),
                  ],
                ),
              ),
            ] else if (session.attendances.isEmpty) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('Belum ada data kehadiran pada sesi ini.'),
              ),
            ] else ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Daftar Kehadiran Anggota (${session.attendances.length})',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.open_in_new, size: 14),
                    label: const Text('Kelola Sesi', style: TextStyle(fontSize: 12)),
                    onPressed: () {
                      Navigator.of(context).pushNamed(
                        AppRoutes.presensi,
                        arguments: {
                          'scheduleId': session.scheduleId,
                          'scheduleTitle': session.scheduleTitle,
                        },
                      ).then((_) => _loadRecap());
                    },
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ...session.attendances.map((att) => _buildAttendanceRow(att)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSessionBadge(bool hasSession, bool isOpen) {
    if (!hasSession) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.grey[200],
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          'Tanpa Sesi',
          style: TextStyle(fontSize: 10, color: Colors.grey[600]),
        ),
      );
    }

    if (isOpen) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.green[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.green[300]!),
        ),
        child: Text(
          'Sesi Terbuka',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: Colors.green[800],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: Text(
        'Sesi Ditutup',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: Colors.grey[700],
        ),
      ),
    );
  }

  Widget _miniChip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Widget _buildAttendanceRow(SessionAttendanceItem att) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  att.name,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                if (att.nim?.isNotEmpty == true)
                  Text(
                    'NIM: ${att.nim}',
                    style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                  ),
              ],
            ),
          ),
          if (att.method != null) ...[
            Text(
              att.method!,
              style: TextStyle(fontSize: 11, color: Colors.grey[500]),
            ),
            const SizedBox(width: 8),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: att.statusColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: att.statusColor.withValues(alpha: 0.4)),
            ),
            child: Text(
              att.status,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: att.statusColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
