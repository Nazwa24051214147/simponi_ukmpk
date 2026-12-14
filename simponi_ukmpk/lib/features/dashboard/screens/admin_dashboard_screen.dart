import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/simponi_bottom_nav.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../../data/services/dashboard_service.dart';
import '../../../data/services/profile_photo_service.dart';
import '../../auth/providers/auth_provider.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState
    extends State<AdminDashboardScreen> {

  final DashboardService _dashboardService = DashboardService();

  bool _isLoadingStats = true;

  AdminDashboardStats _stats =
      AdminDashboardStats.empty();

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final user = context.read<AuthProvider>().user;
      if (user != null) {
        ProfilePhotoService.loadPhoto(
          userKey: user.id.toString(),
        );
      }
    });

    _loadStats();
  }

  Future<void> _loadStats() async {
    if (mounted) {
      setState(() => _isLoadingStats = true);
    }

    try {
      final stats =
          await _dashboardService.getAdminStats();

      if (!mounted) return;

      setState(() {
        _stats = stats;
        _isLoadingStats = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoadingStats = false;
      });
    }
  }

  Future<void> _refreshDashboard() async {
    await Future.wait([
      _loadStats(),
      context.read<AuthProvider>().init(),
    ]);
  }

  Future<void> _handleLogout(
      BuildContext context) async {

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        title: const Text(
          'Keluar dari Akun?',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: AppTheme.deepNavy,
          ),
        ),
        content: const Text(
          'Apakah Anda yakin ingin logout dari SIMPONI?',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.deepNavy,
              foregroundColor: Colors.white,
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirm == true && context.mounted) {
      await context.read<AuthProvider>().logout();

      if (!context.mounted) return;

      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.login,
        (route) => false,
      );
    }
  }

  Future<void> _navigate(String route) async {
    await Navigator.of(context).pushNamed(route);
    if (mounted) {
      _loadStats();
    }
  }

  @override
  Widget build(BuildContext context) {

    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final userName = user?.name ?? 'Nama Pengguna';

    final screenWidth = MediaQuery.sizeOf(context).width;
    final isTablet = screenWidth >= 600;
    final isCompactPhone = screenWidth < 360;
    final horizontalPadding = isTablet ? 32.0 : (isCompactPhone ? 14.0 : 20.0);

    debugPrint('NAMA USER: $userName');
    debugPrint('PATH FOTO: ${ProfilePhotoService.getAssetPath(userName)}');

    return Scaffold(
      backgroundColor: const Color(0xFFF0F4FA),
      bottomNavigationBar: const SimponiBottomNav(currentIndex: 0),

      appBar: AppBar(
        backgroundColor: const Color(0xFFF0F4FA),
        elevation: 0,
        scrolledUnderElevation: 0,

        iconTheme: const IconThemeData(
          color: AppTheme.deepNavy,
        ),

        title: const Text(
          'SIMPONI UKMPK',
          style: TextStyle(
            color: AppTheme.deepNavy,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.3,
          ),
        ),

        actions: [
          IconButton(
            tooltip: 'Profil Saya',
            icon: const Icon(
              Icons.person_outline_rounded,
              color: AppTheme.deepNavy,
              size: 26,
            ),
            onPressed: () =>
                _navigate(AppRoutes.profil),
          ),

          IconButton(
            tooltip: 'Logout',
            icon: const Icon(
              Icons.logout_rounded,
              color: AppTheme.deepNavy,
            ),
            onPressed: () =>
                _handleLogout(context),
          ),

          const SizedBox(width: 8),
        ],
      ),

      body: RefreshIndicator(
        color: AppTheme.teal,
        onRefresh: _refreshDashboard,

        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),

          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            8,
            horizontalPadding,
            32,
          ),

          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 1000,
              ),

              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.stretch,

                children: [

                  

 // =========================
 // HEADER PROFIL ADMIN SIMPONI
 // =========================

 Container(
   margin: const EdgeInsets.symmetric(horizontal: 4),
   decoration: BoxDecoration(
     gradient: const LinearGradient(
       colors: [
         Color(0xFF123C50),
         Color(0xFF176B78),
         Color(0xFF218B8A),
       ],
       begin: Alignment.topLeft,
       end: Alignment.bottomRight,
     ),
     borderRadius: BorderRadius.circular(28),
     boxShadow: [
       BoxShadow(
         color: AppTheme.deepNavy.withValues(alpha: 0.14),
         blurRadius: 18,
         offset: const Offset(0, 7),
       ),
     ],
   ),
   child: ClipRRect(
     borderRadius: BorderRadius.circular(28),
     child: Stack(
       children: [
         // Ornamen dekoratif
         Positioned(
           right: -55,
           top: -75,
           child: Container(
             width: 230,
             height: 230,
             decoration: BoxDecoration(
               shape: BoxShape.circle,
               color: Colors.white.withValues(alpha: 0.06),
             ),
           ),
         ),
         Positioned(
           right: -35,
           bottom: -100,
           child: Container(
             width: 230,
             height: 230,
             decoration: BoxDecoration(
               shape: BoxShape.circle,
               color: Colors.white.withValues(alpha: 0.07),
             ),
           ),
         ),

         Padding(
           padding: EdgeInsets.all(isTablet ? 26 : 20),
           child: Row(
             crossAxisAlignment: CrossAxisAlignment.center,
             children: [
               // INFORMASI PROFIL
               Expanded(
                 child: Column(
                   crossAxisAlignment: CrossAxisAlignment.start,
                   mainAxisSize: MainAxisSize.min,
                   children: [
                     // SAPAAN
                     Text(
                       'Selamat ${DateTime.now().hour < 11
                           ? 'Pagi'
                           : DateTime.now().hour < 15
                               ? 'Siang'
                               : DateTime.now().hour < 18
                                   ? 'Sore'
                                   : 'Malam'}',
                       style: TextStyle(
                         color: Colors.white.withValues(alpha: 0.82),
                         fontSize: isTablet ? 18 : 15,
                         fontWeight: FontWeight.w500,
                       ),
                     ),

                     const SizedBox(height: 10),

                     // NAMA DAN LABEL ADMIN
                     Wrap(
                       crossAxisAlignment: WrapCrossAlignment.center,
                       spacing: 9,
                       runSpacing: 7,
                       children: [
                         Text(
                           userName,
                           style: TextStyle(
                             color: Colors.white,
                             fontSize: isTablet ? 25 : 19,
                             fontWeight: FontWeight.w800,
                             letterSpacing: -0.4,
                           ),
                         ),

                         // LABEL ADMIN
                         Container(
                           padding: const EdgeInsets.symmetric(
                             horizontal: 12,
                             vertical: 5,
                           ),
                           decoration: BoxDecoration(
                             gradient: LinearGradient(
                               colors: [
                                 Colors.white.withValues(alpha: 0.95),
                                 const Color(0xFFDDF4F0),
                               ],
                             ),
                             borderRadius: BorderRadius.circular(20),
                             border: Border.all(
                               color: Colors.white.withValues(alpha: 0.6),
                             ),
                           ),
                           child: const Text(
                             'ADMIN',
                             style: TextStyle(
                               color: Color(0xFF155768),
                               fontSize: 10,
                               fontWeight: FontWeight.w800,
                               letterSpacing: 0.5,
                             ),
                           ),
                         ),
                       ],
                     ),

                     const SizedBox(height: 9),

                     // EMAIL
                     Text(
                       '24051214147@mhs.unesa.ac.id',
                       style: TextStyle(
                         color: Colors.white.withValues(alpha: 0.88),
                         fontSize: isTablet ? 15 : 12,
                       ),
                     ),

                     const SizedBox(height: 7),

                     // NIM
                     Text(
                       'NIM: 24051214147',
                       style: TextStyle(
                         color: Colors.white,
                         fontSize: isTablet ? 14 : 12,
                         fontWeight: FontWeight.w500,
                       ),
                     ),

                     const SizedBox(height: 9),

                     // LABEL KETUA UMUM
                     Container(
                       padding: const EdgeInsets.symmetric(
                         horizontal: 11,
                         vertical: 6,
                       ),
                       decoration: BoxDecoration(
                         gradient: LinearGradient(
                           colors: [
                             Colors.white.withValues(alpha: 0.95),
                             const Color(0xFFDDF4F0),
                           ],
                         ),
                         borderRadius: BorderRadius.circular(8),
                         border: Border.all(
                           color: Colors.white.withValues(alpha: 0.65),
                         ),
                       ),
                       child: const Text(
                         'KETUA UMUM',
                         style: TextStyle(
                           color: Color(0xFF155768),
                           fontSize: 10,
                           fontWeight: FontWeight.w800,
                           letterSpacing: 0.7,
                         ),
                       ),
                     ),

                     const SizedBox(height: 15),

                     // GARIS PEMISAH
                     Container(
                       height: 1,
                       color: Colors.white.withValues(alpha: 0.28),
                     ),

                     const SizedBox(height: 11),

                     // IDENTITAS ORGANISASI
                     Wrap(
                       crossAxisAlignment: WrapCrossAlignment.center,
                       spacing: 4,
                       runSpacing: 3,
                       children: [
                         Text(
                           'UKM Peduli Kemanusiaan',
                           style: TextStyle(
                             color: Colors.white.withValues(alpha: 0.85),
                             fontSize: isTablet ? 13 : 10,
                             fontWeight: FontWeight.w600,
                           ),
                         ),
                         Text(
                           'Together We Care',
                           style: TextStyle(
                             color: Colors.white,
                             fontSize: isTablet ? 13 : 10,
                             fontWeight: FontWeight.w700,
                             fontStyle: FontStyle.italic,
                           ),
                         ),
                       ],
                     ),
                   ],
                 ),
               ),

               const SizedBox(width: 12),

              // FOTO PROFIL TERINTEGRASI DENGAN HALAMAN PROFILE
              UserAvatar(
                size: isTablet ? 150 : (isCompactPhone ? 76 : 100),
                isCurrentUser: true,
                userId: user?.id,
                profilePhotoPath: user?.profilePhoto,
                padding: 4,
                backgroundColor: Colors.white,
                borderColor: Colors.white.withValues(alpha: 0.8),
                borderWidth: 2,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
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


                  const SizedBox(height: 24),

                  // =========================
                  // RINGKASAN ORGANISASI
                  // =========================

                  _buildSummarySection(),

                  const SizedBox(height: 28),

                  // =========================
                  // PINTASAN MENU
                  // =========================

                  _buildQuickMenu(isTablet),

                  const SizedBox(height: 30),

                  // =========================
                  // AKUN ANGGOTA TERBARU
                  // =========================

                  _buildRecentAccounts(),

                  const SizedBox(height: 28),

                  // =========================
                  // AGENDA TERDEKAT
                  // =========================

                  _buildUpcomingAgenda(),

                  const SizedBox(height: 20),

                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================
  // RINGKASAN ORGANISASI
  // ==========================================

  Widget _buildSummarySection() {

    return Container(
      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(25),

        boxShadow: [
          BoxShadow(
            color: AppTheme.deepNavy.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          Row(
            children: [
              const Icon(
                Icons.analytics_outlined,
                color: AppTheme.teal,
                size: 25,
              ),

              const SizedBox(width: 10),

              const Expanded(
                child: Text(
                  'Ringkasan Organisasi',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.deepNavy,
                  ),
                ),
              ),

              Icon(
                Icons.insights_rounded,
                color: AppTheme.teal.withOpacity(0.7),
              ),
            ],
          ),

          const SizedBox(height: 20),

          Row(
            children: [
              Expanded(
                child: _buildStatItem(
                  title: 'Total Anggota',
                  value: _stats.totalAccounts,
                  subtitle: 'Akun terdaftar',
                  icon: Icons.people_alt_outlined,
                  color: const Color(0xFF3679D9),
                  background: const Color(0xFFE6F0FF),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: _buildStatItem(
                  title: 'Akun Aktif',
                  value: _stats.activeAccounts,
                  subtitle: 'Dapat login',
                  icon: Icons.verified_user_outlined,
                  color: const Color(0xFF26966A),
                  background: const Color(0xFFE4F4E9),
                ),
              ),
            ],
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1),
          ),

          Row(
            children: [
              Expanded(
                child: _buildStatItem(
                  title: 'Divisi UKM',
                  value: _stats.totalDivisions,
                  subtitle: 'Struktur divisi',
                  icon: Icons.groups_outlined,
                  color: const Color(0xFF9B741E),
                  background: const Color(0xFFF6F0DF),
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: _buildStatItem(
                  title: 'Program Kerja',
                  value: _stats.totalPrograms,
                  subtitle: 'Program terdaftar',
                  icon: Icons.assignment_turned_in_outlined,
                  color: const Color(0xFFB75C69),
                  background: const Color(0xFFF9E9EC),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem({
    required String title,
    required int value,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Color background,
  }) {

    return InkWell(
      borderRadius: BorderRadius.circular(16),

      onTap: () {
        if (title == 'Total Anggota' ||
            title == 'Akun Aktif') {
          _navigate(AppRoutes.adminAccounts);
        } else if (title == 'Divisi UKM') {
          _navigate(AppRoutes.divisi);
        } else {
          _navigate(AppRoutes.programKerja);
        }
      },

      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),

        child: Row(
          children: [

            Container(
              width: 48,
              height: 48,

              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(15),
              ),

              child: Icon(
                icon,
                color: color,
                size: 26,
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [

                  Text(
                    _isLoadingStats ? '...' : '$value',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.deepNavy,
                    ),
                  ),

                  const SizedBox(height: 2),

                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.deepNavy,
                    ),
                  ),

                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.blueGrey.shade400,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // PINTASAN MENU
  // ==========================================

  Widget _buildQuickMenu(bool isTablet) {

    final menus = [
      _MenuData(
        title: 'Kelola Akun',
        icon: Icons.manage_accounts_outlined,
        color: const Color(0xFF3679D9),
        background: const Color(0xFFE6F0FF),
        route: AppRoutes.adminAccounts,
      ),

      _MenuData(
        title: 'Program Kerja',
        icon: Icons.assignment_outlined,
        color: const Color(0xFF29875C),
        background: const Color(0xFFE4F2E7),
        route: AppRoutes.programKerja,
      ),

      _MenuData(
        title: 'Divisi UKM',
        icon: Icons.groups_outlined,
        color: const Color(0xFF8870BD),
        background: const Color(0xFFEDE8F8),
        route: AppRoutes.divisi,
      ),

      _MenuData(
        title: 'Jadwal Agenda',
        icon: Icons.calendar_month_outlined,
        color: const Color(0xFFB28A24),
        background: const Color(0xFFF7F0DE),
        route: AppRoutes.jadwal,
      ),

      _MenuData(
        title: 'Materi / Dokumen',
        icon: Icons.folder_shared_outlined,
        color: const Color(0xFF477C94),
        background: const Color(0xFFE4F0F5),
        route: AppRoutes.materi,
      ),

      _MenuData(
        title: 'Presensi',
        icon: Icons.qr_code_scanner_outlined,
        color: const Color(0xFFC06470),
        background: const Color(0xFFF8E8EA),
        route: AppRoutes.presensi,
      ),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 24,
      ),

      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),

        boxShadow: [
          BoxShadow(
            color: AppTheme.deepNavy.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [

          const Text(
            'Layanan Organisasi',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: AppTheme.deepNavy,
            ),
          ),

          const SizedBox(height: 24),

          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),

            itemCount: menus.length,

            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: MediaQuery.sizeOf(context).width >= 900
                  ? 6
                  : isTablet
                      ? 4
                      : MediaQuery.sizeOf(context).width < 320
                          ? 2
                          : 3,
              mainAxisSpacing: 16,
              crossAxisSpacing: 12,
              mainAxisExtent: 120.0 +
                  (MediaQuery.textScalerOf(context).scale(1.0) > 1.0
                      ? (MediaQuery.textScalerOf(context).scale(1.0) - 1.0) * 38.0
                      : 0.0),
            ),

            itemBuilder: (context, index) {

              final menu = menus[index];

              return InkWell(
                borderRadius: BorderRadius.circular(18),

                onTap: () => _navigate(menu.route),

                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,

                  children: [

                    Container(
                      width: 60,
                      height: 60,

                      decoration: BoxDecoration(
                        color: menu.background,
                        borderRadius:
                            BorderRadius.circular(18),
                      ),

                      child: Icon(
                        menu.icon,
                        color: menu.color,
                        size: 30,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Flexible(
                      child: Text(
                        menu.title,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,

                        style: const TextStyle(
                          color: AppTheme.deepNavy,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // ==========================================
  // AKUN ANGGOTA TERBARU
  // ==========================================

  Widget _buildRecentAccounts() {

    return Column(
      children: [

        _buildSectionHeader(
          title: 'Akun Anggota Terbaru',
          action: 'Kelola Semua',
          onTap: () =>
              _navigate(AppRoutes.adminAccounts),
        ),

        const SizedBox(height: 14),

        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(23),

            boxShadow: [
              BoxShadow(
                color: AppTheme.deepNavy.withOpacity(0.05),
                blurRadius: 15,
                offset: const Offset(0, 5),
              ),
            ],
          ),

          child: _stats.recentAccounts.isNotEmpty

              ? ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),

                  itemCount: _stats.recentAccounts.length,

                  separatorBuilder: (_, _) =>
                      const Divider(
                    height: 1,
                    indent: 75,
                    endIndent: 18,
                  ),

                  itemBuilder: (context, index) {

                    final acc =
                        _stats.recentAccounts[index];

                    final name =
                        acc['name']?.toString() ?? '-';

                    final email =
                        acc['email']?.toString() ?? '-';

                    final isActive =
                        acc['is_active'] == true;

                    final accId = acc['id'] is int
                        ? acc['id'] as int
                        : int.tryParse(acc['id']?.toString() ?? '');
                    final currentUserId = context.read<AuthProvider>().user?.id;
                    final isCurrentUser =
                        currentUserId != null && currentUserId == accId;

                    return ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 7,
                      ),

                      leading: UserAvatar(
                        size: 48,
                        isCurrentUser: isCurrentUser,
                        userId: accId,
                        profilePhotoPath: acc['profile_photo']?.toString(),
                        backgroundColor: isActive
                            ? const Color(0xFFDDF2EA)
                            : const Color(0xFFF4E4E4),
                      ),

                      title: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,

                        style: const TextStyle(
                          color: AppTheme.deepNavy,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),

                      subtitle: Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,

                        style: const TextStyle(
                          fontSize: 12,
                        ),
                      ),

                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),

                        decoration: BoxDecoration(
                          color: isActive
                              ? Colors.green.shade50
                              : Colors.red.shade50,

                          borderRadius:
                              BorderRadius.circular(20),
                        ),

                        child: Text(
                          isActive ? 'Aktif' : 'Nonaktif',

                          style: TextStyle(
                            color: isActive
                                ? Colors.green.shade700
                                : Colors.red.shade700,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    );
                  },
                )

              : const Padding(
                  padding: EdgeInsets.all(18),

                  child: EmptyStateWidget(
                    message:
                        'Belum ada data akun anggota.',
                    icon: Icons.people_outline,
                  ),
                ),
        ),
      ],
    );
  }

  // ==========================================
  // AGENDA TERDEKAT
  // ==========================================

  Widget _buildUpcomingAgenda() {

    return Column(
      children: [

        _buildSectionHeader(
          title: 'Agenda Terdekat',
        ),

        const SizedBox(height: 14),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),

          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(23),

            boxShadow: [
              BoxShadow(
                color: AppTheme.deepNavy.withOpacity(0.05),
                blurRadius: 15,
                offset: const Offset(0, 5),
              ),
            ],
          ),

          child: const EmptyStateWidget(
            message:
                'Belum ada agenda organisasi yang dijadwalkan.',
            icon: Icons.event_note_outlined,
          ),
        ),
      ],
    );
  }

  // ==========================================
  // JUDUL SECTION
  // ==========================================

  Widget _buildSectionHeader({
    required String title,
    String? action,
    VoidCallback? onTap,
  }) {

    return Row(
      children: [

        Expanded(
          child: Text(
            title,

            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppTheme.deepNavy,
            ),
          ),
        ),

        if (action != null)
          TextButton(
            onPressed: onTap,

            child: Text(
              action,
              style: const TextStyle(
                color: AppTheme.teal,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
      ],
    );
  }
}

// ==========================================
// MODEL MENU
// ==========================================

class _MenuData {
  final String title;
  final IconData icon;
  final Color color;
  final Color background;
  final String route;

  const _MenuData({
    required this.title,
    required this.icon,
    required this.color,
    required this.background,
    required this.route,
  });
}
