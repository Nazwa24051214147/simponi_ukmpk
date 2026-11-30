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
        final role = authProvider.user?.primaryRole ??
            AppConstants.roleAnggota;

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
            final isWide = screenWidth > 700;

            return SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: Column(
                    children: [
                      // HEADER: FOTO GEDUNG UNESA
                      _buildHeader(
                        screenWidth: screenWidth,
                        isWide: isWide,
                      ),

                      // LOGIN CARD
                      Transform.translate(
                        offset: const Offset(0, -5),
                        child: _buildLoginCard(
                          authProvider,
                          isWide,
                        ),
                      ),

                      // INFORMASI AKUN
                      _buildInformation(),

                      // ILUSTRASI BAGIAN BAWAH
                      _buildFooterIllustration(),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader({
    required double screenWidth,
    required bool isWide,
  }) {
    final headerHeight = isWide ? 570.0 : screenWidth * 0.76;

    return SizedBox(
      height: headerHeight,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Foto gedung UNESA
          Image.asset(
            'assets/images/gambar_unesa.png',
            fit: BoxFit.cover,
            alignment: Alignment.topRight,
            errorBuilder: (_, __, ___) =>
                Container(color: const Color(0xFFDCEBFA)),
          ),

          // Efek fade agar teks terbaca
          Container(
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

          // Fade bagian bawah
          const DecoratedBox(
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

          // Identitas SIMPONI
          Positioned(
            left: isWide ? 60 : 28,
            right: isWide ? 60 : 28,
            top: headerHeight * 0.22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: isWide ? 150 : 112,
                  height: isWide ? 150 : 112,
                  padding: const EdgeInsets.all(5),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Image.asset(
                    'assets/images/logo_ukmpk.png',
                    fit: BoxFit.contain,
                  ),
                ),
                SizedBox(height: isWide ? 28 : 18),
                Text(
                  AppConstants.appName,
                  style: TextStyle(
                    color: AppTheme.deepNavy,
                    fontSize: isWide ? 42 : 29,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  AppConstants.appTagline,
                  style: TextStyle(
                    color: AppTheme.teal,
                    fontSize: isWide ? 22 : 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  AppConstants.appMotto,
                  style: TextStyle(
                    color: AppTheme.deepNavy,
                    fontSize: isWide ? 25 : 20,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Container(
                  margin: const EdgeInsets.only(left: 85, top: 5),
                  width: 100,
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
              height: isWide ? 110 : 75,
              child: CustomPaint(
                painter: _HeaderWavePainter(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoginCard(
    AuthProvider authProvider,
    bool isWide,
  ) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.symmetric(
        horizontal: isWide ? 100 : 36,
      ),
      padding: EdgeInsets.all(isWide ? 36 : 26),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.96),
        borderRadius: BorderRadius.circular(34),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF174A78).withOpacity(0.13),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    'Selamat Datang!',
                    style: TextStyle(
                      color: AppTheme.deepNavy,
                      fontSize: isWide ? 36 : 27,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '👋',
                  style: TextStyle(fontSize: isWide ? 38 : 32),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Silakan masuk untuk mengakses SIMPONI UKMPK.',
              style: TextStyle(
                color: const Color(0xFF737783),
                fontSize: isWide ? 20 : 17,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 30),

            // EMAIL
            _buildInputField(
              controller: _emailController,
              hint: 'Email',
              icon: Icons.mail_outline,
              validator: Validators.validateEmail,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
            ),

            const SizedBox(height: 20),

            // PASSWORD
            _buildInputField(
              controller: _passwordController,
              hint: 'Password',
              icon: Icons.lock_outline,
              validator: Validators.validatePassword,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _handleLogin(),
              suffix: IconButton(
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
                  size: 28,
                ),
              ),
            ),

            const SizedBox(height: 18),

            // INGAT SAYA DAN LUPA PASSWORD
            Row(
              children: [
                Checkbox(
                  value: _rememberMe,
                  activeColor: AppTheme.teal,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                  onChanged: (value) {
                    setState(() {
                      _rememberMe = value ?? false;
                    });
                  },
                ),
                const Expanded(
                  child: Text(
                    'Ingat saya',
                    style: TextStyle(
                      color: AppTheme.deepNavy,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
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
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),

            // TOMBOL MASUK
            SizedBox(
              height: isWide ? 76 : 62,
              child: ElevatedButton(
                onPressed:
                    authProvider.isLoading ? null : _handleLogin,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.deepNavy,
                  foregroundColor: Colors.white,
                  elevation: 6,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                  ),
                ),
                child: authProvider.isLoading
                    ? const CircularProgressIndicator(
                        color: Colors.white,
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Text(
                            'Masuk',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(width: 18),
                          Icon(Icons.arrow_forward, size: 30),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    required String? Function(String?) validator,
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
        fontSize: 19,
        color: AppTheme.deepNavy,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(
          color: Color(0xFF858A96),
          fontSize: 20,
        ),
        prefixIcon: Icon(
          icon,
          color: AppTheme.teal,
          size: 34,
        ),
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 22,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(
            color: Color(0xFFD6DFEC),
            width: 1.8,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(
            color: AppTheme.teal,
            width: 2,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(
            color: Colors.redAccent,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(
            color: Colors.redAccent,
            width: 2,
          ),
        ),
      ),
    );
  }

  Widget _buildInformation() {
    return Container(
      margin: const EdgeInsets.fromLTRB(36, 32, 36, 12),
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 20,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFDDEBFA).withOpacity(0.85),
        borderRadius: BorderRadius.circular(32),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 22,
            backgroundColor: Color(0xFF0873B5),
            child: Icon(
              Icons.info_outline,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(width: 18),
          Container(
            width: 3,
            height: 55,
            color: AppTheme.deepNavy,
          ),
          const SizedBox(width: 18),
          const Expanded(
            child: Text(
              'Akun dibuat oleh Admin UKMPK.\n'
              'Jika belum memiliki akun, hubungi pengurus organisasi.',
              style: TextStyle(
                color: AppTheme.deepNavy,
                fontSize: 15,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }


  Widget _buildFooterIllustration() {
    return SizedBox(
      height: MediaQuery.of(context).size.width * 0.50,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/ilustrasi_ukmpk.png',
              fit: BoxFit.fitWidth,
              alignment: Alignment.bottomCenter,
              errorBuilder: (_, __, ___) =>
                  const SizedBox.shrink(),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: 65,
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