import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/error_state.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../../data/models/program_model.dart';
import '../../../data/services/account_service.dart';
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
  final AccountService _accountService = AccountService();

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

  Future<void> _showAddParticipantSheet() async {
    final program = _program;
    if (program == null) return;

    final isQuotaFull = program.quota != null &&
        program.quota! > 0 &&
        program.membersCount >= program.quota!;
    if (isQuotaFull) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Kuota peserta (${program.quota}) sudah penuh.',
          ),
          backgroundColor: AppTheme.softTerracotta,
        ),
      );
      return;
    }

    final currentList =
        _participants.isNotEmpty ? _participants : program.participants;
    final activeMemberIds = currentList
        .where((part) => part.isActive)
        .map((part) => part.memberId)
        .toSet();

    final searchCtrl = TextEditingController();
    List<Map<String, dynamic>> allMembers = [];
    bool isLoadingMembers = true;
    String? loadError;
    int? submittingMemberId;

    Future<void> fetchMembers(StateSetter setModalState) async {
      setModalState(() {
        isLoadingMembers = true;
        loadError = null;
      });
      try {
        final result = await _accountService.getAccounts(perPage: 200);
        final rawList = result['data'] as List<dynamic>? ?? [];
        final parsed = <Map<String, dynamic>>[];

        for (final item in rawList) {
          if (item is! Map<String, dynamic>) continue;
          final isActiveAccount =
              item['is_active'] == true || item['is_active'] == 1;
          if (!isActiveAccount) continue;

          final member = item['member'] as Map<String, dynamic>?;
          final memberId = member?['id'] is int
              ? member!['id'] as int
              : int.tryParse(member?['id']?.toString() ?? '');
          if (memberId == null) continue;

          final division = member?['division'] as Map<String, dynamic>?;
          parsed.add({
            'member_id': memberId,
            'name': (item['name'] ?? 'Anggota').toString(),
            'email': (item['email'] ?? '').toString(),
            'nim': (member?['nim'] ?? '').toString(),
            'division': (division?['name'] ?? '').toString(),
          });
        }

        setModalState(() {
          allMembers = parsed;
          isLoadingMembers = false;
        });
      } catch (e) {
        setModalState(() {
          loadError = e.toString().replaceFirst('Exception: ', '');
          isLoadingMembers = false;
        });
      }
    }

    bool didStartLoad = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            if (!didStartLoad) {
              didStartLoad = true;
              Future.microtask(() => fetchMembers(setModalState));
            }

            final query = searchCtrl.text.trim().toLowerCase();
            final filtered = query.isEmpty
                ? allMembers
                : allMembers.where((m) {
                    return m['name'].toString().toLowerCase().contains(query) ||
                        m['nim'].toString().toLowerCase().contains(query) ||
                        m['email'].toString().toLowerCase().contains(query) ||
                        m['division'].toString().toLowerCase().contains(query);
                  }).toList();

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(modalCtx).viewInsets.bottom,
                ),
                child: SizedBox(
                  height: MediaQuery.sizeOf(modalCtx).height * 0.78,
                  child: Column(
                    children: [
                      const SizedBox(height: 10),
                      Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppTheme.deepNavy.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 14, 10, 8),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Tambah Peserta Manual',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: AppTheme.deepNavy,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Pilih anggota aktif dari database',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.teal,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close_rounded),
                              color: AppTheme.deepNavy,
                              onPressed: submittingMemberId != null
                                  ? null
                                  : () => Navigator.of(sheetCtx).pop(),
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
                          onChanged: (_) => setModalState(() {}),
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppTheme.deepNavy,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Cari nama, NIM, email, atau divisi...',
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
                              horizontal: 14,
                              vertical: 11,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const Divider(height: 12),
                      Expanded(
                        child: isLoadingMembers
                            ? const LoadingIndicator(
                                message: 'Memuat daftar anggota...',
                              )
                            : loadError != null
                                ? ErrorStateWidget(
                                    message: loadError!,
                                    onRetry: () => fetchMembers(setModalState),
                                  )
                                : filtered.isEmpty
                                    ? Center(
                                        child: Text(
                                          'Tidak ada anggota yang sesuai.',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: AppTheme.deepNavy
                                                .withValues(alpha: 0.65),
                                          ),
                                        ),
                                      )
                                    : ListView.separated(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        itemCount: filtered.length,
                                        separatorBuilder: (_, _) =>
                                            const Divider(height: 1),
                                        itemBuilder: (_, index) {
                                          final m = filtered[index];
                                          final memberId =
                                              m['member_id'] as int;
                                          final name = m['name'] as String;
                                          final nim = m['nim'] as String;
                                          final division =
                                              m['division'] as String;
                                          final alreadyRegistered =
                                              activeMemberIds
                                                  .contains(memberId);
                                          final isSubmitting =
                                              submittingMemberId == memberId;

                                          final subtitleParts = <String>[
                                            if (nim.isNotEmpty && nim != '-')
                                              'NIM: $nim',
                                            if (division.isNotEmpty) division,
                                          ];

                                          return ListTile(
                                            dense: true,
                                            enabled: !alreadyRegistered &&
                                                submittingMemberId == null,
                                            leading: CircleAvatar(
                                              radius: 17,
                                              backgroundColor: alreadyRegistered
                                                  ? AppTheme.deepNavy
                                                      .withValues(alpha: 0.08)
                                                  : AppTheme.teal
                                                      .withValues(alpha: 0.14),
                                              child: Text(
                                                name.isNotEmpty
                                                    ? name[0].toUpperCase()
                                                    : '?',
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold,
                                                  color: alreadyRegistered
                                                      ? AppTheme.deepNavy
                                                          .withValues(alpha: 0.5)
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
                                                fontWeight: FontWeight.w600,
                                                color: alreadyRegistered
                                                    ? AppTheme.deepNavy
                                                        .withValues(alpha: 0.55)
                                                    : AppTheme.deepNavy,
                                              ),
                                            ),
                                            subtitle: subtitleParts.isNotEmpty
                                                ? Text(
                                                    subtitleParts.join(' • '),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                      color: AppTheme.deepNavy
                                                          .withValues(
                                                              alpha: 0.68),
                                                    ),
                                                  )
                                                : null,
                                            trailing: isSubmitting
                                                ? const SizedBox(
                                                    width: 20,
                                                    height: 20,
                                                    child:
                                                        CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                    ),
                                                  )
                                                : alreadyRegistered
                                                    ? Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 8,
                                                          vertical: 3,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: Colors
                                                              .green.shade50,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(6),
                                                        ),
                                                        child: Text(
                                                          'Terdaftar',
                                                          style: TextStyle(
                                                            fontSize: 10.5,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            color: Colors.green
                                                                .shade700,
                                                          ),
                                                        ),
                                                      )
                                                    : const Icon(
                                                        Icons
                                                            .add_circle_outline_rounded,
                                                        color: AppTheme.teal,
                                                        size: 22,
                                                      ),
                                            onTap: alreadyRegistered ||
                                                    submittingMemberId != null
                                                ? null
                                                : () async {
                                                    setModalState(() {
                                                      submittingMemberId =
                                                          memberId;
                                                    });
                                                    try {
                                                      final updated =
                                                          await _programService
                                                              .addProgramParticipant(
                                                        widget.programId,
                                                        memberId,
                                                      );
                                                      if (!mounted) return;
                                                      setState(() {
                                                        _program = updated;
                                                      });
                                                      if (sheetCtx.mounted) {
                                                        Navigator.of(sheetCtx)
                                                            .pop();
                                                      }
                                                      ScaffoldMessenger.of(
                                                              context)
                                                          .showSnackBar(
                                                        SnackBar(
                                                          content: Text(
                                                            '$name berhasil ditambahkan sebagai peserta.',
                                                          ),
                                                          backgroundColor:
                                                              AppTheme.teal,
                                                        ),
                                                      );
                                                      _fetchDetail();
                                                    } catch (e) {
                                                      setModalState(() {
                                                        submittingMemberId =
                                                            null;
                                                      });
                                                      if (!mounted) return;
                                                      final msg = e
                                                          .toString()
                                                          .replaceFirst(
                                                              'Exception: ',
                                                              '');
                                                      ScaffoldMessenger.of(
                                                              context)
                                                          .showSnackBar(
                                                        SnackBar(
                                                          content: Text(msg),
                                                          backgroundColor: AppTheme
                                                              .softTerracotta,
                                                        ),
                                                      );
                                                    }
                                                  },
                                          );
                                        },
                                      ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    searchCtrl.dispose();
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
        backgroundColor: const Color(0xFFF3F6FA),
        appBar: AppBar(title: Text(widget.initialName ?? 'Detail Program Kerja')),
        body: const LoadingIndicator(message: 'Memuat data program kerja...'),
      );
    }

    if (_errorMessage != null && _program == null) {
      return Scaffold(
        backgroundColor: const Color(0xFFF3F6FA),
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
      backgroundColor: const Color(0xFFF3F6FA),
      appBar: AppBar(
        title: Text(
          p.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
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
        color: AppTheme.teal,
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
              Container(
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
                  padding: const EdgeInsets.all(18.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.teal.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                p.divisionName.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.teal,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: p.statusColor.withValues(alpha: 0.14),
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
                          fontWeight: FontWeight.w800,
                          color: AppTheme.deepNavy,
                        ),
                      ),
                      if (p.description?.isNotEmpty == true) ...[
                        const SizedBox(height: 8),
                        Text(
                          p.description!,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: AppTheme.deepNavy.withValues(alpha: 0.85),
                            height: 1.45,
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
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.deepNavy.withValues(alpha: 0.78),
                              ),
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
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppTheme.deepNavy.withValues(alpha: 0.07),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.deepNavy.withValues(alpha: 0.05),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: AppTheme.teal.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.event_note_rounded,
                              size: 18,
                              color: AppTheme.teal,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Rincian Pelaksanaan',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.deepNavy,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Divider(
                        height: 1,
                        color: AppTheme.deepNavy.withValues(alpha: 0.08),
                      ),
                      const SizedBox(height: 14),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final items = [
                            _buildInfoItem(
                              'Divisi Penyelenggara',
                              p.divisionName,
                              Icons.apartment_rounded,
                              accent: AppTheme.deepNavy,
                            ),
                            _buildInfoItem(
                              'Ketua Pelaksana (PIC)',
                              p.picName != null
                                  ? (p.picNim != null && p.picNim!.isNotEmpty
                                      ? '${p.picName} (${p.picNim})'
                                      : p.picName!)
                                  : 'Belum ditentukan',
                              Icons.person_pin_rounded,
                              accent: AppTheme.teal,
                            ),
                            _buildInfoItem(
                              'Waktu Pelaksanaan',
                              AppDateFormatter.formatRange(
                                p.startDate,
                                p.endDate,
                              ),
                              Icons.calendar_month_rounded,
                              accent: AppTheme.deepNavy,
                            ),
                            _buildInfoItem(
                              'Lokasi',
                              p.location?.isNotEmpty == true
                                  ? p.location!
                                  : 'Belum ditentukan',
                              Icons.location_on_rounded,
                              accent: AppTheme.teal,
                            ),
                            _buildInfoItem(
                              'Periode Pendaftaran',
                              AppDateFormatter.formatRange(
                                p.registrationStart,
                                p.registrationEnd,
                                emptyFallback: 'Terbuka sesuai jadwal',
                              ),
                              Icons.date_range_rounded,
                              accent: AppTheme.deepNavy,
                            ),
                            _buildInfoItem(
                              'Status Kuota',
                              '${p.registrationType} • ${p.quota != null ? "${p.quota} kuota" : "Tanpa batas"}',
                              Icons.how_to_reg_rounded,
                              accent: AppTheme.teal,
                            ),
                          ];

                          if (constraints.maxWidth >= 560) {
                            return Column(
                              children: [
                                for (int i = 0; i < items.length; i += 2) ...[
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(child: items[i]),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: i + 1 < items.length
                                            ? items[i + 1]
                                            : const SizedBox.shrink(),
                                      ),
                                    ],
                                  ),
                                  if (i + 2 < items.length)
                                    const SizedBox(height: 12),
                                ],
                              ],
                            );
                          }

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (int i = 0; i < items.length; i++) ...[
                                items[i],
                                if (i < items.length - 1) ...[
                                  const SizedBox(height: 10),
                                  Divider(
                                    height: 1,
                                    color: AppTheme.deepNavy
                                        .withValues(alpha: 0.06),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                              ],
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _buildStatSummaryTile(
                              label: 'Peserta Terdaftar',
                              value: '${p.membersCount} orang',
                              icon: Icons.groups_rounded,
                              accent: AppTheme.deepNavy,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildStatSummaryTile(
                              label: 'Jumlah Panitia',
                              value: '${p.committeeCount} orang',
                              icon: Icons.badge_rounded,
                              accent: AppTheme.teal,
                            ),
                          ),
                        ],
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
                Container(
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
                    padding: const EdgeInsets.all(18.0),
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
                            if (p.status != 'Completed' &&
                                p.status != 'Cancelled') ...[
                              const SizedBox(width: 4),
                              TextButton.icon(
                                onPressed: _showAddParticipantSheet,
                                icon: const Icon(
                                  Icons.person_add_alt_1_rounded,
                                  size: 16,
                                ),
                                label: const Text(
                                  'Tambah',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: TextButton.styleFrom(
                                  foregroundColor: AppTheme.teal,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                            ],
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
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8.0),
                            child: Text(
                              'Belum ada pendaftar pada program kerja ini.',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppTheme.deepNavy.withValues(alpha: 0.65),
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
                                        : AppTheme.deepNavy.withValues(alpha: 0.08),
                                    child: Text(
                                      part.userName.isNotEmpty
                                          ? part.userName[0].toUpperCase()
                                          : '?',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: isActive
                                            ? AppTheme.teal
                                            : AppTheme.deepNavy.withValues(alpha: 0.6),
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
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: isActive
                                                ? AppTheme.deepNavy
                                                : AppTheme.deepNavy.withValues(alpha: 0.6),
                                          ),
                                        ),
                                        Text(
                                          part.memberNim.isNotEmpty && part.memberNim != '-'
                                              ? '${part.memberNim}${part.divisionName != null ? " • ${part.divisionName}" : ""}'
                                              : (part.divisionName ?? 'Anggota'),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            color: AppTheme.deepNavy.withValues(alpha: 0.68),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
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

              // Navigasi ke Fitur Terkait (Kepanitiaan, Jadwal, Rekap, Materi)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.badge_outlined, size: 17),
                      label: const Text(
                        'Kepanitiaan',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.deepNavy,
                        side: const BorderSide(color: AppTheme.deepNavy, width: 1.1),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () async {
                        await Navigator.of(context).pushNamed(
                          AppRoutes.kepanitiaan,
                          arguments: widget.programId,
                        );
                        if (mounted) {
                          _fetchDetail();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.calendar_month_outlined, size: 17),
                      label: const Text(
                        'Jadwal Kegiatan',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.teal,
                        side: const BorderSide(color: AppTheme.teal, width: 1.1),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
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
                      icon: const Icon(Icons.analytics_outlined, size: 17),
                      label: const Text(
                        'Rekap Presensi',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.deepNavy,
                        side: const BorderSide(color: AppTheme.deepNavy, width: 1.1),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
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
                      icon: const Icon(Icons.folder_shared_outlined, size: 17),
                      label: const Text(
                        'Materi & Dokumen',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.teal,
                        side: const BorderSide(color: AppTheme.teal, width: 1.1),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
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

  Widget _buildInfoItem(
    String label,
    String value,
    IconData icon, {
    Color accent = AppTheme.teal,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: accent),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.deepNavy.withValues(alpha: 0.62),
                  letterSpacing: 0.15,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                textAlign: TextAlign.left,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.deepNavy,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatSummaryTile({
    required String label,
    required String value,
    required IconData icon,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: accent.withValues(alpha: 0.14),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.deepNavy.withValues(alpha: 0.68),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

