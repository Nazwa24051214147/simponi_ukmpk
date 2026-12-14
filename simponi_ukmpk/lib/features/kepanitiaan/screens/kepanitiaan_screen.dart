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
      int page = 1;
      int lastPage = 1;
      final candidates = <Map<String, dynamic>>[];
      final seenMemberIds = <int>{};

      do {
        final accountsResult = await _accountService.getAccounts(
          page: page,
          perPage: 200,
        );
        lastPage = (accountsResult['last_page'] as num?)?.toInt() ?? 1;
        final list = accountsResult['data'] as List<dynamic>? ?? [];

        for (final item in list) {
          if (item is! Map<String, dynamic>) continue;
          final isActive = item['is_active'] == true || item['is_active'] == 1;
          if (!isActive) continue;

          final member = item['member'] as Map<String, dynamic>?;
          final memberId = member?['id'] is int
              ? member!['id'] as int
              : int.tryParse(member?['id']?.toString() ?? '');
          if (memberId == null || !seenMemberIds.add(memberId)) continue;

          candidates.add({
            'member_id': memberId,
            'name': (item['name'] ?? 'Anggota').toString(),
            'nim': (member?['nim'] ?? '').toString(),
            'division': (member?['division']?['name'] ?? '').toString(),
          });
        }
        page++;
      } while (page <= lastPage);

      if (mounted) {
        setState(() {
          _candidateMembers = candidates;
        });
      }
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> _showMemberSearchDialog(
    BuildContext parentContext, {
    int? currentSelectedId,
  }) async {
    final searchCtrl = TextEditingController();

    final chosen = await showDialog<Map<String, dynamic>>(
      context: parentContext,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setModalState) {
            final query = searchCtrl.text.trim().toLowerCase();
            final filtered = query.isEmpty
                ? _candidateMembers
                : _candidateMembers.where((c) {
                    final name = (c['name'] ?? '').toString().toLowerCase();
                    final nim = (c['nim'] ?? '').toString().toLowerCase();
                    final div = (c['division'] ?? '').toString().toLowerCase();
                    return name.contains(query) ||
                        nim.contains(query) ||
                        div.contains(query);
                  }).toList();

            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 460,
                  maxHeight: MediaQuery.sizeOf(dialogCtx).height * 0.72,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 14, 10, 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Pilih Anggota Panitia',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.deepNavy,
                                  ),
                                ),
                                Text(
                                  '${_candidateMembers.length} anggota tersedia',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.deepNavy
                                        .withValues(alpha: 0.65),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded),
                            color: AppTheme.deepNavy,
                            onPressed: () => Navigator.of(ctx).pop(),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      child: TextField(
                        controller: searchCtrl,
                        autofocus: true,
                        onChanged: (_) => setModalState(() {}),
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppTheme.deepNavy,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Cari nama atau NIM anggota...',
                          hintStyle: TextStyle(
                            fontSize: 13.5,
                            color: AppTheme.deepNavy.withValues(alpha: 0.48),
                          ),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            color: AppTheme.deepNavy.withValues(alpha: 0.65),
                          ),
                          suffixIcon: searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded),
                                  onPressed: () {
                                    searchCtrl.clear();
                                    setModalState(() {});
                                  },
                                )
                              : null,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const Divider(height: 8),
                    Expanded(
                      child: filtered.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Text(
                                  'Tidak ada anggota yang cocok.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.deepNavy
                                        .withValues(alpha: 0.65),
                                  ),
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 1),
                              itemBuilder: (_, index) {
                                final c = filtered[index];
                                final memberId = c['member_id'] as int;
                                final name = c['name'] as String;
                                final nim = c['nim'] as String;
                                final division = c['division'] as String;
                                final isSelected =
                                    memberId == currentSelectedId;

                                final subParts = <String>[
                                  if (nim.isNotEmpty && nim != '-') 'NIM: $nim',
                                  if (division.isNotEmpty) division,
                                ];

                                return ListTile(
                                  dense: true,
                                  selected: isSelected,
                                  selectedTileColor:
                                      AppTheme.teal.withValues(alpha: 0.08),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  leading: CircleAvatar(
                                    radius: 16,
                                    backgroundColor: isSelected
                                        ? AppTheme.teal
                                        : AppTheme.teal.withValues(alpha: 0.14),
                                    child: Text(
                                      name.isNotEmpty
                                          ? name[0].toUpperCase()
                                          : '?',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.bold,
                                        color: isSelected
                                            ? Colors.white
                                            : AppTheme.teal,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: AppTheme.deepNavy,
                                    ),
                                  ),
                                  subtitle: subParts.isNotEmpty
                                      ? Text(
                                          subParts.join(' • '),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: AppTheme.deepNavy
                                                .withValues(alpha: 0.68),
                                          ),
                                        )
                                      : null,
                                  trailing: isSelected
                                      ? const Icon(
                                          Icons.check_circle_rounded,
                                          color: AppTheme.teal,
                                          size: 20,
                                        )
                                      : null,
                                  onTap: () => Navigator.of(ctx).pop(c),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    searchCtrl.dispose();
    return chosen;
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
                      FormField<int>(
                        initialValue: selectedMemberId,
                        validator: (v) =>
                            v == null ? 'Pilih anggota terlebih dahulu' : null,
                        builder: (fieldState) {
                          final selectedCandidate = selectedMemberId == null
                              ? null
                              : _candidateMembers
                                  .where(
                                    (c) => c['member_id'] == selectedMemberId,
                                  )
                                  .firstOrNull;
                          final displayText = selectedCandidate == null
                              ? 'Cari nama atau NIM anggota...'
                              : '${selectedCandidate['name']}${(selectedCandidate['nim'] ?? '').toString().isNotEmpty && selectedCandidate['nim'] != '-' ? ' (${selectedCandidate['nim']})' : ''}';

                          return InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () async {
                              final picked = await _showMemberSearchDialog(
                                dialogCtx,
                                currentSelectedId: selectedMemberId,
                              );
                              if (picked != null) {
                                final pickedId = picked['member_id'] as int;
                                setDialogState(
                                  () => selectedMemberId = pickedId,
                                );
                                fieldState.didChange(pickedId);
                              }
                            },
                            child: InputDecorator(
                              decoration: InputDecoration(
                                labelText: 'Pilih Anggota *',
                                errorText: fieldState.errorText,
                                prefixIcon: const Icon(
                                  Icons.person_search_rounded,
                                  size: 20,
                                  color: AppTheme.teal,
                                ),
                                suffixIcon: const Icon(
                                  Icons.arrow_drop_down_rounded,
                                  color: AppTheme.deepNavy,
                                ),
                              ),
                              child: Text(
                                displayText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: selectedCandidate == null
                                      ? AppTheme.deepNavy
                                          .withValues(alpha: 0.55)
                                      : AppTheme.deepNavy,
                                  fontWeight: selectedCandidate == null
                                      ? FontWeight.normal
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                          );
                        },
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
      backgroundColor: const Color(0xFFF3F6FA),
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
                      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppTheme.deepNavy.withValues(alpha: 0.08),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.deepNavy.withValues(alpha: 0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppTheme.teal.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.event_note_rounded,
                              color: AppTheme.teal,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<ProgramModel>(
                                isExpanded: true,
                                itemHeight: 56,
                                value: _selectedProgram,
                                items: _programs.map((p) {
                                  return DropdownMenuItem<ProgramModel>(
                                    value: p,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          p.name,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                            color: AppTheme.deepNavy,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Divisi: ${p.divisionName} • Status: ${p.statusLabel}',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: AppTheme.deepNavy.withValues(alpha: 0.68),
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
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
                                          style: const TextStyle(
                                            color: AppTheme.deepNavy,
                                          ),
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
                                      color: AppTheme.teal,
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
                                          const SizedBox(height: 18),

                                          // 2. Seksi-seksi Panitia (Sections)
                                          Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  'Seksi & Pembagian Tugas (${_committee!.sections.length})',
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 15.5,
                                                    fontWeight: FontWeight.w800,
                                                    color: AppTheme.deepNavy,
                                                  ),
                                                ),
                                              ),
                                              if (canManage)
                                                TextButton.icon(
                                                  icon: const Icon(Icons.add, size: 16),
                                                  label: const Text('Tambah Sie'),
                                                  style: TextButton.styleFrom(
                                                    foregroundColor: AppTheme.teal,
                                                  ),
                                                  onPressed: () => _showSectionDialog(),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),

                                          if (_committee!.sections.isEmpty)
                                            Container(
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius: BorderRadius.circular(16),
                                                border: Border.all(
                                                  color: AppTheme.deepNavy.withValues(alpha: 0.07),
                                                ),
                                              ),
                                              child: Padding(
                                                padding: const EdgeInsets.all(20.0),
                                                child: Center(
                                                  child: Column(
                                                    children: [
                                                      Icon(
                                                        Icons.view_agenda_outlined,
                                                        color: AppTheme.deepNavy.withValues(alpha: 0.45),
                                                        size: 36,
                                                      ),
                                                      const SizedBox(height: 8),
                                                      Text(
                                                        'Belum ada seksi panitia yang dibentuk.',
                                                        textAlign: TextAlign.center,
                                                        style: TextStyle(
                                                          color: AppTheme.deepNavy.withValues(alpha: 0.70),
                                                        ),
                                                      ),
                                                      if (canManage) ...[
                                                        const SizedBox(height: 12),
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
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 15.5,
                                                      fontWeight: FontWeight.w800,
                                                      color: AppTheme.deepNavy,
                                                    ),
                                                  ),
                                                ),
                                                if (canManage)
                                                  TextButton.icon(
                                                    icon: const Icon(Icons.person_add, size: 16),
                                                    label: const Text('Tugaskan'),
                                                    style: TextButton.styleFrom(
                                                      foregroundColor: AppTheme.teal,
                                                    ),
                                                    onPressed: () => _showAssignmentDialog(),
                                                  ),
                                              ],
                                            ),
                                            const SizedBox(height: 8),
                                            if (_committee!.generalAssignments.isEmpty)
                                              Padding(
                                                padding: const EdgeInsets.symmetric(vertical: 8.0),
                                                child: Text(
                                                  'Tidak ada penugasan panitia khusus di luar seksi.',
                                                  style: TextStyle(
                                                    color: AppTheme.deepNavy.withValues(alpha: 0.65),
                                                    fontSize: 12.5,
                                                    fontStyle: FontStyle.italic,
                                                  ),
                                                ),
                                              )
                                            else
                                              Container(
                                                decoration: BoxDecoration(
                                                  color: Colors.white,
                                                  borderRadius: BorderRadius.circular(16),
                                                  border: Border.all(
                                                    color: AppTheme.deepNavy.withValues(alpha: 0.07),
                                                  ),
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: AppTheme.deepNavy.withValues(alpha: 0.04),
                                                      blurRadius: 10,
                                                      offset: const Offset(0, 3),
                                                    ),
                                                  ],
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
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.deepNavy.withValues(alpha: 0.07),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.deepNavy.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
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
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.deepNavy,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppTheme.teal.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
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
            const SizedBox(height: 8),
            if (_committee!.steeringCommittee.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                child: Text(
                  'Belum ada pengurus SC otomatis yang aktif pada divisi penyelenggara.',
                  style: TextStyle(
                    color: AppTheme.deepNavy.withValues(alpha: 0.65),
                    fontSize: 12.5,
                  ),
                ),
              )
            else
              ..._committee!.steeringCommittee.map(
                (sc) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6.0),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: AppTheme.deepNavy.withValues(alpha: 0.10),
                        child: const Icon(
                          Icons.person_rounded,
                          color: AppTheme.deepNavy,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              sc.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                                color: AppTheme.deepNavy,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${sc.position ?? "Pengurus"} • NIM: ${sc.nim ?? "-"}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.deepNavy.withValues(alpha: 0.72),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.deepNavy.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'SC Otomatis',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.deepNavy,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 14),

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
            const SizedBox(height: 8),
            if (_committee!.pic != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: AppTheme.teal.withValues(alpha: 0.14),
                      child: const Icon(
                        Icons.star_rounded,
                        color: AppTheme.teal,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _committee!.pic!.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              color: AppTheme.deepNavy,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'NIM: ${_committee!.pic!.nim ?? "-"} • Divisi: ${_committee!.pic!.divisionName ?? "-"}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.deepNavy.withValues(alpha: 0.72),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.teal.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppTheme.teal.withValues(alpha: 0.5),
                        ),
                      ),
                      child: const Text(
                        'Ketua Pelaksana',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: AppTheme.teal,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                child: Text(
                  'Ketua Pelaksana (PIC) belum ditentukan pada program kerja ini.',
                  style: TextStyle(
                    color: AppTheme.deepNavy.withValues(alpha: 0.65),
                    fontSize: 12.5,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // --- KARTU SEKSI PANITIA ---
  Widget _buildSectionCard(SectionModel sec, bool canManage) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.deepNavy.withValues(alpha: 0.07),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.deepNavy.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: true,
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: CircleAvatar(
          radius: 17,
          backgroundColor: AppTheme.teal.withValues(alpha: 0.12),
          child: const Icon(Icons.group_work_rounded, color: AppTheme.teal, size: 18),
        ),
        title: Text(
          'Sie ${sec.name}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 15,
            color: AppTheme.deepNavy,
          ),
        ),
        subtitle: Text(
          '${sec.totalMembers} orang • ${sec.coordinators.isNotEmpty ? "Kord: ${sec.coordinators.first.name}" : "Belum ada koordinator"}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            color: AppTheme.deepNavy.withValues(alpha: 0.72),
          ),
        ),
        trailing: canManage
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.person_add_alt_1,
                      size: 20,
                      color: AppTheme.teal,
                    ),
                    tooltip: 'Tambah Anggota ke Sie ini',
                    onPressed: () =>
                        _showAssignmentDialog(defaultSectionId: sec.id),
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(
                      Icons.more_vert,
                      size: 20,
                      color: AppTheme.deepNavy,
                    ),
                    onSelected: (val) {
                      if (val == 'edit') {
                        _showSectionDialog(sec);
                      } else if (val == 'delete') {
                        _handleDeleteSection(sec);
                      }
                    },
                    itemBuilder: (ctx) => [
                      const PopupMenuItem<String>(
                        value: 'edit',
                        child: Text('Ubah Nama Seksi'),
                      ),
                      const PopupMenuItem<String>(
                        value: 'delete',
                        child: Text(
                          'Hapus Seksi',
                          style: TextStyle(color: AppTheme.softTerracotta),
                        ),
                      ),
                    ],
                  ),
                ],
              )
            : null,
        children: [
          if (sec.description?.isNotEmpty == true)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  sec.description!,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.deepNavy.withValues(alpha: 0.72),
                    fontStyle: FontStyle.italic,
                  ),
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
                    Text(
                      'Belum ada anggota yang ditugaskan di seksi ini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppTheme.deepNavy.withValues(alpha: 0.65),
                        fontSize: 12.5,
                      ),
                    ),
                    if (canManage) ...[
                      const SizedBox(height: 6),
                      TextButton.icon(
                        icon: const Icon(Icons.add, size: 15),
                        label: const Text('Tugaskan Anggota'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppTheme.teal,
                        ),
                        onPressed: () =>
                            _showAssignmentDialog(defaultSectionId: sec.id),
                      ),
                    ],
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
        radius: 15,
        backgroundColor: a.isCoordinator
            ? AppTheme.teal.withValues(alpha: 0.16)
            : AppTheme.deepNavy.withValues(alpha: 0.08),
        child: Icon(
          a.isCoordinator ? Icons.star_rounded : Icons.person_outline_rounded,
          size: 16,
          color: a.isCoordinator ? AppTheme.teal : AppTheme.deepNavy,
        ),
      ),
      title: Text(
        a.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13.5,
          color: AppTheme.deepNavy,
          fontWeight: a.isCoordinator ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      subtitle: Text(
        '${a.roleTitle}${a.nim?.isNotEmpty == true ? " • ${a.nim}" : ""}${a.divisionName?.isNotEmpty == true ? " • ${a.divisionName}" : ""}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11.5,
          color: AppTheme.deepNavy.withValues(alpha: 0.70),
        ),
      ),
      trailing: canManage
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 17,
                    color: AppTheme.deepNavy.withValues(alpha: 0.72),
                  ),
                  tooltip: 'Ubah Peran',
                  onPressed: () => _showAssignmentDialog(
                    defaultSectionId: sectionId,
                    existingAssignment: a,
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 17,
                    color: AppTheme.softTerracotta,
                  ),
                  tooltip: 'Hapus Panitia',
                  onPressed: () => _handleDeleteAssignment(a),
                ),
              ],
            )
          : null,
    );
  }
}

