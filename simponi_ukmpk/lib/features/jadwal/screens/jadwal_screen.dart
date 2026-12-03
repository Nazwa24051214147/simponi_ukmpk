import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../../data/models/program_model.dart';
import '../../../data/models/schedule_model.dart';
import '../../../data/services/program_service.dart';
import '../../../data/services/schedule_service.dart';
import '../../auth/providers/auth_provider.dart';

// Fungsi format tanggal tanpa paket intl
String _formatDate(String date) {
  try {
    final d = DateTime.parse(date);
    const days = ['', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
    const months = [
      '', 'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
    ];
    final dayName = days[d.weekday];
    final month = months[d.month];
    return '$dayName, ${d.day.toString().padLeft(2, '0')} $month ${d.year}';
  } catch (_) {
    return date;
  }
}

String _formatDateShort(DateTime d) {
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}

String _toIsoDate(DateTime d) {
  return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

String _padTime(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

class JadwalScreen extends StatefulWidget {
  final int? initialProgramId;
  final String? initialProgramName;

  const JadwalScreen({
    super.key,
    this.initialProgramId,
    this.initialProgramName,
  });

  @override
  State<JadwalScreen> createState() => _JadwalScreenState();
}

class _JadwalScreenState extends State<JadwalScreen> {
  final ScheduleService _scheduleService = ScheduleService();
  final ProgramService _programService = ProgramService();

  List<ScheduleModel> _schedules = [];
  List<ProgramModel> _programs = [];
  int? _selectedProgramId;
  bool _isLoading = true;
  String? _errorMessage;

  final TextEditingController _searchController = TextEditingController();
  DateTime? _selectedDate;

  /// Mengembalikan _selectedProgramId hanya jika ada di daftar _programs yang sudah dimuat.
  /// Mencegah assertion error DropdownButtonFormField saat data masih loading atau
  /// initialProgramId belum ada dalam daftar items.
  int? get _safeFilterProgramId {
    if (_selectedProgramId == null) return null;
    final exists = _programs.any((p) => p.id == _selectedProgramId);
    return exists ? _selectedProgramId : null;
  }

  @override
  void initState() {
    super.initState();
    _selectedProgramId = widget.initialProgramId;
    _loadInitial();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final prokers = await _programService.getPrograms();
      if (!mounted) return;
      setState(() => _programs = prokers);
      await _fetchSchedules();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _fetchSchedules() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final dateStr = _selectedDate != null ? _toIsoDate(_selectedDate!) : null;
      final list = await _scheduleService.getSchedules(
        programId: _selectedProgramId,
        search: _searchController.text.trim().isNotEmpty
            ? _searchController.text.trim()
            : null,
        date: dateStr,
      );
      if (mounted) {
        setState(() {
          _schedules = list;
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

  bool _canManageProgram(ProgramModel? program, AuthProvider auth) {
    final user = auth.user;
    if (user == null || program == null) return false;
    if (user.isAdmin) return true;
    if (user.isPengurus) {
      return user.member?.divisionId != null &&
          user.member?.divisionId == program.divisionId;
    }
    return false;
  }

  Future<void> _showScheduleFormDialog([ScheduleModel? existing]) async {
    final auth = context.read<AuthProvider>();
    final isEdit = existing != null;

    int? targetProgramId = existing?.programId ?? _selectedProgramId;
    if (targetProgramId == null) {
      final manageable =
          _programs.where((p) => _canManageProgram(p, auth)).toList();
      targetProgramId =
          manageable.isNotEmpty ? manageable.first.id : null;
    } else {
      // Guard: pastikan targetProgramId ada di daftar yang dapat dikelola
      // supaya tidak menyebabkan assertion error pada DropdownButtonFormField
      final manageable =
          _programs.where((p) => _canManageProgram(p, auth)).toList();
      final existsInManageable = manageable.any((p) => p.id == targetProgramId);
      if (!existsInManageable) {
        targetProgramId =
            manageable.isNotEmpty ? manageable.first.id : null;
      }
    }

    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final locCtrl = TextEditingController(text: existing?.location ?? '');
    String scheduleType = existing?.scheduleType ?? 'Offline';

    DateTime chosenDate = existing != null && existing.date.isNotEmpty
        ? DateTime.tryParse(existing.date) ?? DateTime.now()
        : DateTime.now();

    TimeOfDay startTime = existing != null && existing.startTime.contains(':')
        ? TimeOfDay(
            hour: int.tryParse(existing.startTime.split(':')[0]) ?? 8,
            minute: int.tryParse(existing.startTime.split(':')[1]) ?? 0)
        : const TimeOfDay(hour: 8, minute: 0);

    TimeOfDay endTime = existing != null && existing.endTime.contains(':')
        ? TimeOfDay(
            hour: int.tryParse(existing.endTime.split(':')[0]) ?? 10,
            minute: int.tryParse(existing.endTime.split(':')[1]) ?? 0)
        : const TimeOfDay(hour: 10, minute: 0);

    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          return AlertDialog(
            title: Text(isEdit ? 'Ubah Jadwal Kegiatan' : 'Tambah Jadwal Kegiatan'),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Dropdown Proker (hanya untuk tambah baru)
                    if (!isEdit) ...[
                      DropdownButtonFormField<int>(
                        initialValue: targetProgramId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Program Kerja *'),
                        items: _programs
                            .where((p) => _canManageProgram(p, auth))
                            .map((p) => DropdownMenuItem<int>(
                                  value: p.id,
                                  child: Text(p.name,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13)),
                                ))
                            .toList(),
                        onChanged: (val) {
                          setDialogState(() => targetProgramId = val);
                        },
                        validator: (v) => v == null ? 'Pilih program kerja' : null,
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Judul Jadwal / Agenda *',
                        hintText: 'Misal: Rapat Pleno 1, Technical Meeting',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Judul wajib diisi' : null,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: scheduleType,
                      decoration: const InputDecoration(labelText: 'Tipe Pelaksanaan *'),
                      items: const [
                        DropdownMenuItem(value: 'Offline', child: Text('Offline (Tatap Muka)')),
                        DropdownMenuItem(value: 'Online', child: Text('Online (Daring)')),
                        DropdownMenuItem(value: 'Hybrid', child: Text('Hybrid (Kombinasi)')),
                      ],
                      onChanged: (val) {
                        if (val != null) setDialogState(() => scheduleType = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    // Pemilihan Tanggal
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: dialogCtx,
                          initialDate: chosenDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null) setDialogState(() => chosenDate = picked);
                      },
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Tanggal Kegiatan *',
                          suffixIcon: Icon(Icons.calendar_today, size: 18),
                        ),
                        child: Text(
                          _formatDate(_toIsoDate(chosenDate)),
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Jam Mulai & Selesai
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              final picked = await showTimePicker(
                                  context: dialogCtx, initialTime: startTime);
                              if (picked != null) {
                                setDialogState(() => startTime = picked);
                              }
                            },
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Mulai *',
                                suffixIcon: Icon(Icons.access_time, size: 16),
                              ),
                              child: Text(_padTime(startTime),
                                  style: const TextStyle(fontSize: 13)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: InkWell(
                            onTap: () async {
                              final picked = await showTimePicker(
                                  context: dialogCtx, initialTime: endTime);
                              if (picked != null) {
                                setDialogState(() => endTime = picked);
                              }
                            },
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Selesai *',
                                suffixIcon: Icon(Icons.access_time, size: 16),
                              ),
                              child: Text(_padTime(endTime),
                                  style: const TextStyle(fontSize: 13)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: locCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Lokasi / Platform (Opsional)',
                        hintText: 'Misal: Ruang Sidang Utama / Google Meet',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: descCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Deskripsi / Catatan (Opsional)',
                        hintText: 'Detail agenda yang akan dibahas',
                      ),
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (formKey.currentState?.validate() == true) {
                    Navigator.of(ctx).pop(true);
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.deepNavy),
                child: Text(isEdit ? 'Simpan' : 'Tambah'),
              ),
            ],
          );
        },
      ),
    );

    if (result != true || !mounted) return;

    // Validasi targetProgramId sebelum request
    final effectiveProgramId = targetProgramId;
    if (effectiveProgramId == null) return;

    final formattedDate = _toIsoDate(chosenDate);
    final formattedStart = _padTime(startTime);
    final formattedEnd = _padTime(endTime);

    try {
      if (isEdit) {
        await _scheduleService.updateSchedule(
          programId: effectiveProgramId,
          scheduleId: existing.id,
          title: titleCtrl.text,
          description: descCtrl.text,
          date: formattedDate,
          scheduleType: scheduleType,
          startTime: formattedStart,
          endTime: formattedEnd,
          location: locCtrl.text,
        );
      } else {
        await _scheduleService.createSchedule(
          programId: effectiveProgramId,
          title: titleCtrl.text,
          description: descCtrl.text,
          date: formattedDate,
          scheduleType: scheduleType,
          startTime: formattedStart,
          endTime: formattedEnd,
          location: locCtrl.text,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isEdit
              ? 'Jadwal kegiatan berhasil diperbarui.'
              : 'Jadwal kegiatan berhasil ditambahkan.'),
          backgroundColor: AppTheme.teal,
        ),
      );
      _fetchSchedules();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: AppTheme.softTerracotta,
        ),
      );
    }
  }

  Future<void> _handleDeleteSchedule(ScheduleModel s) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Jadwal Kegiatan?'),
        content: Text('Apakah Anda yakin ingin menghapus jadwal "${s.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.softTerracotta),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      await _scheduleService.deleteSchedule(
        programId: s.programId,
        scheduleId: s.id,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Jadwal "${s.title}" berhasil dihapus.'),
          backgroundColor: AppTheme.teal,
        ),
      );
      _fetchSchedules();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: AppTheme.softTerracotta,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final canAddSchedule = user != null &&
        (user.isAdmin || _programs.any((p) => _canManageProgram(p, auth)));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Jadwal & Agenda Proker'),
        actions: [
          if (_selectedProgramId != null)
            IconButton(
              icon: const Icon(Icons.analytics_outlined),
              tooltip: 'Rekap Presensi Proker',
              onPressed: () {
                final selectedProg = _programs.cast<ProgramModel?>().firstWhere(
                      (p) => p?.id == _selectedProgramId,
                      orElse: () => null,
                    );
                Navigator.of(context).pushNamed(
                  AppRoutes.rekapPresensi,
                  arguments: {
                    'programId': _selectedProgramId,
                    'programName': selectedProg?.name,
                  },
                );
              },
            ),
          if (canAddSchedule)
            IconButton(
              icon: const Icon(Icons.add_circle_outline),
              tooltip: 'Tambah Jadwal',
              onPressed: () => _showScheduleFormDialog(),
            ),
        ],
      ),
      body: ResponsiveCenter(
        maxWidth: 1000,
        child: Column(
          children: [
          // Filter Card
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                // Filter Program Kerja
                // Menggunakan ValueKey(_programs.length) agar widget di-recreate
                // setiap kali daftar program selesai dimuat, sehingga initialValue
                // selalu cocok dengan item yang tersedia.
                DropdownButtonFormField<int?>(
                  key: ValueKey('filter_program_${_programs.length}'),
                  initialValue: _safeFilterProgramId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Filter Program Kerja',
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Seluruh Program Kerja (Sesuai Akses)'),
                    ),
                    ..._programs.map(
                      (p) => DropdownMenuItem<int?>(
                        value: p.id,
                        child: Text(
                          '${p.name} (${p.divisionName})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (val) {
                    setState(() => _selectedProgramId = val);
                    _fetchSchedules();
                  },
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    // Search Field
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: 'Cari agenda / lokasi...',
                          prefixIcon: const Icon(Icons.search, size: 20),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    _fetchSchedules();
                                  },
                                )
                              : null,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                        ),
                        onSubmitted: (_) => _fetchSchedules(),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Date Filter
                    OutlinedButton.icon(
                      icon: Icon(Icons.calendar_today,
                          size: 16,
                          color:
                              _selectedDate != null ? AppTheme.teal : Colors.grey),
                      label: Text(
                        _selectedDate != null
                            ? _formatDateShort(_selectedDate!)
                            : 'Tanggal',
                        style: TextStyle(
                          fontSize: 12,
                          color: _selectedDate != null
                              ? AppTheme.teal
                              : Colors.grey.shade800,
                        ),
                      ),
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _selectedDate ?? DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2035),
                        );
                        if (picked != null) {
                          setState(() => _selectedDate = picked);
                          _fetchSchedules();
                        }
                      },
                    ),
                    if (_selectedDate != null)
                      IconButton(
                        icon:
                            const Icon(Icons.close, size: 18, color: Colors.grey),
                        tooltip: 'Reset Tanggal',
                        onPressed: () {
                          setState(() => _selectedDate = null);
                          _fetchSchedules();
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),

          // Daftar Jadwal
          Expanded(
            child: _isLoading
                ? const Center(child: LoadingIndicator())
                : _errorMessage != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.error_outline,
                                  size: 48, color: AppTheme.softTerracotta),
                              const SizedBox(height: 12),
                              Text(_errorMessage!, textAlign: TextAlign.center),
                              const SizedBox(height: 16),
                              ElevatedButton(
                                onPressed: _fetchSchedules,
                                child: const Text('Coba Lagi'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : _schedules.isEmpty
                        ? RefreshIndicator(
                            onRefresh: _fetchSchedules,
                            child: ListView(
                              children: const [
                                SizedBox(height: 60),
                                EmptyStateWidget(
                                  message: 'Belum ada jadwal kegiatan yang ditemukan.',
                                  icon: Icons.calendar_month_outlined,
                                ),
                              ],
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: _fetchSchedules,
                            child: ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: _schedules.length,
                              itemBuilder: (ctx, idx) {
                                final s = _schedules[idx];
                                // Cari program dari daftar yang sudah ada
                                ProgramModel? program;
                                try {
                                  program = _programs
                                      .firstWhere((p) => p.id == s.programId);
                                } catch (_) {
                                  program = null;
                                }
                                final fallbackProgram = program ??
                                    ProgramModel(
                                      id: s.programId,
                                      name: s.programName ?? 'Program Kerja',
                                      divisionId: s.divisionId ?? 0,
                                      divisionName: s.divisionName ?? '',
                                      status: 'Planned',
                                      registrationType: 'Internal',
                                      membersCount: 0,
                                      schedulesCount: 0,
                                    );
                                final canManageThis =
                                    _canManageProgram(fallbackProgram, auth);
                                return _buildScheduleCard(s, canManageThis);
                              },
                            ),
                          ),
          ),
        ],
        ),
      ),
    );
  }

  Widget _buildScheduleCard(ScheduleModel s, bool canManage) {
    return Card(
      elevation: 1.5,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    s.programName ?? 'Program Kerja',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.teal,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: s.typeColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: s.typeColor, width: 0.8),
                  ),
                  child: Text(
                    s.scheduleType.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: s.typeColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              s.title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppTheme.deepNavy,
              ),
            ),
            if (s.description?.isNotEmpty == true) ...[
              const SizedBox(height: 4),
              Text(
                s.description!,
                style: const TextStyle(fontSize: 13, color: AppTheme.deepNavy),
              ),
            ],
            const Divider(height: 20),
            Row(
              children: [
                const Icon(Icons.calendar_today_outlined, size: 16, color: Colors.grey),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    s.date.isNotEmpty ? _formatDate(s.date) : '-',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.access_time_outlined, size: 16, color: Colors.grey),
                const SizedBox(width: 6),
                Text(
                  s.timeRange,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                ),
              ],
            ),
            if (s.location?.isNotEmpty == true) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.location_on_outlined, size: 16, color: Colors.grey),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      s.location!,
                      style: const TextStyle(fontSize: 12, color: AppTheme.deepNavy),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.qr_code_scanner_outlined, size: 16),
                  label: const Text('Presensi'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () {
                    Navigator.of(context).pushNamed(
                      AppRoutes.presensi,
                      arguments: {
                        'scheduleId': s.id,
                        'scheduleTitle': s.title,
                      },
                    );
                  },
                ),
                if (canManage)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton.icon(
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Ubah'),
                        onPressed: () => _showScheduleFormDialog(s),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.delete_outline,
                            size: 16, color: AppTheme.softTerracotta),
                        label: const Text('Hapus',
                            style: TextStyle(color: AppTheme.softTerracotta)),
                        onPressed: () => _handleDeleteSchedule(s),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

