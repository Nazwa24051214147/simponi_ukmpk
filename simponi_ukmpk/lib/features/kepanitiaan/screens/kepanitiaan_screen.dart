import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../../data/models/committee_model.dart';
import '../../../data/models/program_model.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../data/services/account_service.dart';
import '../../../data/services/program_service.dart';

class KepanitiaanScreen extends StatefulWidget {
  final int? initialProgramId;
  final String? initialProgramName;

  const KepanitiaanScreen({
    super.key,
    this.initialProgramId,
    this.initialProgramName,
  });

  @override
  State<KepanitiaanScreen> createState() => _KepanitiaanScreenState();
}

class _KepanitiaanScreenState extends State<KepanitiaanScreen> {
  final ProgramService _programService = ProgramService();
  final AccountService _accountService = AccountService();

  List<ProgramModel> _programs = [];
  ProgramModel? _selectedProgram;
  CommitteeStructureModel? _committee;

  bool _isLoadingPrograms = true;
  bool _isLoadingCommittee = false;
  String? _errorMessage;

  List<Map<String, dynamic>> _candidateMembers = [];

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    setState(() {
      _isLoadingPrograms = true;
      _errorMessage = null;
    });

    try {
      final prokers = await _programService.getPrograms();
      if (!mounted) return;

      ProgramModel? chosen;
      if (widget.initialProgramId != null) {
        try {
          chosen = prokers.firstWhere((p) => p.id == widget.initialProgramId);
        } catch (_) {
          chosen = prokers.isNotEmpty ? prokers.first : null;
        }
      } else if (prokers.isNotEmpty) {
        chosen = prokers.first;
      }

      setState(() {
        _programs = prokers;
        _selectedProgram = chosen;
        _isLoadingPrograms = false;
      });

      if (chosen != null) {
        _loadCommittee(chosen.id);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingPrograms = false;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _loadCommittee(int programId) async {
    setState(() {
      _isLoadingCommittee = true;
      _errorMessage = null;
    });

    try {
      final res = await _programService.getCommittee(programId);
      if (!mounted) return;
      setState(() {
        _committee = res;
        _isLoadingCommittee = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingCommittee = false;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _fetchCandidates() async {
    if (_candidateMembers.isNotEmpty) return;
    try {
      final accountsResult = await _accountService.getAccounts(perPage: 100);
      final list = accountsResult['data'] as List<dynamic>? ?? [];
      final candidates = <Map<String, dynamic>>[];
      for (final item in list) {
        if (item is! Map<String, dynamic>) continue;
        final member = item['member'] as Map<String, dynamic>?;
        if (member != null && member['id'] != null) {
          candidates.add({
            'member_id': member['id'],
            'name': item['name'] ?? 'Anggota',
            'nim': member['nim'] ?? '',
            'division': member['division']?['name'] ?? '',
          });
        }
      }
      if (mounted) {
        setState(() {
          _candidateMembers = candidates;
        });
      }
    } catch (_) {}
  }

  bool _canManage(AuthProvider auth) {
    final user = auth.user;
    if (user == null) return false;
    if (user.isAdmin) return true;
    if (user.isPengurus && _selectedProgram != null) {
      final userDiv = user.member?.divisionId;
      return userDiv != null && userDiv == _selectedProgram!.divisionId;
    }
    return false;
  }

  // --- DIALOG TAMBAH / EDIT SEKSI ---
  Future<void> _showSectionDialog([SectionModel? existingSection]) async {
    final nameCtrl = TextEditingController(text: existingSection?.name ?? '');
    final descCtrl = TextEditingController(text: existingSection?.description ?? '');
    final formKey = GlobalKey<FormState>();

    final isEdit = existingSection != null;

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEdit ? 'Ubah Seksi Panitia' : 'Tambah Seksi Panitia'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nama Seksi / Sie *',
                  hintText: 'Misal: Acara, Humas, Konsumsi, Logistik',
                ),
                validator: (v) => v == null || v.trim().isEmpty ? 'Nama seksi wajib diisi' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: descCtrl,
                decoration: const InputDecoration(
                  labelText: 'Deskripsi / Tugas (Opsional)',
                  hintText: 'Rincian tugas dan fungsi seksi',
                ),
                maxLines: 2,
              ),
            ],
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
      ),
    );

    if (result != true || _selectedProgram == null || !mounted) return;

    try {
      if (isEdit) {
        await _programService.updateSection(
          programId: _selectedProgram!.id,
          sectionId: existingSection.id,
          name: nameCtrl.text,
          description: descCtrl.text,
        );
      } else {
        await _programService.addSection(
          programId: _selectedProgram!.id,
          name: nameCtrl.text,
          description: descCtrl.text,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isEdit ? 'Seksi berhasil diperbarui.' : 'Seksi berhasil ditambahkan.'),
          backgroundColor: AppTheme.teal,
        ),
      );
      _loadCommittee(_selectedProgram!.id);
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

  // --- HAPUS SEKSI ---
  Future<void> _handleDeleteSection(SectionModel sec) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hapus Seksi ${sec.name}?'),
        content: const Text(
          'Seluruh penugasan anggota di dalam seksi ini juga akan dihapus. Lanjutkan?',
        ),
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

    if (confirm != true || _selectedProgram == null || !mounted) return;

    try {
      await _programService.deleteSection(
        programId: _selectedProgram!.id,
        sectionId: sec.id,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Seksi ${sec.name} berhasil dihapus.'),
          backgroundColor: AppTheme.teal,
        ),
      );
      _loadCommittee(_selectedProgram!.id);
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

  // --- DIALOG TAMBAH / EDIT ANGGOTA PANITIA (ASSIGNMENT) ---
  Future<void> _showAssignmentDialog({
    int? defaultSectionId,
    CommitteeMemberModel? existingAssignment,
  }) async {
    await _fetchCandidates();
    if (!mounted) return;

    final isEdit = existingAssignment != null;
    int? selectedMemberId = existingAssignment?.memberId;
    int? selectedSecId = defaultSectionId;
    String assignmentRole = existingAssignment?.isCoordinator == true
        ? 'Koordinator'
        : (existingAssignment?.roleTitle ?? 'Anggota Sie');

    final roleCtrl = TextEditingController(text: assignmentRole);
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          return AlertDialog(
            title: Text(isEdit ? 'Ubah Penugasan Panitia' : 'Tambah Anggota Panitia'),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!isEdit) ...[
                      DropdownButtonFormField<int>(
                        initialValue: selectedMemberId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Pilih Anggota *',
                        ),
                        items: _candidateMembers.map((c) {
                          final name = c['name'] ?? '';
                          final nim = c['nim'] != null && c['nim'] != '' ? ' (${c['nim']})' : '';
                          return DropdownMenuItem<int>(
                            value: c['member_id'] as int,
                            child: Text(
                              '$name$nim',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          setDialogState(() => selectedMemberId = val);
                        },
                        validator: (v) => v == null ? 'Pilih anggota terlebih dahulu' : null,
                      ),
                      const SizedBox(height: 12),
                    ] else ...[
                      Text(
                        'Nama: ${existingAssignment.name}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      if (existingAssignment.nim?.isNotEmpty == true)
                        Text(
                          'NIM: ${existingAssignment.nim}',
                          style: const TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                      const SizedBox(height: 12),
                    ],
                    DropdownButtonFormField<int?>(
                      initialValue: selectedSecId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Seksi / Sie',
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('Tanpa Seksi (Umum/BPH)', style: TextStyle(fontSize: 13)),
                        ),
                        ...(_committee?.sections ?? []).map((s) {
                          return DropdownMenuItem<int?>(
                            value: s.id,
                            child: Text(s.name, style: const TextStyle(fontSize: 13)),
                          );
                        }),
                      ],
                      onChanged: (val) {
                        setDialogState(() => selectedSecId = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        FilterChip(
                          label: const Text('Koordinator'),
                          selected: roleCtrl.text == 'Koordinator',
                          onSelected: (sel) {
                            if (sel) {
                              setDialogState(() => roleCtrl.text = 'Koordinator');
                            }
                          },
                        ),
                        const SizedBox(width: 8),
                        FilterChip(
                          label: const Text('Anggota Sie'),
                          selected: roleCtrl.text == 'Anggota Sie',
                          onSelected: (sel) {
                            if (sel) {
                              setDialogState(() => roleCtrl.text = 'Anggota Sie');
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: roleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Jabatan / Peran Spesifik *',
                        hintText: 'Contoh: Koordinator, Anggota Sie, MC, Notulen',
                      ),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Jabatan panitia wajib diisi' : null,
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
                child: Text(isEdit ? 'Simpan' : 'Tugaskan'),
              ),
            ],
          );
        },
      ),
    );

    if (result != true || _selectedProgram == null || !mounted) return;

    try {
      if (isEdit && existingAssignment.assignmentId != null) {
        await _programService.updateAssignment(
          programId: _selectedProgram!.id,
          assignmentId: existingAssignment.assignmentId!,
          sectionId: selectedSecId,
          assignmentName: roleCtrl.text,
        );
      } else if (selectedMemberId != null) {
        await _programService.addAssignment(
          programId: _selectedProgram!.id,
          memberId: selectedMemberId!,
          sectionId: selectedSecId,
          assignmentName: roleCtrl.text,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEdit ? 'Penugasan berhasil diperbarui.' : 'Anggota panitia berhasil ditambahkan.',
          ),
          backgroundColor: AppTheme.teal,
        ),
      );
      _loadCommittee(_selectedProgram!.id);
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

  // --- HAPUS ANGGOTA PANITIA ---
  Future<void> _handleDeleteAssignment(CommitteeMemberModel a) async {
    if (a.assignmentId == null || _selectedProgram == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus dari Panitia?'),
        content: Text('Hapus "${a.name}" dari penugasan kepanitiaan?'),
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
      await _programService.deleteAssignment(
        programId: _selectedProgram!.id,
        assignmentId: a.assignmentId!,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${a.name} berhasil dihapus dari kepanitiaan.'),
          backgroundColor: AppTheme.teal,
        ),
      );
      _loadCommittee(_selectedProgram!.id);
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
    final canManage = _canManage(auth);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kepanitiaan Proker'),
        actions: [
          if (_selectedProgram != null && canManage)
            IconButton(
              icon: const Icon(Icons.add_circle_outline),
              tooltip: 'Tambah Seksi',
              onPressed: () => _showSectionDialog(),
            ),
        ],
      ),
      body: _isLoadingPrograms
          ? const Center(child: LoadingIndicator())
          : _programs.isEmpty
              ? const Center(
                  child: EmptyStateWidget(
                    message: 'Belum ada program kerja yang tersedia.',
                    icon: Icons.assignment_outlined,
                  ),
                )
              : ResponsiveCenter(
                  maxWidth: 1000,
                  child: Column(
                    children: [
                    // Program Selector Dropdown Card
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                      child: Row(
                        children: [
                          const Icon(Icons.event_note, color: AppTheme.deepNavy, size: 22),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<ProgramModel>(
                                isExpanded: true,
                                value: _selectedProgram,
                                items: _programs.map((p) {
                                  return DropdownMenuItem<ProgramModel>(
                                    value: p,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          p.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                            color: AppTheme.deepNavy,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          'Divisi: ${p.divisionName} â€¢ Status: ${p.statusLabel}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => _selectedProgram = val);
                                    _loadCommittee(val.id);
                                  }
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Konten Struktur Kepanitiaan
                    Expanded(
                      child: _isLoadingCommittee
                          ? const Center(child: LoadingIndicator())
                          : _errorMessage != null
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(24.0),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        const Icon(
                                          Icons.error_outline,
                                          size: 48,
                                          color: AppTheme.softTerracotta,
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          _errorMessage!,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(color: Colors.black87),
                                        ),
                                        const SizedBox(height: 16),
                                        ElevatedButton(
                                          onPressed: () {
                                            if (_selectedProgram != null) {
                                              _loadCommittee(_selectedProgram!.id);
                                            }
                                          },
                                          child: const Text('Coba Lagi'),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : _committee == null
                                  ? const Center(
                                      child: EmptyStateWidget(
                                        message: 'Struktur kepanitiaan belum diatur.',
                                        icon: Icons.groups_outlined,
                                      ),
                                    )
                                  : RefreshIndicator(
                                      onRefresh: () async {
                                        if (_selectedProgram != null) {
                                          await _loadCommittee(_selectedProgram!.id);
                                        }
                                      },
                                      child: ListView(
                                        padding: const EdgeInsets.all(16),
                                        children: [
                                          // 1. SC & PIC Header
                                          _buildExecutiveSection(canManage),
                                          const SizedBox(height: 16),

                                          // 2. Seksi-seksi Panitia (Sections)
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                'Seksi & Pembagian Tugas (${_committee!.sections.length})',
                                                style: const TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppTheme.deepNavy,
                                                ),
                                              ),
                                              if (canManage)
                                                TextButton.icon(
                                                  icon: const Icon(Icons.add, size: 16),
                                                  label: const Text('Tambah Sie'),
                                                  onPressed: () => _showSectionDialog(),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),

                                          if (_committee!.sections.isEmpty)
                                            Card(
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(10),
                                              ),
                                              child: Padding(
                                                padding: const EdgeInsets.all(20.0),
                                                child: Center(
                                                  child: Column(
                                                    children: [
                                                      const Icon(
                                                        Icons.view_agenda_outlined,
                                                        color: Colors.grey,
                                                        size: 36,
                                                      ),
                                                      const SizedBox(height: 8),
                                                      const Text(
                                                        'Belum ada seksi panitia yang dibentuk.',
                                                        style: TextStyle(color: Colors.grey),
                                                      ),
                                                      if (canManage) ...[
                                                        const SizedBox(height: 10),
                                                        ElevatedButton.icon(
                                                          icon: const Icon(Icons.add, size: 16),
                                                          label: const Text('Buat Seksi Pertama'),
                                                          style: ElevatedButton.styleFrom(
                                                            backgroundColor: AppTheme.teal,
                                                          ),
                                                          onPressed: () => _showSectionDialog(),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            )
                                          else
                                            ..._committee!.sections.map(
                                              (sec) => _buildSectionCard(sec, canManage),
                                            ),

                                          // 3. Panitia Umum / Non-sie
                                          if (_committee!.generalAssignments.isNotEmpty || canManage) ...[
                                            const SizedBox(height: 16),
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                const Expanded(
                                                  child: Text(
                                                    'Penugasan Umum & Khusus',
                                                    style: TextStyle(
                                                      fontSize: 16,
                                                      fontWeight: FontWeight.bold,
                                                      color: AppTheme.deepNavy,
                                                    ),
                                                  ),
                                                ),
                                                if (canManage)
                                                  TextButton.icon(
                                                    icon: const Icon(Icons.person_add, size: 16),
                                                    label: const Text('Tugaskan'),
                                                    onPressed: () => _showAssignmentDialog(),
                                                  ),
                                              ],
                                            ),
                                            const SizedBox(height: 8),
                                            if (_committee!.generalAssignments.isEmpty)
                                              const Padding(
                                                padding: EdgeInsets.symmetric(vertical: 8.0),
                                                child: Text(
                                                  'Tidak ada penugasan panitia khusus di luar seksi.',
                                                  style: TextStyle(
                                                    color: Colors.grey,
                                                    fontSize: 12,
                                                    fontStyle: FontStyle.italic,
                                                  ),
                                                ),
                                              )
                                            else
                                              Card(
                                                shape: RoundedRectangleBorder(
                                                  borderRadius: BorderRadius.circular(10),
                                                ),
                                                child: Column(
                                                  children: _committee!.generalAssignments.map((a) {
                                                    return _buildAssignmentTile(a, null, canManage);
                                                  }).toList(),
                                                ),
                                              ),
                                          ],

                                          const SizedBox(height: 24),
                                        ],
                                      ),
                                    ),
                    ),
                  ],
                  ),
                ),
    );
  }

  // --- KARTU EKSEKUTIF (SC OTOMATIS & PIC) ---
  Widget _buildExecutiveSection(bool canManage) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.shield_outlined, color: AppTheme.teal, size: 20),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Struktur Pimpinan Kepanitiaan',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.deepNavy,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppTheme.teal.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${_committee!.totalCommitteeCount} Panitia',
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

            // Steering Committee (SC)
            const Text(
              'STEERING COMMITTEE (SC)',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
                color: AppTheme.deepNavy,
              ),
            ),
            const SizedBox(height: 6),
            if (_committee!.steeringCommittee.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 4.0),
                child: Text(
                  'Pengurus divisi penyelenggara belum memiliki Kadiv/Wakadiv aktif.',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              )
            else
              ..._committee!.steeringCommittee.map(
                (sc) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: AppTheme.deepNavy.withValues(alpha: 0.1),
                    child: const Icon(Icons.person, color: AppTheme.deepNavy, size: 18),
                  ),
                  title: Text(
                    sc.name,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  subtitle: Text(
                    '${sc.position ?? "Pengurus"} â€¢ NIM: ${sc.nim ?? "-"}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: const Text(
                      'Otomatis (Kadiv/Wakadiv)',
                      style: TextStyle(fontSize: 10, color: Colors.blue),
                    ),
                  ),
                ),
              ),

            const SizedBox(height: 12),

            // Ketua Pelaksana (PIC)
            const Text(
              'KETUA PELAKSANA (PIC / ORGANIZING COMMITTEE)',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
                color: AppTheme.deepNavy,
              ),
            ),
            const SizedBox(height: 6),
            if (_committee!.pic != null)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  backgroundColor: AppTheme.teal.withValues(alpha: 0.15),
                  child: const Icon(Icons.star, color: AppTheme.teal, size: 18),
                ),
                title: Text(
                  _committee!.pic!.name,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                subtitle: Text(
                  'NIM: ${_committee!.pic!.nim ?? "-"} â€¢ Divisi: ${_committee!.pic!.divisionName ?? "-"}',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppTheme.teal.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: AppTheme.teal),
                  ),
                  child: const Text(
                    'Ketua Pelaksana',
                    style: TextStyle(fontSize: 10, color: AppTheme.teal, fontWeight: FontWeight.bold),
                  ),
                ),
              )
            else
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 4.0),
                child: Text(
                  'Ketua Pelaksana (PIC) belum ditentukan pada program kerja ini.',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // --- KARTU SEKSI PANITIA ---
  Widget _buildSectionCard(SectionModel sec, bool canManage) {
    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ExpansionTile(
        initiallyExpanded: true,
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: CircleAvatar(
          radius: 16,
          backgroundColor: AppTheme.teal.withValues(alpha: 0.1),
          child: const Icon(Icons.group_work, color: AppTheme.teal, size: 18),
        ),
        title: Text(
          'Sie ${sec.name}',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppTheme.deepNavy),
        ),
        subtitle: Text(
          '${sec.totalMembers} orang â€¢ ${sec.coordinators.isNotEmpty ? "Kord: ${sec.coordinators.first.name}" : "Belum ada koordinator"}',
          style: const TextStyle(fontSize: 12, color: AppTheme.deepNavy),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (canManage) ...[
              IconButton(
                icon: const Icon(Icons.person_add_alt_1, size: 20, color: AppTheme.teal),
                tooltip: 'Tambah Anggota ke Sie ini',
                onPressed: () => _showAssignmentDialog(defaultSectionId: sec.id),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, size: 20),
                onSelected: (val) {
                  if (val == 'edit') {
                    _showSectionDialog(sec);
                  } else if (val == 'delete') {
                    _handleDeleteSection(sec);
                  }
                },
                itemBuilder: (ctx) => [
                  const PopupMenuItem<String>(value: 'edit', child: Text('Ubah Nama Seksi')),
                  const PopupMenuItem<String>(
                    value: 'delete',
                    child: Text('Hapus Seksi', style: TextStyle(color: Colors.red)),
                  ),
                ],
              ),
            ],
          ],
        ),
        children: [
          if (sec.description?.isNotEmpty == true)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  sec.description!,
                  style: const TextStyle(fontSize: 12, color: Colors.black54, fontStyle: FontStyle.italic),
                ),
              ),
            ),
          const Divider(height: 8),
          if (sec.assignments.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Center(
                child: Column(
                  children: [
                    const Text(
                      'Belum ada anggota yang ditugaskan di seksi ini.',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                    if (canManage)
                      TextButton.icon(
                        icon: const Icon(Icons.add, size: 14),
                        label: const Text('Tugaskan Anggota'),
                        onPressed: () => _showAssignmentDialog(defaultSectionId: sec.id),
                      ),
                  ],
                ),
              ),
            )
          else ...[
            // Koordinator
            if (sec.coordinators.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'KOORDINATOR SIE',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                      color: AppTheme.teal,
                    ),
                  ),
                ),
              ),
              ...sec.coordinators.map((c) => _buildAssignmentTile(c, sec.id, canManage)),
            ],
            // Anggota
            if (sec.members.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'ANGGOTA SIE',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                      color: AppTheme.deepNavy,
                    ),
                  ),
                ),
              ),
              ...sec.members.map((m) => _buildAssignmentTile(m, sec.id, canManage)),
            ],
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  // --- TILE ITEM ANGGOTA PANITIA ---
  Widget _buildAssignmentTile(CommitteeMemberModel a, int? sectionId, bool canManage) {
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
      leading: CircleAvatar(
        radius: 14,
        backgroundColor: a.isCoordinator
            ? AppTheme.teal.withValues(alpha: 0.2)
            : Colors.grey.withValues(alpha: 0.15),
        child: Icon(
          a.isCoordinator ? Icons.star_border : Icons.person_outline,
          size: 16,
          color: a.isCoordinator ? AppTheme.teal : Colors.grey.shade700,
        ),
      ),
      title: Text(
        a.name,
        style: TextStyle(
          fontSize: 13,
          fontWeight: a.isCoordinator ? FontWeight.bold : FontWeight.w500,
        ),
      ),
      subtitle: Text(
        '${a.roleTitle}${a.nim?.isNotEmpty == true ? " â€¢ ${a.nim}" : ""}${a.divisionName?.isNotEmpty == true ? " â€¢ ${a.divisionName}" : ""}',
        style: const TextStyle(fontSize: 11),
      ),
      trailing: canManage
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 16, color: Colors.blueGrey),
                  tooltip: 'Ubah Peran',
                  onPressed: () => _showAssignmentDialog(
                    defaultSectionId: sectionId,
                    existingAssignment: a,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 16, color: AppTheme.softTerracotta),
                  tooltip: 'Hapus Panitia',
                  onPressed: () => _handleDeleteAssignment(a),
                ),
              ],
            )
          : null,
    );
  }
}

