
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../../data/models/attendance_model.dart';
import '../../../data/models/schedule_model.dart';
import '../../../data/services/attendance_service.dart';
import '../../../data/services/schedule_service.dart';
import '../../auth/providers/auth_provider.dart';

// --- Helper format tanggal ---
String _fmtDate(String? d) {
  if (d == null || d.isEmpty) return '-';
  try {
    final dt = DateTime.parse(d);
    const days = [
      '',
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu'
    ];
    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agt',
      'Sep',
      'Okt',
      'Nov',
      'Des'
    ];
    return '${days[dt.weekday]}, ${dt.day} ${months[dt.month]} ${dt.year}';
  } catch (_) {
    return d;
  }
}

class PresensiScreen extends StatefulWidget {
  /// Jika diisi dari halaman Jadwal, langsung buka presensi jadwal ini
  final int? initialScheduleId;
  final String? initialScheduleTitle;

  const PresensiScreen({
    super.key,
    this.initialScheduleId,
    this.initialScheduleTitle,
  });

  @override
  State<PresensiScreen> createState() => _PresensiScreenState();
}

class _PresensiScreenState extends State<PresensiScreen>
    with SingleTickerProviderStateMixin {
  final AttendanceService _attendanceService = AttendanceService();
  final ScheduleService _scheduleService = ScheduleService();

  late TabController _tabController;

  // Tab 0: Daftar Jadwal dengan sesi presensi
  List<ScheduleModel> _schedules = [];
  bool _loadingSchedules = true;
  String? _errorSchedules;

  // Tab 1: Check-in mandiri (anggota)
  final TextEditingController _codeCtrl = TextEditingController();
  bool _verifying = false;
  String? _verifyError;
  Map<String, dynamic>? _verifiedSession;
  bool _checkingIn = false;

  // Detail sesi (untuk tampilkan daftar presensi)
  bool _loadingSession = false;
  int? _openedScheduleId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadSchedules();

    // Jika diinisiasi dari jadwal tertentu, langsung buka sesi-nya
    if (widget.initialScheduleId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _openSessionDetail(
          widget.initialScheduleId!,
          widget.initialScheduleTitle ?? 'Jadwal',
        );
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSchedules() async {
    setState(() {
      _loadingSchedules = true;
      _errorSchedules = null;
    });

    try {
      final list = await _scheduleService.getSchedules();
      if (mounted) {
        setState(() {
          _schedules = list;
          _loadingSchedules = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadingSchedules = false;
          _errorSchedules = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  // ----------------------------------------------------------------
  // Buka / tampilkan detail sesi presensi satu jadwal
  // ----------------------------------------------------------------
  Future<void> _openSessionDetail(int scheduleId, String title) async {
    setState(() {
      _loadingSession = true;
      _openedScheduleId = scheduleId;
    });

    try {
      final session = await _attendanceService.getSession(scheduleId);
      if (!mounted) return;

      setState(() {
        _loadingSession = false;
      });

      await _showSessionSheet(scheduleId, title, session);
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingSession = false);
      _showSnack(
        'Gagal memuat sesi: ${e.toString().replaceFirst('Exception: ', '')}',
        isError: true,
      );
    }
  }

  // ----------------------------------------------------------------
  // Buka sheet detail sesi presensi
  // ----------------------------------------------------------------
  Future<void> _showSessionSheet(
    int scheduleId,
    String title,
    AttendanceSessionModel? session,
  ) async {
    final auth = context.read<AuthProvider>();
    final canManage =
        auth.user?.isAdmin == true || auth.user?.isPengurus == true;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => _SessionSheet(
        scheduleId: scheduleId,
        scheduleTitle: title,
        initialSession: session,
        canManage: canManage,
        attendanceService: _attendanceService,
        onSessionChanged: () {
          _loadSchedules();
        },
      ),
    );
  }

  // ----------------------------------------------------------------
  // Verifikasi kode presensi (tab Anggota)
  // ----------------------------------------------------------------
  Future<void> _verifyCode() async {
    final code = _codeCtrl.text.trim();

    if (code.isEmpty) {
      setState(() => _verifyError = 'Masukkan kode presensi terlebih dahulu.');
      return;
    }

    setState(() {
      _verifying = true;
      _verifyError = null;
      _verifiedSession = null;
    });

    try {
      final result = await _attendanceService.verifyCode(code);
      if (!mounted) return;

      setState(() {
        _verifying = false;
        _verifiedSession = result['data'] as Map<String, dynamic>?;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _verifying = false;
        _verifyError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  // ----------------------------------------------------------------
  // Check-in setelah verifikasi kode
  // ----------------------------------------------------------------
  Future<void> _doCheckIn() async {
    final sessionId = _verifiedSession?['session_id'];
    if (sessionId == null) return;

    setState(() => _checkingIn = true);

    try {
      await _attendanceService.checkIn(sessionId as int);
      if (!mounted) return;

      setState(() {
        _checkingIn = false;
        _verifiedSession = null;
        _codeCtrl.clear();
      });

      _showSnack('Presensi berhasil dicatat! ✅');
      _loadSchedules();
    } catch (e) {
      if (!mounted) return;
      setState(() => _checkingIn = false);
      _showSnack(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red[700] : Colors.green[700],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final canManage =
        auth.user?.isAdmin == true || auth.user?.isPengurus == true;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Presensi Kegiatan'),
        bottom: TabBar(
          controller: _tabController,

          // Warna teks dan ikon TabBar
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,

          // Indikator tab aktif
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          indicatorSize: TabBarIndicatorSize.tab,

          tabs: [
            Tab(
              icon: const Icon(Icons.list_alt_outlined),
              text: canManage ? 'Kelola Sesi' : 'Jadwal Saya',
            ),
            const Tab(
              icon: Icon(Icons.qr_code_scanner_outlined),
              text: 'Check-In Mandiri',
            ),
          ],
        ),
      ),
      body: ResponsiveCenter(
        maxWidth: 1000,
        child: TabBarView(
          controller: _tabController,
          children: [
            _buildScheduleTab(canManage),
            _buildCheckInTab(),
          ],
        ),
      ),
    );
  }

  // ----------------------------------------------------------------
  // Tab 0: Daftar Jadwal
  // ----------------------------------------------------------------
  Widget _buildScheduleTab(bool canManage) {
    if (_loadingSchedules) {
      return const Center(child: LoadingIndicator());
    }

    if (_errorSchedules != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _errorSchedules!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.deepNavy),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadSchedules,
              child: const Text('Coba Lagi'),
            ),
          ],
        ),
      );
    }

    if (_schedules.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadSchedules,
        child: ListView(
          children: const [
            SizedBox(height: 60),
            EmptyStateWidget(
              message: 'Belum ada jadwal kegiatan yang tersedia.',
              icon: Icons.calendar_today_outlined,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadSchedules,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _schedules.length,
        itemBuilder: (ctx, i) =>
            _buildScheduleCard(_schedules[i], canManage),
      ),
    );
  }

  Widget _buildScheduleCard(ScheduleModel s, bool canManage) {
    final hasSession = s.hasAttendanceSession;
    final isLoading = _loadingSession && _openedScheduleId == s.id;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: isLoading ? null : () => _openSessionDetail(s.id, s.title),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      s.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: AppTheme.deepNavy,
                      ),
                    ),
                  ),
                  if (isLoading)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    _sessionBadge(hasSession, canManage),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${s.programName ?? '-'} · ${s.divisionName ?? '-'}',
                style: const TextStyle(
                  color: AppTheme.deepNavy,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.calendar_today,
                        size: 14,
                        color: AppTheme.deepNavy,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _fmtDate(s.date),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.deepNavy,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.access_time,
                        size: 14,
                        color: AppTheme.deepNavy,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        s.timeRange,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.deepNavy,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (canManage && !hasSession) ...[
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(
                      Icons.play_circle_outline,
                      size: 16,
                    ),
                    label: const Text('Buka Sesi Presensi'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.deepNavy,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                    ),
                    onPressed: () => _openSessionDetail(s.id, s.title),
                  ),
                ),
              ],
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    icon: const Icon(Icons.analytics_outlined, size: 14),
                    label: const Text(
                      'Rekap Proker',
                      style: TextStyle(fontSize: 12),
                    ),
                    onPressed: () {
                      Navigator.of(context).pushNamed(
                        AppRoutes.rekapPresensi,
                        arguments: {
                          'programId': s.programId,
                          'programName': s.programName,
                        },
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sessionBadge(bool hasSession, bool canManage) {
    if (!hasSession) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.grey[200],
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          canManage ? 'Belum ada sesi' : 'Belum dibuka',
          style: const TextStyle(
            fontSize: 10,
            color: AppTheme.deepNavy,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.green[50],
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.green[300]!),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.check_circle,
            size: 11,
            color: Colors.green[700],
          ),
          const SizedBox(width: 3),
          Text(
            'Ada Sesi',
            style: TextStyle(
              fontSize: 10,
              color: Colors.green[700],
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------------
  // Tab 1: Check-in Mandiri
  // ----------------------------------------------------------------
  Widget _buildCheckInTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: ResponsiveCenter(
        maxWidth: 560,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          const SizedBox(height: 8),

          // Header ilustrasi
          Center(
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppTheme.deepNavy.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.qr_code_scanner_outlined,
                size: 40,
                color: AppTheme.deepNavy,
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Masukkan Kode Presensi',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: AppTheme.deepNavy,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Minta kode 8 karakter kepada panitia atau scan QR Code yang ditampilkan.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: AppTheme.deepNavy,
            ),
          ),
          const SizedBox(height: 24),

          // Input kode
          TextField(
            controller: _codeCtrl,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
              LengthLimitingTextInputFormatter(8),
            ],
            decoration: InputDecoration(
              labelText: 'Kode Presensi (8 karakter)',
              hintText: 'Contoh: AB3CD9XY',
              prefixIcon: const Icon(Icons.vpn_key_outlined),
              suffixIcon: _codeCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _codeCtrl.clear();
                        setState(() {
                          _verifyError = null;
                          _verifiedSession = null;
                        });
                      },
                    )
                  : null,
              errorText: _verifyError,
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _verifyCode(),
          ),
          const SizedBox(height: 14),

          ElevatedButton.icon(
            icon: _verifying
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.search),
            label: Text(_verifying ? 'Memeriksa...' : 'Cek Kode'),
            onPressed: _verifying ? null : _verifyCode,
          ),

          // Hasil verifikasi
          if (_verifiedSession != null) ...[
            const SizedBox(height: 20),
            _buildVerifiedCard(),
          ],
        ],
        ),
      ),
    );
  }

  Widget _buildVerifiedCard() {
    final scheduleData =
        _verifiedSession?['schedule'] as Map<String, dynamic>?;
    final program = scheduleData?['program'] as Map<String, dynamic>?;
    final title = scheduleData?['title'] as String? ?? 'Kegiatan';
    final date = (scheduleData?['date'] as String?)?.split('T').first;
    final programName = program?['name'] as String?;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.green[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green[300]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.check_circle,
                color: Colors.green[700],
              ),
              const SizedBox(width: 8),
              Text(
                'Kode Valid!',
                style: TextStyle(
                  color: Colors.green[800],
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: AppTheme.deepNavy,
            ),
          ),
          if (programName != null)
            Text(
              programName,
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.deepNavy,
              ),
            ),
          if (date != null)
            Text(
              _fmtDate(date),
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.deepNavy,
              ),
            ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            icon: _checkingIn
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.how_to_reg),
            label: Text(
              _checkingIn ? 'Mencatat...' : 'Konfirmasi Hadir',
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green[700],
            ),
            onPressed: _checkingIn ? null : _doCheckIn,
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Sheet Detail Sesi Presensi (bottom sheet)
// ============================================================
class _SessionSheet extends StatefulWidget {
  final int scheduleId;
  final String scheduleTitle;
  final AttendanceSessionModel? initialSession;
  final bool canManage;
  final AttendanceService attendanceService;
  final VoidCallback onSessionChanged;

