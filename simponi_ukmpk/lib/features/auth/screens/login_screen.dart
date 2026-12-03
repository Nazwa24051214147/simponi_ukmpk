import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/routes.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../providers/auth_provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _rememberMe = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    final authProvider = context.read<AuthProvider>();

    final success = await authProvider.login(
      _emailController.text,
      _passwordController.text,
    );

    if (!mounted) return;

    if (success) {
      if (authProvider.mustChangePassword) {
        Navigator.of(context).pushReplacementNamed(
          AppRoutes.changePassword,
        );
      } else {
        final role =
            authProvider.user?.primaryRole ?? AppConstants.roleAnggota;

        Navigator.of(context).pushReplacementNamed(
          AppRoutes.dashboardForRole(role),
        );
      }
    } else {
      final error =
          authProvider.errorMessage ?? 'Login gagal. Coba lagi.';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error),
          backgroundColor: AppTheme.softTerracotta,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFFF0F6FF),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final screenWidth = constraints.maxWidth;
            final viewportHeight = (MediaQuery.sizeOf(context).height -
                    MediaQuery.paddingOf(context).vertical)
                .clamp(520.0, 1400.0);

            final isWide = screenWidth > 700;
            final isDesktop = screenWidth >= 900;
            final isNarrow = screenWidth < 360;
            final isCompact = viewportHeight < 750;
            final isVeryCompact = viewportHeight < 650;

            final headerMinHeight = (viewportHeight *
                    (isVeryCompact ? 0.20 : (isWide ? 0.25 : 0.22)))
                .clamp(162.0, 250.0);

            final footerHeight = (viewportHeight *
                    (isVeryCompact ? 0.17 : (isWide ? 0.24 : 0.22)))
                .clamp(140.0, 240.0);

            if (isDesktop) {
              return _buildDesktopLayout(
                authProvider: authProvider,
                constraints: constraints,
                screenWidth: screenWidth,
                viewportHeight: viewportHeight,
                isCompact: isCompact,
                isVeryCompact: isVeryCompact,
              );
            }

            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // HEADER
                        _buildHeader(
                          screenWidth: screenWidth,
                          isWide: isWide,
                          isNarrow: isNarrow,
                          headerMinHeight: headerMinHeight,
                          isCompact: isCompact,
                          isVeryCompact: isVeryCompact,
                        ),

                        // FORM LOGIN (sedikit dinaikkan mendekati header)
                        Transform.translate(
                          offset: Offset(0, isVeryCompact ? -4 : -14),
                          child: Center(
                            child: _buildLoginCard(
                              authProvider,
                              isWide,
                              isNarrow,
                              isCompact,
                              isVeryCompact,
                            ),
                          ),
                        ),
                      ],
                    ),

                    // INFORMASI AKUN + ILUSTRASI FOOTER
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: isWide ? 560 : 480,
                          ),
                          child: _buildInformation(isCompact, isNarrow),
                        ),
                        SizedBox(
                          height: footerHeight,
                          width: double.infinity,
                          child: _buildFooterIllustration(isWide),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // LAYOUT DESKTOP PROPORSIONAL
  Widget _buildDesktopLayout({
    required AuthProvider authProvider,
    required BoxConstraints constraints,
    required double screenWidth,
    required double viewportHeight,
    required bool isCompact,
    required bool isVeryCompact,
  }) {
    final waveHeight = 56.0;
    final headerMinHeight = (viewportHeight * 0.32).clamp(205.0, 295.0);
    final illustrationHeight = (viewportHeight * 0.36).clamp(200.0, 320.0);

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: Stack(
          children: [
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: waveHeight,
              child: CustomPaint(
                painter: _FooterWavePainter(),
              ),
            ),
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: 1280,
                  minHeight: constraints.maxHeight,
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    40,
                    24,
                    40,
                    waveHeight + 12,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // KIRI: HEADER IDENTITAS + ILUSTRASI UKMPK UTUH
                      Expanded(
                        flex: 6,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(28),
                              child: _buildHeader(
                                screenWidth: screenWidth * 0.5,
                                isWide: true,
                                isNarrow: false,
                                headerMinHeight: headerMinHeight,
                                isCompact: isCompact,
                                isVeryCompact: isVeryCompact,
                              ),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: illustrationHeight,
                              child: Image.asset(
                                'assets/images/ilustrasi_ukmpk.png',
                                width: double.infinity,
                                fit: BoxFit.contain,
                                alignment: Alignment.bottomCenter,
                                errorBuilder: (_, _, _) =>
                                    const SizedBox.shrink(),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(width: 40),

                      // KANAN: FORM LOGIN + INFORMASI AKUN (SEDIKIT DINAIKKAN)
                      Expanded(
                        flex: 5,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildLoginCard(
                                authProvider,
                                true,
                                false,
                                isCompact,
                                isVeryCompact,
                              ),
                              const SizedBox(height: 10),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 560),
                                child: _buildInformation(isCompact, false),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // HEADER SIMPONI
  Widget _buildHeader({
    required double screenWidth,
    required bool isWide,
    required bool isNarrow,
    required double headerMinHeight,
    required bool isCompact,
    required bool isVeryCompact,
  }) {
    final logoSize = isVeryCompact
        ? 54.0
        : (isCompact ? 62.0 : (isWide ? 86.0 : 72.0));
    final waveHeight = isWide ? 58.0 : (isVeryCompact ? 34.0 : 42.0);
    final topPadding = isVeryCompact ? 10.0 : (isCompact ? 14.0 : 18.0);

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: headerMinHeight),
      child: SizedBox(
        width: double.infinity,
        child: Stack(
          children: [
            // Foto gedung UNESA
            Positioned.fill(
              child: Image.asset(
                'assets/images/gambar_unesa.png',
                fit: BoxFit.cover,
                alignment: Alignment.topRight,
                errorBuilder: (_, _, _) =>
                    Container(color: const Color(0xFFDCEBFA)),
              ),
            ),

            // Efek fade agar teks terbaca
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Color(0xFFF3F8FF),
                      Color(0xE6F3F8FF),
                      Color(0x70F3F8FF),
                      Color(0x15F3F8FF),
                    ],
                    stops: [0.0, 0.38, 0.72, 1.0],
                  ),
                ),
              ),
            ),

            // Fade bagian bawah
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Color(0xFFF0F6FF),
                    ],
                    stops: [0.65, 1.0],
                  ),
                ),
              ),
            ),

            // Identitas SIMPONI (flow child agar tidak terpotong di layar kecil)
            Padding(
              padding: EdgeInsets.fromLTRB(
                isWide ? 60 : (isNarrow ? 20 : 28),
                topPadding,
                20,
                waveHeight + 8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: logoSize,
                    height: logoSize,
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Image.asset(
                      'assets/images/logo_ukmpk.png',
                      fit: BoxFit.contain,
                    ),
                  ),

                  SizedBox(height: isCompact ? 5 : 10),

                  Text(
                    AppConstants.appName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.deepNavy,
                      fontSize: isWide ? 28 : (isNarrow ? 20 : 22),
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                    ),
                  ),

                  const SizedBox(height: 3),

                  Text(
                    AppConstants.appTagline,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.teal,
                      fontSize: isWide ? 15 : (isNarrow ? 12 : 13),
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  SizedBox(height: isCompact ? 2 : 5),

                  Text(
                    AppConstants.appMotto,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.deepNavy,
                      fontSize: isWide ? 17 : (isNarrow ? 13 : 14),
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  Container(
                    margin: const EdgeInsets.only(left: 55, top: 4),
                    width: 75,
                    height: 3,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF4B900),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ],
              ),
            ),

            // Lengkungan navy-teal
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: SizedBox(
                height: waveHeight,
                child: CustomPaint(
                  painter: _HeaderWavePainter(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // KARTU LOGIN
  Widget _buildLoginCard(
    AuthProvider authProvider,
    bool isWide,
    bool isNarrow,
    bool isCompact,
    bool isVeryCompact,
  ) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: isWide ? 560 : 480,
      ),
      child: Container(
        width: double.infinity,
        margin: EdgeInsets.symmetric(
          horizontal: isNarrow ? 16 : 24,
          vertical: 4,
        ),
        padding: EdgeInsets.all(
          isVeryCompact ? 14 : (isCompact ? 18 : (isWide ? 28 : 22)),
        ),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF174A78).withValues(alpha: 0.13),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // JUDUL
              Row(
                children: [
                  Flexible(
                    child: Text(
                      'Selamat Datang!',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppTheme.deepNavy,
                        fontSize: isWide ? 30 : 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '👋',
                    style: TextStyle(
                      fontSize: isWide ? 30 : 25,
                    ),
                  ),
                ],
              ),

              SizedBox(height: isCompact ? 6 : 10),

              // DESKRIPSI
              Text(
                'Silakan masuk untuk mengakses SIMPONI UKMPK.',
                style: TextStyle(
                  color: const Color(0xFF737783),
                  fontSize: isWide ? 16 : 13,
                  height: 1.3,
                ),
              ),

              SizedBox(height: isCompact ? 12 : 20),

              // EMAIL
              _buildInputField(
                controller: _emailController,
                hint: 'Email',
                icon: Icons.mail_outline,
                validator: Validators.validateEmail,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                isCompact: isCompact,
              ),

              SizedBox(height: isCompact ? 10 : 14),

              // PASSWORD
              _buildInputField(
                controller: _passwordController,
                hint: 'Password',
                icon: Icons.lock_outline,
                validator: Validators.validatePassword,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _handleLogin(),
                isCompact: isCompact,
                suffix: IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                  onPressed: () {
                    setState(() {
                      _obscurePassword = !_obscurePassword;
                    });
                  },
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: const Color(0xFF737783),
                    size: 22,
                  ),
                ),
              ),

              SizedBox(height: isCompact ? 6 : 12),

              // INGAT SAYA DAN LUPA PASSWORD
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 24,
                        height: 32,
                        child: Checkbox(
                          value: _rememberMe,
                          activeColor: AppTheme.teal,
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                          onChanged: (value) {
                            setState(() {
                              _rememberMe = value ?? false;
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 5),
                      const Text(
                        'Ingat saya',
                        style: TextStyle(
                          color: AppTheme.deepNavy,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize:
                          MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Silakan hubungi admin UKMPK untuk bantuan reset password.',
                          ),
                        ),
                      );
                    },
                    child: const Text(
                      'Lupa Password? →',
                      style: TextStyle(
                        color: AppTheme.teal,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),

              SizedBox(height: isCompact ? 6 : 12),

              // TOMBOL MASUK
              SizedBox(
                height: isVeryCompact ? 42 : (isCompact ? 48 : 56),
                child: ElevatedButton(
                  onPressed:
                      authProvider.isLoading ? null : _handleLogin,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.deepNavy,
                    foregroundColor: Colors.white,
                    elevation: 6,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: authProvider.isLoading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Text(
                              'Masuk',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(width: 14),
                            Icon(
                              Icons.arrow_forward,
                              size: 23,
                            ),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // INPUT EMAIL DAN PASSWORD
  Widget _buildInputField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    required String? Function(String?) validator,
    bool isCompact = false,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    bool obscureText = false,
    Widget? suffix,
    void Function(String)? onSubmitted,
  }) {
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      obscureText: obscureText,
      onFieldSubmitted: onSubmitted,
      style: const TextStyle(
        fontSize: 15,
        color: AppTheme.deepNavy,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(
          color: Color(0xFF858A96),
          fontSize: 15,
        ),
        prefixIcon: Icon(
          icon,
          color: AppTheme.teal,
          size: 24,
        ),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 44,
          minHeight: 44,
        ),
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.white,
        contentPadding: EdgeInsets.symmetric(
          horizontal: 14,
          vertical: isCompact ? 10 : 13,
        ),
        isDense: true,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(
            color: Color(0xFFD6DFEC),
            width: 1.5,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(
            color: AppTheme.teal,
            width: 2,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(
            color: Colors.redAccent,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(
            color: Colors.redAccent,
            width: 2,
          ),
        ),
      ),
    );
  }

  // INFORMASI AKUN
  Widget _buildInformation(bool isCompact, bool isNarrow) {
    return Container(
      margin: EdgeInsets.fromLTRB(isNarrow ? 16 : 24, 4, isNarrow ? 16 : 24, 0),
      padding: EdgeInsets.symmetric(
        horizontal: 14,
        vertical: isCompact ? 8 : 12,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFDDEBFA).withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(24),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            const CircleAvatar(
              radius: 18,
              backgroundColor: Color(0xFF0873B5),
              child: Icon(
                Icons.info_outline,
                color: Colors.white,
                size: 22,
              ),
            ),

            const SizedBox(width: 12),

            Container(
              width: 2,
              color: AppTheme.deepNavy,
            ),

            const SizedBox(width: 12),

            const Expanded(
              child: Text(
                'Akun dibuat oleh Admin UKMPK.\n'
                'Jika belum memiliki akun, hubungi pengurus organisasi.',
                style: TextStyle(
                  color: AppTheme.deepNavy,
                  fontSize: 11,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ILUSTRASI BAGIAN BAWAH
  Widget _buildFooterIllustration(bool isWide) {
    final waveHeight = isWide ? 52.0 : 38.0;

    return SizedBox.expand(
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Positioned.fill(
            bottom: waveHeight * 0.22,
            child: Image.asset(
              'assets/images/ilustrasi_ukmpk.png',
              width: double.infinity,
              height: double.infinity,
              fit: isWide ? BoxFit.contain : BoxFit.fitWidth,
              alignment: Alignment.bottomCenter,
              errorBuilder: (_, _, _) =>
                  const SizedBox.shrink(),
            ),
          ),

          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: waveHeight,
            child: CustomPaint(
              painter: _FooterWavePainter(),
            ),
          ),
        ],
      ),
    );
  }
}

// LENGKUNGAN HEADER NAVY-TEAL
class _HeaderWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final tealPaint = Paint()..color = AppTheme.teal;
    final navyPaint = Paint()..color = AppTheme.deepNavy;

    final tealPath = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(
        size.width * 0.48,
        size.height * 0.95,
        size.width,
        0,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final navyPath = Path()
      ..moveTo(0, size.height * 0.65)
      ..quadraticBezierTo(
        size.width * 0.55,
        size.height * 0.1,
        size.width,
        size.height * 0.35,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(tealPath, tealPaint);
    canvas.drawPath(navyPath, navyPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// LENGKUNGAN FOOTER
class _FooterWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final tealPaint = Paint()..color = AppTheme.teal;
    final navyPaint = Paint()..color = AppTheme.deepNavy;

    final tealPath = Path()
      ..moveTo(0, size.height * 0.25)
      ..quadraticBezierTo(
        size.width * 0.25,
        size.height * 0.0,
        size.width * 0.5,
        size.height * 0.45,
      )
      ..quadraticBezierTo(
        size.width * 0.8,
        size.height * 0.95,
        size.width,
        size.height * 0.3,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final navyPath = Path()
      ..moveTo(0, size.height * 0.55)
      ..quadraticBezierTo(
        size.width * 0.45,
        size.height * 0.95,
        size.width,
        size.height * 0.6,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(tealPath, tealPaint);
    canvas.drawPath(navyPath, navyPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
