import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_state.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../../data/models/division_model.dart';
import '../../../data/services/division_service.dart';
import '../../auth/providers/auth_provider.dart';
import 'divisi_detail_screen.dart';
import 'divisi_form_screen.dart';

class DivisiScreen extends StatefulWidget {
  const DivisiScreen({super.key});

  @override
  State<DivisiScreen> createState() => _DivisiScreenState();
}

class _DivisiScreenState extends State<DivisiScreen> {
  final DivisionService _divisionService = DivisionService();
  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;
  String? _errorMessage;
  List<DivisionModel> _divisions = [];

  @override
  void initState() {
    super.initState();
    _fetchDivisions();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchDivisions([String? search]) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final list = await _divisionService.getDivisions(search: search);
      if (mounted) {
        setState(() {
          _divisions = list;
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
    final isAdmin = auth.user?.isAdmin ?? false;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompact = screenWidth < 360;
    final isTablet = screenWidth >= 600;
    final horizontalPadding = isTablet ? 24.0 : (isCompact ? 12.0 : 16.0);

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FA),
      floatingActionButton: isAdmin
          ? FloatingActionButton(
              onPressed: () async {
                final created = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(builder: (_) => const DivisiFormScreen()),
                );
                if (created == true && mounted) {
                  _fetchDivisions(_searchController.text);
                }
              },
              tooltip: 'Tambah Divisi',
              backgroundColor: AppTheme.deepNavy,
              foregroundColor: Colors.white,
              elevation: 4,
              shape: const CircleBorder(),
              child: const Icon(Icons.add_rounded, size: 28),
            )
          : null,
      body: Stack(
        children: [
          // Subtle decorative bottom-left wave accent
          Positioned(
            left: -24,
            bottom: -24,
            child: IgnorePointer(
              child: CustomPaint(
                size: const Size(190, 110),
                painter: _BottomWavePainter(),
              ),
            ),
          ),
          Column(
            children: [
              _buildHeader(context, isCompact: isCompact),
              Expanded(
                child: ResponsiveCenter(
                  maxWidth: 1000,
                  child: Column(
                    children: [
                      // Search Bar
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          14,
                          horizontalPadding,
                          10,
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppTheme.deepNavy.withValues(alpha: 0.06),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.deepNavy.withValues(alpha: 0.06),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: TextField(
                            controller: _searchController,
                            textInputAction: TextInputAction.search,
                            onChanged: (_) => setState(() {}),
                            onSubmitted: (val) => _fetchDivisions(val),
                            style: const TextStyle(
                              color: AppTheme.deepNavy,
                              fontSize: 14,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Cari divisi UKMPK...',
                              hintStyle: TextStyle(
                                color: AppTheme.deepNavy.withValues(alpha: 0.45),
                                fontSize: 14,
                              ),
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
                                        _fetchDivisions();
                                      },
                                    )
                                  : null,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Content
                      Expanded(
                        child: _buildContent(horizontalPadding),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, {required bool isCompact}) {
    final subtitleText = _isLoading
        ? 'Memuat divisi'
        : '${_divisions.length} divisi';

    return ClipPath(
      clipper: _HeaderCurveClipper(),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppTheme.deepNavy,
              AppTheme.teal,
            ],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -28,
              top: -24,
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
            ),
            Positioned(
              right: 36,
              bottom: -36,
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  isCompact ? 6 : 10,
                  8,
                  isCompact ? 14 : 20,
                  24,
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: Colors.white,
                      ),
                      tooltip: 'Kembali',
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Divisi UKMPK UNESA',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: isCompact ? 18 : 20,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            subtitleText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: isCompact ? 11.5 : 12.5,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(double horizontalPadding) {
    if (_isLoading) {
      return const LoadingIndicator(message: 'Memuat data divisi...');
    }

    if (_errorMessage != null) {
      return ErrorStateWidget(
        message: _errorMessage!,
        onRetry: () => _fetchDivisions(_searchController.text),
      );
    }

    if (_divisions.isEmpty) {
      return const EmptyStateWidget(
        message: 'Tidak ada divisi yang ditemukan.',
        icon: Icons.apartment_outlined,
      );
    }

    return RefreshIndicator(
      color: AppTheme.teal,
      onRefresh: () => _fetchDivisions(_searchController.text),
      child: ListView.separated(
        padding: EdgeInsets.only(
          left: horizontalPadding,
          right: horizontalPadding,
          top: 4.0,
          bottom: 92.0,
        ),
        itemCount: _divisions.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final div = _divisions[index];
          final style = _styleForDivision(div.name);

          return Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppTheme.deepNavy.withValues(alpha: 0.06),
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.deepNavy.withValues(alpha: 0.07),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () async {
                  final updated = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => DivisiDetailScreen(
                        divisionId: div.id,
                        initialName: div.name,
                      ),
                    ),
                  );
                  if (updated == true && mounted) {
                    _fetchDivisions(_searchController.text);
                  }
                },
                child: IntrinsicHeight(
                  child: Stack(
                    children: [
                      // Subtle corner tint accent
                      Positioned(
                        right: -18,
                        bottom: -22,
                        child: Container(
                          width: 90,
                          height: 90,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: style.tint.withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Left accent bar
                          Container(
                            width: 4.5,
                            color: style.accent,
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                14,
                                16,
                                14,
                                16,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 50,
                                    height: 50,
                                    decoration: BoxDecoration(
                                      color: style.tint,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Icon(
                                      style.icon,
                                      color: style.accent,
                                      size: 26,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                div.name,
                                                style: const TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppTheme.deepNavy,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: style.tint,
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons.group_rounded,
                                                    size: 13,
                                                    color: style.accent,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    '${div.membersCount} Anggota',
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: style.accent,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                div.description?.isNotEmpty ==
                                                        true
                                                    ? div.description!
                                                    : 'Belum ada deskripsi divisi.',
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  height: 1.4,
                                                  color: AppTheme.deepNavy
                                                      .withValues(alpha: 0.78),
                                                ),
                                                maxLines: 3,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Icon(
                                              Icons.chevron_right_rounded,
                                              size: 20,
                                              color: AppTheme.deepNavy
                                                  .withValues(alpha: 0.5),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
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

  _DivisionVisualStyle _styleForDivision(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('bph') || lower.contains('harian')) {
      return const _DivisionVisualStyle(
        icon: Icons.apartment_rounded,
        tint: Color(0xFFE7F0FF),
        accent: Color(0xFF3B78D1),
      );
    }
    if (lower.contains('psdm')) {
      return const _DivisionVisualStyle(
        icon: Icons.apartment_rounded,
        tint: Color(0xFFE4F2E7),
        accent: Color(0xFF2B875C),
      );
    }
    if (lower.contains('huminfo') || lower.contains('humas') || lower.contains('kominfo')) {
      return const _DivisionVisualStyle(
        icon: Icons.groups_rounded,
        tint: Color(0xFFEDE8F7),
        accent: Color(0xFF8871BB),
      );
    }
    if (lower.contains('ekraf') || lower.contains('kreatif') || lower.contains('usaha')) {
      return const _DivisionVisualStyle(
        icon: Icons.lightbulb_rounded,
        tint: Color(0xFFF5F0E0),
        accent: Color(0xFFB18B26),
      );
    }
    if (lower.contains('pendidikan')) {
      return const _DivisionVisualStyle(
        icon: Icons.apartment_rounded,
        tint: Color(0xFFE6F0F6),
        accent: Color(0xFF4D798F),
      );
    }
    if (lower.contains('kesehatan') || lower.contains('medis')) {
      return const _DivisionVisualStyle(
        icon: Icons.medical_services_rounded,
        tint: Color(0xFFF9E9E9),
        accent: Color(0xFFB86873),
      );
    }
    if (lower.contains('bencana') || lower.contains('mitigasi') || lower.contains('sar')) {
      return const _DivisionVisualStyle(
        icon: Icons.shield_rounded,
        tint: Color(0xFFFBEBDD),
        accent: Color(0xFFC7793D),
      );
    }
    if (lower.contains('sosial') || lower.contains('kemanusiaan') || lower.contains('pengabdian')) {
      return const _DivisionVisualStyle(
        icon: Icons.volunteer_activism_rounded,
        tint: Color(0xFFE4F1F3),
        accent: AppTheme.teal,
      );
    }
    if (lower.contains('lingkungan') || lower.contains('alam')) {
      return const _DivisionVisualStyle(
        icon: Icons.eco_rounded,
        tint: Color(0xFFE4F2E7),
        accent: Color(0xFF2B875C),
      );
    }
    return const _DivisionVisualStyle(
      icon: Icons.apartment_rounded,
      tint: Color(0xFFE7F0FF),
      accent: AppTheme.deepNavy,
    );
  }
}

class _DivisionVisualStyle {
  final IconData icon;
  final Color tint;
  final Color accent;

  const _DivisionVisualStyle({
    required this.icon,
    required this.tint,
    required this.accent,
  });
}

class _HeaderCurveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path()
      ..lineTo(0, size.height - 16)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height + 6,
        size.width,
        size.height - 14,
      )
      ..lineTo(size.width, 0)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _BottomWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final tealPaint = Paint()
      ..color = AppTheme.teal.withValues(alpha: 0.22)
      ..style = PaintingStyle.fill;
    final navyPaint = Paint()
      ..color = AppTheme.deepNavy.withValues(alpha: 0.85)
      ..style = PaintingStyle.fill;

    final tealPath = Path()
      ..moveTo(0, size.height * 0.3)
      ..quadraticBezierTo(
        size.width * 0.45,
        0,
        size.width * 0.85,
        size.height * 0.65,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final navyPath = Path()
      ..moveTo(0, size.height * 0.55)
      ..quadraticBezierTo(
        size.width * 0.4,
        size.height * 0.28,
        size.width * 0.78,
        size.height,
      )
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(tealPath, tealPaint);
    canvas.drawPath(navyPath, navyPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