  const _SessionSheet({
    required this.scheduleId,
    required this.scheduleTitle,
    required this.initialSession,
    required this.canManage,
    required this.attendanceService,
    required this.onSessionChanged,
  });

  @override
  State<_SessionSheet> createState() => _SessionSheetState();
}

class _SessionSheetState extends State<_SessionSheet> {
  AttendanceSessionModel? _session;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _session = widget.initialSession;

    // Jika session sudah ada tapi attendances kosong → refresh
    if (_session != null && _session!.attendances.isEmpty) {
      _refreshSession();
    }
  }

  Future<void> _refreshSession() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final s =
          await widget.attendanceService.getSession(widget.scheduleId);
      if (mounted) {
        setState(() {
          _session = s;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Future<void> _openNewSession() async {
    setState(() => _loading = true);

    try {
      final s =
          await widget.attendanceService.openSession(widget.scheduleId);
      if (mounted) {
        setState(() {
          _session = s;
          _loading = false;
        });
        widget.onSessionChanged();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack(
          e.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
    }
  }

  Future<void> _toggleSession() async {
    setState(() => _loading = true);

    try {
      final s =
          await widget.attendanceService.toggleSession(widget.scheduleId);
      if (mounted) {
        setState(() {
          _session = s;
          _loading = false;
        });
        widget.onSessionChanged();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack(
          e.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
    }
  }

  Future<void> _editAttendance(AttendanceModel a) async {
    if (!widget.canManage) return;

    final newStatus = await showDialog<String>(
      context: context,
      builder: (ctx) => _StatusPickerDialog(
        currentStatus: a.status,
      ),
    );

    if (newStatus == null || newStatus == a.status) return;

    setState(() => _loading = true);

    try {
      await widget.attendanceService.updateAttendance(
        sessionId: _session!.id,
        attendanceId: a.id,
        status: newStatus,
      );
      await _refreshSession();
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack(
          e.toString().replaceFirst('Exception: ', ''),
          isError: true,
        );
      }
    }
  }

  void _copyCode() {
    if (_session == null) return;

    Clipboard.setData(
      ClipboardData(text: _session!.code),
    );
    _snack('Kode presensi disalin: ${_session!.code}');
  }

  void _snack(String msg, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red[700] : Colors.green[700],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (ctx, scrollCtrl) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(20),
          ),
        ),
        child: Column(
          children: [
            // Handle bar
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.scheduleTitle,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.deepNavy,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Body
            Expanded(
              child: _loading
                  ? const Center(child: LoadingIndicator())
                  : _error != null
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppTheme.deepNavy,
                                ),
                              ),
                              const SizedBox(height: 12),
                              ElevatedButton(
                                onPressed: _refreshSession,
                                child: const Text('Coba Lagi'),
                              ),
                            ],
                          ),
                        )
                      : _session == null
                          ? _buildNoSession()
                          : _buildSessionContent(scrollCtrl),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoSession() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.event_busy_outlined,
              size: 56,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 12),
            const Text(
              'Belum ada sesi presensi untuk jadwal ini.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.deepNavy,
                fontSize: 14,
              ),
            ),
            if (widget.canManage) ...[
              const SizedBox(height: 20),
              ElevatedButton.icon(
                icon: const Icon(Icons.play_circle_outline),
                label: const Text('Buka Sesi Presensi'),
                onPressed: _openNewSession,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSessionContent(ScrollController scrollCtrl) {
    final s = _session!;

    return ListView(
      controller: scrollCtrl,
      padding: const EdgeInsets.all(16),
      children: [
        // Info sesi & kode
        _buildSessionInfoCard(s),
        const SizedBox(height: 14),

        // Statistik ringkasan
        _buildStatsRow(s),
        const SizedBox(height: 14),

        // Tombol toggle
        if (widget.canManage) _buildToggleButton(s),
        const SizedBox(height: 14),

        // Daftar presensi
        Text(
          'Daftar Kehadiran (${s.totalPeserta} peserta)',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
            color: AppTheme.deepNavy,
          ),
        ),
        const SizedBox(height: 8),

        if (s.attendances.isEmpty)
          const EmptyStateWidget(
            message: 'Belum ada data kehadiran.',
            icon: Icons.people_outline,
          )
        else
          ...s.attendances.map((a) => _buildAttendanceItem(a)),
      ],
    );
  }

  Widget _buildSessionInfoCard(AttendanceSessionModel s) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: s.isOpen ? Colors.green[50] : Colors.grey[100],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: s.isOpen ? Colors.green[300]! : Colors.grey[300]!,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                s.isOpen ? Icons.lock_open : Icons.lock_outline,
                color: s.isOpen ? Colors.green[700] : Colors.grey[600],
                size: 18,
              ),
              const SizedBox(width: 6),
              Text(
                s.isOpen ? 'Sesi Terbuka' : 'Sesi Ditutup',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: s.isOpen
                      ? Colors.green[700]
                      : AppTheme.deepNavy,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Kode presensi
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Kode Presensi',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTheme.deepNavy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.code,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 4,
                        fontFamily: 'monospace',
                        color: AppTheme.deepNavy,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy, size: 20),
                tooltip: 'Salin kode',
                onPressed: _copyCode,
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Bagikan kode ini kepada peserta untuk presensi mandiri.',
            style: TextStyle(
              fontSize: 11,
              color: AppTheme.deepNavy,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow(AttendanceSessionModel s) {
    return Row(
      children: [
        _statChip('Hadir', s.totalHadir, Colors.green),
        const SizedBox(width: 6),
        _statChip('Izin', s.totalIzin, Colors.orange),
        const SizedBox(width: 6),
        _statChip('Sakit', s.totalSakit, Colors.blue),
        const SizedBox(width: 6),
        _statChip('Alpha', s.totalAlpha, Colors.red),
      ],
    );
  }

  Widget _statChip(String label, int count, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: color.withValues(alpha: 0.3),
          ),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: color.withValues(alpha: 0.9),
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                color: AppTheme.deepNavy,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToggleButton(AttendanceSessionModel s) {
    return SizedBox(
      width: double.infinity,
      child: s.isOpen
          ? OutlinedButton.icon(
              icon: const Icon(Icons.stop_circle_outlined),
              label: const Text('Tutup Sesi Presensi'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red[700],
                side: BorderSide(color: Colors.red[300]!),
              ),
              onPressed: _toggleSession,
            )
          : ElevatedButton.icon(
              icon: const Icon(Icons.play_circle_outline),
              label: const Text('Buka Kembali Sesi'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green[700],
              ),
              onPressed: _toggleSession,
            ),
    );
  }

  Widget _buildAttendanceItem(AttendanceModel a) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 4,
        vertical: 2,
      ),
      leading: CircleAvatar(
        backgroundColor: a.statusColor.withValues(alpha: 0.15),
        child: Icon(
          a.statusIcon,
          color: a.statusColor,
          size: 20,
        ),
      ),
      title: Text(
        a.memberName,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14,
          color: AppTheme.deepNavy,
        ),
      ),
      subtitle: Text(
        '${a.memberNim ?? '-'} · ${a.memberDivision ?? '-'}',
        style: const TextStyle(
          fontSize: 12,
          color: AppTheme.deepNavy,
        ),
      ),
      trailing: widget.canManage
          ? GestureDetector(
              onTap: () => _editAttendance(a),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: a.statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: a.statusColor.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      a.status,
                      style: TextStyle(
                        color: a.statusColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.edit,
                      size: 12,
                      color: a.statusColor,
                    ),
                  ],
                ),
              ),
            )
          : Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: a.statusColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                a.status,
                style: TextStyle(
                  color: a.statusColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
    );
  }
}

// ============================================================
// Dialog pemilih status presensi
// ============================================================
class _StatusPickerDialog extends StatelessWidget {
  final String currentStatus;

  const _StatusPickerDialog({
    required this.currentStatus,
  });

  @override
  Widget build(BuildContext context) {
    final statuses = [
      ('Hadir', Colors.green, Icons.check_circle),
      ('Izin', Colors.orange, Icons.info_outline),
      ('Sakit', Colors.blue, Icons.local_hospital_outlined),
      ('Alpha', Colors.red, Icons.cancel_outlined),
    ];

    return AlertDialog(
      title: const Text(
        'Ubah Status Kehadiran',
        style: TextStyle(color: AppTheme.deepNavy),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: statuses.map((s) {
          final (label, color, icon) = s;
          final isSelected = currentStatus == label;

          return ListTile(
            leading: Icon(icon, color: color),
            title: Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight:
                    isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            trailing: isSelected
                ? Icon(Icons.check, color: color)
                : null,
            onTap: () => Navigator.of(context).pop(label),
          );
        }).toList(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
      ],
    );
  }
}
