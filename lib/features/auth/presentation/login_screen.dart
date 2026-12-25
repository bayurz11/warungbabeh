import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:heroicons_flutter/heroicons_flutter.dart';
import 'package:restopos_mobile/app/session/access_profile.dart';
import 'package:restopos_mobile/app/session/session_controller.dart';
import 'package:restopos_mobile/app/widgets/app_toast.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  static const _brandGreen = Color(0xFF0D6B3A);
  static const _brandDeepGreen = Color(0xFF004B36);
  static const _brandCream = Color(0xFFFFF6D8);
  static const _fieldBorder = Color(0xFFFFE8A3);

  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    final lastUsername = ref
        .read(sessionControllerProvider.notifier)
        .getLastLoginUsername();

    if (lastUsername.isNotEmpty) {
      _usernameController.text = lastUsername;
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = MediaQuery.of(context).size;
    final keyboardInset = MediaQuery.of(context).viewInsets.bottom;
    final sessionState = ref.watch(sessionControllerProvider);
    final headerHeight = (size.height * 0.4).clamp(288.0, 360.0).toDouble();
    final panelTop = headerHeight - 36;
    final formTop = headerHeight - 8;
    final isCompactHeader = size.width < 480 || size.height < 700;
    final logoSize = isCompactHeader ? 68.0 : 84.0;

    ref.listen(sessionControllerProvider, (previous, next) {
      if (next.errorMessage != null &&
          next.errorMessage != previous?.errorMessage) {
        AppToast.error(context, next.errorMessage!);
      }

      if (next.isAuthenticated && previous?.isAuthenticated != true) {
        AppToast.success(
          context,
          'Login berhasil. Mengarahkan ke area kerja Anda.',
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            final accessProfile = AppAccessProfile.fromSession(next.session);
            context.go(accessProfile.defaultRoute);
          }
        });
      }
    });

    if (sessionState.isAuthenticated) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final accessProfile = AppAccessProfile.fromSession(
            sessionState.session,
          );
          context.go(accessProfile.defaultRoute);
        }
      });
    }

    return Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          SizedBox(
            height: headerHeight,
            width: double.infinity,
            child: ClipPath(
              clipper: _LoginHeaderClipper(),
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_brandGreen, _brandDeepGreen],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 620),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Image.asset(
                              'assets/images/warung_babeh_logo.png',
                              width: logoSize,
                              height: logoSize,
                              fit: BoxFit.contain,
                              semanticLabel: 'Logo Warung Babeh',
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Selamat datang kembali',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w500,
                                fontSize: isCompactHeader ? 27 : 30,
                                height: 1.12,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Masuk ke akun Anda untuk melanjutkan transaksi kasir, pemesanan meja, dan pembayaran.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: _brandCream.withValues(alpha: 0.95),
                                fontSize: isCompactHeader ? 13.5 : 15,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            top: panelTop,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFFCF2), _brandCream],
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(34)),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Column(
                  children: [
                    SizedBox(height: formTop),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          28,
                          22,
                          28,
                          keyboardInset > 0 ? keyboardInset + 24 : 30,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: _usernameController,
                              enabled: !sessionState.isLoading,
                              decoration: _fieldDecoration(
                                label: 'Username',
                                hint: 'Masukkan username',
                                icon: HeroiconsOutline.named('user'),
                              ),
                            ),
                            const SizedBox(height: 18),
                            TextField(
                              controller: _passwordController,
                              enabled: !sessionState.isLoading,
                              obscureText: _obscurePassword,
                              decoration: _fieldDecoration(
                                label: 'Password',
                                hint: 'Masukkan password',
                                icon: HeroiconsOutline.named('lockClosed'),
                                suffixIcon: IconButton(
                                  onPressed: () {
                                    setState(() {
                                      _obscurePassword = !_obscurePassword;
                                    });
                                  },
                                  icon: Icon(
                                    _obscurePassword
                                        ? HeroiconsOutline.named('eye')
                                        : HeroiconsOutline.named('eyeSlash'),
                                    color: _brandDeepGreen.withValues(
                                      alpha: 0.7,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 32),
                            SizedBox(
                              height: 58,
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: _brandGreen,
                                  foregroundColor: _brandCream,
                                  elevation: 2,
                                  shadowColor: _brandDeepGreen.withValues(
                                    alpha: 0.28,
                                  ),
                                  textStyle: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                    fontSize: 18,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(22),
                                  ),
                                ),
                                onPressed: sessionState.isLoading
                                    ? null
                                    : _submit,
                                child: Text(
                                  sessionState.isLoading ? 'Masuk...' : 'Masuk',
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              'Masuk ke akun operasional Anda untuk mulai menggunakan aplikasi.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: _brandDeepGreen.withValues(alpha: 0.7),
                                height: 1.45,
                              ),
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
    );
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    ref.read(sessionControllerProvider.notifier).clearError();

    final username = _usernameController.text.trim();
    final password = _passwordController.text;

    if (username.isEmpty && password.isEmpty) {
      AppToast.error(context, 'Username/email dan password belum diisi.');
      return;
    }

    if (username.isEmpty) {
      AppToast.error(context, 'Username atau email belum diisi.');
      return;
    }

    if (password.isEmpty) {
      AppToast.error(context, 'Password belum diisi.');
      return;
    }

    final success = await ref
        .read(sessionControllerProvider.notifier)
        .signIn(username: username, password: password);

    if (!mounted || !success) {
      return;
    }

    context.go('/dashboard');
  }

  InputDecoration _fieldDecoration({
    required String label,
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    final borderRadius = BorderRadius.circular(18);

    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, color: _brandDeepGreen),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Colors.white,
      labelStyle: const TextStyle(color: Color(0xFF5F6E61), fontSize: 13),
      floatingLabelStyle: const TextStyle(
        color: Color(0xFF5F6E61),
        fontSize: 13,
      ),
      hintStyle: const TextStyle(color: Color(0xFF9B977E)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      enabledBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: const BorderSide(color: _fieldBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: borderRadius,
        borderSide: const BorderSide(color: _brandGreen, width: 1.4),
      ),
    );
  }
}

class _LoginHeaderClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path();

    path.lineTo(0, size.height * 0.9);
    path.quadraticBezierTo(
      size.width * 0.5,
      size.height * 1.03,
      size.width,
      size.height * 0.9,
    );
    path.lineTo(size.width, 0);
    path.close();

    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
