import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/error_state.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../../data/models/program_model.dart';
import '../../../data/services/program_service.dart';
import '../../auth/providers/auth_provider.dart';
import 'program_kerja_form_screen.dart';

class ProgramKerjaDetailScreen extends StatefulWidget {
  final int programId;
  final String? initialName;

  const ProgramKerjaDetailScreen({
    super.key,
    required this.programId,
    this.initialName,
  });

  @override
  State<ProgramKerjaDetailScreen> createState() =>
      _ProgramKerjaDetailScreenState();
}

class _ProgramKerjaDetailScreenState extends State<ProgramKerjaDetailScreen> {
  final ProgramService _programService = ProgramService();

  ProgramModel? _program;
  List<ProgramParticipantModel> _participants = [];
  bool _isLoading = true;
  bool _isLoadingParticipants = false;
  String? _errorMessage;
  bool _isDeleting = false;
  bool _isRegistering = false;

  @override
  void initState() {
    super.initState();
    _fetchDetail();
  }

  Future<void> _fetchDetail() async {
    setState(() {
      _isLoading = _program == null;
      _errorMessage = null;
    });

    try {
      final p = await _programService.getProgramDetail(widget.programId);
      if (mounted) {
        setState(() {
          _program = p;
          _isLoading = false;
        });
      }

      if (!mounted) return;

      // Jika user adalah Admin atau Pengurus divisi terkait, ambil juga data pendaftar lengkap
      final auth = context.read<AuthProvider>();
      final u = auth.user;
      final isAdmin = u?.isAdmin ?? false;
      final isPengurus = u?.isPengurus ?? false;
      final userDivisionId = u?.member?.divisionId;

      if (isAdmin || (isPengurus && userDivisionId == p.divisionId)) {
        _fetchParticipants();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _fetchParticipants() async {
    setState(() => _isLoadingParticipants = true);
    try {
      final list = await _programService.getProgramParticipants(widget.programId);
      if (mounted) {
        setState(() {
          _participants = list;
          _isLoadingParticipants = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingParticipants = false);
      }
    }
  }

  Future<void> _handleRegister() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Daftar Program Kerja'),
        content: Text(
          'Apakah Anda yakin ingin mendaftar sebagai peserta pada "${_program?.name}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.deepNavy,
            ),
            child: const Text('Ya, Daftar'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _isRegistering = true);

    try {
      final updated = await _programService.registerToProgram(widget.programId);
      if (!mounted) return;
      setState(() {
        _program = updated;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selamat! Anda berhasil terdaftar sebagai peserta.'),
          backgroundColor: AppTheme.teal,
        ),
      );
      _fetchDetail();
    } catch (e) {
      if (!mounted) return;
      final error = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: AppTheme.softTerracotta,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isRegistering = false);
      }
    }
  }

  Future<void> _handleCancelRegistration() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan Pendaftaran?'),
        content: Text(
          'Apakah Anda yakin ingin membatalkan keikutsertaan Anda pada "${_program?.name}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Kembali'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.softTerracotta,
            ),
            child: const Text('Batalkan'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _isRegistering = true);

    try {
      final updated = await _programService.cancelRegistration(widget.programId);
      if (!mounted) return;
      setState(() {
        _program = updated;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pendaftaran Anda telah dibatalkan.'),
          backgroundColor: AppTheme.teal,
        ),
      );
      _fetchDetail();
    } catch (e) {
      if (!mounted) return;
      final error = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: AppTheme.softTerracotta,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isRegistering = false);
      }
    }
  }

  Future<void> _handleUpdateStatus() async {
    final currentStatus = _program?.status ?? 'Planned';
    final statuses = [
      {'code': 'Planned', 'label': 'Perencanaan (Planned)'},
      {'code': 'Preparation', 'label': 'Persiapan (Preparation)'},
      {'code': 'Ongoing', 'label': 'Berlangsung (Ongoing)'},
      {'code': 'Completed', 'label': 'Selesai (Completed)'},
      {'code': 'Cancelled', 'label': 'Dibatalkan (Cancelled)'},
    ];

    final selected = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Ubah Status Program Kerja'),
        children: statuses.map((st) {
          final isCurrent = st['code'] == currentStatus;
          return SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop(st['code']),
            child: Row(
              children: [
                Icon(
                  isCurrent
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: isCurrent ? AppTheme.teal : Colors.grey,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Text(
                  st['label']!,
                  style: TextStyle(
                    fontWeight:
                        isCurrent ? FontWeight.bold : FontWeight.normal,
                    color: isCurrent ? AppTheme.deepNavy : null,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );

    if (selected != null && selected != currentStatus && mounted) {
      try {
        await _programService.updateProgramStatus(widget.programId, selected);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Status program kerja berhasil diubah.'),
            backgroundColor: AppTheme.teal,
          ),
        );
        _fetchDetail();
      } catch (e) {
        if (!mounted) return;
        final error = e.toString().replaceFirst('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error),
            backgroundColor: AppTheme.softTerracotta,
          ),
        );
      }
    }
  }

  Future<void> _handleDelete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Program Kerja?'),
        content: Text(
          'Apakah Anda yakin ingin menghapus "${_program?.name}"? '
          'Program kerja yang sudah memiliki susunan panitia, peserta, atau jadwal kegiatan tidak dapat dihapus.',
        ),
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
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _isDeleting = true);

    try {
      await _programService.deleteProgram(widget.programId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Program kerja berhasil dihapus.'),
          backgroundColor: AppTheme.teal,
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      final error = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: AppTheme.softTerracotta,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final isAdmin = user?.isAdmin ?? false;
    final isPengurus = user?.isPengurus ?? false;
    final userDivisionId = user?.member?.divisionId;
    final userMemberId = user?.member?.id;

    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.initialName ?? 'Detail Program Kerja')),
        body: const LoadingIndicator(message: 'Memuat data program kerja...'),
      );
    }

    if (_errorMessage != null && _program == null) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.initialName ?? 'Detail Program Kerja')),
        body: ErrorStateWidget(
          message: _errorMessage!,
          onRetry: _fetchDetail,
        ),
      );
    }

    final p = _program!;
    final canManage = isAdmin || (isPengurus && userDivisionId == p.divisionId);

    // Cek apakah user saat ini sudah terdaftar sebagai peserta aktif
    final isUserRegistered = userMemberId != null &&
        p.participants.any((part) => part.memberId == userMemberId && part.isActive);

    final isClosedOrCompleted =
        p.status == 'Completed' || p.status == 'Cancelled' || p.registrationType == 'Closed';

    final isQuotaFull = p.quota != null && p.quota! > 0 && p.membersCount >= p.quota!;

    return Scaffold(
      appBar: AppBar(
        title: Text(p.name),
        actions: [
          if (canManage) ...[
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Ubah Data Proker',
              onPressed: () async {
                final updated = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => ProgramKerjaFormScreen(program: p),
                  ),
                );
                if (updated == true && mounted) {
                  _fetchDetail();
                }
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Hapus Proker',
              onPressed: _isDeleting ? null : _handleDelete,
            ),
          ],
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchDetail,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16.0),
          child: ResponsiveCenter(
            maxWidth: 860,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
              // Header Card
              Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.teal.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              p.divisionName.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.teal,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: p.statusColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: p.statusColor, width: 0.8),
                            ),
                            child: Text(
                              p.statusLabel.toUpperCase(),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: p.statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        p.name,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.deepNavy,
                        ),
                      ),
                      if (p.description?.isNotEmpty == true) ...[
                        const SizedBox(height: 8),
                        Text(
                          p.description!,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.deepNavy,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Banner Status Pendaftaran Pengguna Saat Ini
              if (userMemberId != null) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isUserRegistered
                        ? Colors.green.shade50
                        : (isQuotaFull
                            ? Colors.orange.shade50
                            : AppTheme.teal.withValues(alpha: 0.08)),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isUserRegistered
                          ? Colors.green.shade300
                          : (isQuotaFull ? Colors.orange.shade300 : AppTheme.teal.withValues(alpha: 0.3)),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isUserRegistered
                            ? Icons.check_circle
                            : (isQuotaFull ? Icons.warning_amber_rounded : Icons.info_outline),
                        color: isUserRegistered
                            ? Colors.green.shade700
                            : (isQuotaFull ? Colors.orange.shade800 : AppTheme.teal),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isUserRegistered
                                  ? 'Status: Anda Terdaftar Sebagai Peserta'
                                  : (isQuotaFull
                                      ? 'Kuota Peserta Penuh'
                                      : 'Pendaftaran Tersedia'),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: isUserRegistered
                                    ? Colors.green.shade800
                                    : (isQuotaFull ? Colors.orange.shade900 : AppTheme.deepNavy),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isUserRegistered
                                  ? 'Keikutsertaan Anda telah tercatat pada proker ini.'
                                  : (isClosedOrCompleted
                                      ? 'Pendaftaran sedang tidak dibuka.'
                                      : (isQuotaFull
                                          ? 'Batas kuota peserta (${p.quota}) telah terpenuhi.'
                                          : 'Anda dapat mendaftar sebelum periode berakhir.')),
                              style: const TextStyle(fontSize: 12, color: AppTheme.lightGray),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Kartu Detail Pelaksanaan
              Card(
                elevation: 1,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Rincian Pelaksanaan',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.deepNavy,
                        ),
                      ),
                      const Divider(height: 20),
                      _buildInfoRow(
                        'Divisi Penyelenggara',
                        p.divisionName,
                        Icons.apartment_outlined,
                      ),
                      _buildInfoRow(
                        'Ketua Pelaksana (PIC)',
                        p.picName != null
                            ? (p.picNim != null && p.picNim!.isNotEmpty
                                ? '${p.picName} (${p.picNim})'
                                : p.picName!)
                            : 'Belum ditentukan',
                        Icons.person_pin_outlined,
                      ),
                      _buildInfoRow(
                        'Waktu Pelaksanaan',
                        p.startDate != null
                            ? '${p.startDate} s/d ${p.endDate ?? "Selesai"}'
                            : 'Belum dijadwalkan',
                        Icons.calendar_month_outlined,
                      ),
                      _buildInfoRow(
                        'Lokasi',
                        p.location?.isNotEmpty == true
                            ? p.location!
                            : 'Belum ditentukan',
                        Icons.location_on_outlined,
                      ),
                      _buildInfoRow(
                        'Periode Pendaftaran',
                        p.registrationStart != null
                            ? '${p.registrationStart} s/d ${p.registrationEnd ?? "Selesai"}'
                            : 'Terbuka sesuai jadwal',
                        Icons.date_range_outlined,
                      ),
                      _buildInfoRow(
                        'Status Kuota',
                        '${p.registrationType} â€¢ ${p.quota != null ? "${p.quota} kuota" : "Tanpa batas"}',
                        Icons.how_to_reg_outlined,
                      ),
                      _buildInfoRow(
                        'Peserta Terdaftar',
                        '${p.membersCount} orang',
                        Icons.groups_outlined,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Tombol Pendaftaran Peserta (Bagi Anggota / Pengguna dengan profil Member)
              if (userMemberId != null && !isClosedOrCompleted) ...[
                if (isUserRegistered) ...[
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.cancel_outlined, size: 18),
                      label: _isRegistering
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Batalkan Pendaftaran Saya'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.softTerracotta,
                        side: const BorderSide(color: AppTheme.softTerracotta),
                      ),
                      onPressed: _isRegistering ? null : _handleCancelRegistration,
                    ),
                  ),
                ] else if (!isQuotaFull) ...[
                  SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.how_to_reg_outlined, size: 18),
                      label: _isRegistering
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : const Text(
                              'Daftar Sebagai Peserta',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.teal,
                      ),
                      onPressed: _isRegistering ? null : _handleRegister,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
              ],

              // Daftar Pendaftar untuk Admin & Pengurus divisi terkait
              if (canManage) ...[
                Card(
                  elevation: 1,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Expanded(
                              child: Text(
                                'Daftar Pendaftar Proker',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.deepNavy,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.teal.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${p.membersCount} Peserta',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.teal,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        if (_isLoadingParticipants)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(12.0),
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        else if (_participants.isEmpty && p.participants.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8.0),
                            child: Text(
                              'Belum ada pendaftar pada program kerja ini.',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          )
                        else ...[
                          // Tampilkan daftar peserta dari API participants atau program members
                          ...(_participants.isNotEmpty ? _participants : p.participants).map((part) {
                            final isActive = part.isActive;
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6.0),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 16,
                                    backgroundColor: isActive
                                        ? AppTheme.teal.withValues(alpha: 0.15)
                                        : Colors.grey.shade200,
                                    child: Text(
                                      part.userName.isNotEmpty
                                          ? part.userName[0].toUpperCase()
                                          : '?',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: isActive ? AppTheme.teal : Colors.grey,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          part.userName,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: isActive ? AppTheme.deepNavy : Colors.grey,
                                          ),
                                        ),
                                        Text(
                                          part.memberNim.isNotEmpty && part.memberNim != '-'
                                              ? '${part.memberNim}${part.divisionName != null ? " â€¢ ${part.divisionName}" : ""}'
                                              : (part.divisionName ?? 'Anggota'),
                                          style: const TextStyle(fontSize: 11, color: Colors.grey),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isActive
                                          ? Colors.green.shade50
                                          : Colors.red.shade50,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      isActive ? 'Terdaftar' : 'Batal',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: isActive
                                            ? Colors.green.shade700
                                            : Colors.red.shade700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Navigasi ke Fitur Terkait (Kepanitiaan & Jadwal)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.badge_outlined, size: 18),
                      label: const Text('Kepanitiaan'),
                      onPressed: () {
                        Navigator.of(context).pushNamed(
                          AppRoutes.kepanitiaan,
                          arguments: widget.programId,
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.calendar_month_outlined, size: 18),
                      label: const Text('Jadwal Kegiatan'),
                      onPressed: () {
                        Navigator.of(context).pushNamed(
                          AppRoutes.jadwal,
                          arguments: {
                            'programId': widget.programId,
                            'programName': _program?.name,
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.analytics_outlined, size: 16),
                      label: const Text('Rekap Presensi'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.deepNavy,
                        side: const BorderSide(color: AppTheme.deepNavy, width: 1.2),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () {
                        Navigator.of(context).pushNamed(
                          AppRoutes.rekapPresensi,
                          arguments: {
                            'programId': widget.programId,
                            'programName': _program?.name,
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.folder_shared_outlined, size: 16),
                      label: const Text('Materi & Dokumen'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.teal,
                        side: const BorderSide(color: AppTheme.teal, width: 1.2),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () {
                        Navigator.of(context).pushNamed(
                          AppRoutes.materi,
                          arguments: {
                            'programId': widget.programId,
                            'programName': _program?.name,
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Tombol Tindakan Cepat (Update Status) untuk yang berwenang
              if (canManage) ...[
                SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.flag_outlined, size: 18),
                    label: const Text('Perbarui Status Proker'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.deepNavy,
                    ),
                    onPressed: _handleUpdateStatus,
                  ),
                ),
              ],
              const SizedBox(height: 20),
            ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppTheme.teal),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, color: AppTheme.lightGray),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppTheme.deepNavy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

