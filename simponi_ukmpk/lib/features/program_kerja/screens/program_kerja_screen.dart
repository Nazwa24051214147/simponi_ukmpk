import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_state.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../../core/widgets/simponi_bottom_nav.dart';
import '../../../data/models/program_model.dart';
import '../../../data/services/program_service.dart';
import '../../akun/screens/account_form_screen.dart'; // contains kDivisions
import '../../auth/providers/auth_provider.dart';
import 'program_kerja_detail_screen.dart';
import 'program_kerja_form_screen.dart';

class ProgramKerjaScreen extends StatefulWidget {
  const ProgramKerjaScreen({super.key});

  @override
  State<ProgramKerjaScreen> createState() => _ProgramKerjaScreenState();
}

class _ProgramKerjaScreenState extends State<ProgramKerjaScreen> {
  final ProgramService _programService = ProgramService();
  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;
  String? _errorMessage;
  List<ProgramModel> _programs = [];

  String _selectedStatus = 'Semua';
  int? _selectedDivisionId;

  final List<Map<String, String>> _statusOptions = [
    {'code': 'Semua', 'label': 'Semua'},
    {'code': 'Planned', 'label': 'Perencanaan'},
    {'code': 'Preparation', 'label': 'Persiapan'},
    {'code': 'Ongoing', 'label': 'Berlangsung'},
    {'code': 'Completed', 'label': 'Selesai'},
    {'code': 'Cancelled', 'label': 'Dibatalkan'},
  ];

  @override
  void initState() {
    super.initState();
    _fetchPrograms();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchPrograms() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final list = await _programService.getPrograms(
        search: _searchController.text.trim(),
        divisionId: _selectedDivisionId,
        status: _selectedStatus == 'Semua' ? null : _selectedStatus,
      );

      if (mounted) {
        setState(() {
          _programs = list;
          _isLoading = false;
        });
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

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final isAdmin = user?.isAdmin ?? false;
    final isPengurus = user?.isPengurus ?? false;
    final canAddProker = isAdmin || isPengurus;

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FA),
      appBar: AppBar(
        title: const Text('Program Kerja UKMPK'),
      ),
      floatingActionButton: canAddProker
          ? FloatingActionButton.extended(
              onPressed: () async {
                final created = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => const ProgramKerjaFormScreen(),
                  ),
                );
                if (created == true && mounted) {
                  _fetchPrograms();
                }
              },
              backgroundColor: AppTheme.deepNavy,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Tambah Proker'),
            )
          : null,
      bottomNavigationBar: const SimponiBottomNav(currentIndex: 2),
      body: ResponsiveCenter(
        maxWidth: 1000,
        child: Column(
          children: [
          // Filter & Search Bar
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _fetchPrograms(),
                  style: const TextStyle(color: AppTheme.deepNavy, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Cari nama proker atau lokasi...',
                    hintStyle: TextStyle(
                      color: AppTheme.deepNavy.withValues(alpha: 0.48),
                      fontSize: 14,
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: AppTheme.deepNavy.withValues(alpha: 0.65),
                    ),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            color: AppTheme.deepNavy.withValues(alpha: 0.6),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                              _fetchPrograms();
                            },
                          )
                        : null,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: AppTheme.deepNavy.withValues(alpha: 0.10),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: AppTheme.deepNavy.withValues(alpha: 0.10),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppTheme.teal,
                        width: 1.4,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Filter Divisi
                DropdownButtonFormField<int?>(
                  initialValue: _selectedDivisionId,
                  isExpanded: true,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.deepNavy,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    prefixIcon: const Icon(
                      Icons.filter_alt_outlined,
                      size: 18,
                      color: AppTheme.teal,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: AppTheme.deepNavy.withValues(alpha: 0.10),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: AppTheme.deepNavy.withValues(alpha: 0.10),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: AppTheme.teal,
                        width: 1.4,
                      ),
                    ),
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text(
                        'Semua Divisi',
                        style: TextStyle(fontSize: 13, color: AppTheme.deepNavy),
                      ),
                    ),
                    ...kDivisions.map((div) {
                      return DropdownMenuItem<int?>(
                        value: div.id,
                        child: Text(
                          div.name,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppTheme.deepNavy,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }),
                  ],
                  onChanged: (val) {
                    setState(() => _selectedDivisionId = val);
                    _fetchPrograms();
                  },
                ),
                const SizedBox(height: 10),

                // Horizontal Filter Chips untuk Status
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _statusOptions.map((st) {
                      final isSelected = _selectedStatus == st['code'];
                      return Padding(
                        padding: const EdgeInsets.only(right: 6.0),
                        child: FilterChip(
                          label: Text(
                            st['label']!,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected
                                  ? Colors.white
                                  : AppTheme.deepNavy,
                            ),
                          ),
                          selected: isSelected,
                          showCheckmark: false,
                          selectedColor: AppTheme.teal,
                          backgroundColor: Colors.white,
                          side: BorderSide(
                            color: isSelected
                                ? AppTheme.teal
                                : AppTheme.deepNavy.withValues(alpha: 0.14),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          onSelected: (_) {
                            setState(() => _selectedStatus = st['code']!);
                            _fetchPrograms();
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),

          // Content List
          Expanded(
            child: _buildContent(),
          ),
        ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return const LoadingIndicator(message: 'Memuat data program kerja...');
    }

    if (_errorMessage != null) {
      return ErrorStateWidget(
        message: _errorMessage!,
        onRetry: _fetchPrograms,
      );
    }

    if (_programs.isEmpty) {
      return const EmptyStateWidget(
        message: 'Tidak ada program kerja yang ditemukan.',
        icon: Icons.assignment_outlined,
      );
    }

    return RefreshIndicator(
      color: AppTheme.teal,
      onRefresh: _fetchPrograms,
      child: ListView.separated(
        padding: const EdgeInsets.only(
          left: 16.0,
          right: 16.0,
          top: 4.0,
          bottom: 88.0,
        ),
        itemCount: _programs.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final p = _programs[index];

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
            clipBehavior: Clip.antiAlias,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () async {
                  await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => ProgramKerjaDetailScreen(
                        programId: p.id,
                        initialName: p.name,
                      ),
                    ),
                  );
                  if (mounted) {
                    _fetchPrograms();
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.teal.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                p.divisionName.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.teal,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: p.statusColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                              border:
                                  Border.all(color: p.statusColor, width: 0.7),
                            ),
                            child: Text(
                              p.statusLabel,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: p.statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        p.name,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.deepNavy,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 14,
                            color: AppTheme.teal,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              p.startDate != null
                                  ? AppDateFormatter.formatRange(
                                      p.startDate,
                                      p.endDate,
                                    )
                                  : 'Jadwal belum ditentukan',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color:
                                    AppTheme.deepNavy.withValues(alpha: 0.85),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (p.location?.isNotEmpty == true) ...[
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              size: 14,
                              color: AppTheme.teal,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                p.location!,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color:
                                      AppTheme.deepNavy.withValues(alpha: 0.85),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const Divider(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'PIC: ${p.picName != null ? (p.picNim != null && p.picNim!.isNotEmpty ? "${p.picName} (${p.picNim})" : p.picName!) : "Belum ditentukan"}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontStyle: FontStyle.italic,
                                color:
                                    AppTheme.deepNavy.withValues(alpha: 0.78),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.teal.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.badge_outlined,
                                  size: 12,
                                  color: AppTheme.teal,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '${p.committeeCount} Panitia',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.teal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

