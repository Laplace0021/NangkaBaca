import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../core/services/auth_service.dart';
import '../../main/screens/app_shell.dart';
import 'register_screen.dart';
import '../../admin/screens/admin_dashboard_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // ============================================================
  // CONTROLLERS
  // ============================================================

  final TextEditingController _usernameController =
      TextEditingController();

  final TextEditingController _pinController =
      TextEditingController();

  // ============================================================
  // SERVICES
  // ============================================================

  final AuthService _authService = AuthService();

  // ============================================================
  // LOGO
  // ============================================================

  static const String _logoUrl =
      'https://res.cloudinary.com/mlrv7r4f/image/upload/v1786853607/optimize_logo_nangkabaca.webp';

  // ============================================================
  // STATE
  // ============================================================

  bool _isLoading = false;
  bool _obscurePin = true;

  String? _errorMessage;

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _usernameController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  // ============================================================
  // LOGIN
  // ============================================================

  Future<void> _handleLogin() async {
    if (_isLoading) return;

    final username = _usernameController.text.trim();
    final pin = _pinController.text.trim();

    // ==========================================================
    // VALIDASI
    // ==========================================================

    if (username.isEmpty || pin.isEmpty) {
      setState(() {
        _errorMessage = 'Username dan PIN harus diisi';
      });
      return;
    }

    if (pin.length < 4 || pin.length > 6) {
      setState(() {
        _errorMessage = 'PIN harus terdiri dari 4-6 angka';
      });
      return;
    }

    if (!RegExp(r'^\d+$').hasMatch(pin)) {
      setState(() {
        _errorMessage = 'PIN hanya boleh berisi angka';
      });
      return;
    }

    // ==========================================================
    // LOADING
    // ==========================================================

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // ========================================================
      // FIREBASE LOGIN
      // ========================================================

      final User? user = await _authService.signIn(
        username: username,
        pin: pin,
      );

      if (!mounted) return;

      if (user == null) {
        setState(() {
          _isLoading = false;
          _errorMessage =
              'Gagal masuk. Periksa username dan PIN.';
        });
        return;
      }

      // ========================================================
      // AMBIL DATA USER
      // ========================================================

      final DocumentSnapshot<Map<String, dynamic>> userDoc =
          await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .get();

      if (!mounted) return;

      if (!userDoc.exists) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Data pengguna tidak ditemukan.';
        });
        return;
      }

      final Map<String, dynamic>? userData = userDoc.data();

      final String role =
          userData?['role']?.toString() ?? 'user';

      // ========================================================
      // NAVIGATION
      // ========================================================

      setState(() {
        _isLoading = false;
      });

      if (role == 'admin') {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => const AdminDashboardScreen(),
          ),
        );
      } else {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => const AppShell(),
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = _readableError(e.code);
      });

      debugPrint(
        'Login Firebase Error: ${e.code} - ${e.message}',
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage =
            'Gagal mengambil data pengguna.';
      });

      debugPrint(
        'Firestore Error: ${e.code} - ${e.message}',
      );
    } catch (e, stackTrace) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage =
            'Terjadi kesalahan. Silakan coba lagi.';
      });

      debugPrint('Login Error: $e');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  // ============================================================
  // FIREBASE ERROR
  // ============================================================

  String _readableError(String code) {
    switch (code) {
      case 'user-not-found':
        return 'Username tidak ditemukan';

      case 'wrong-password':
      case 'invalid-credential':
        return 'PIN salah, coba lagi';

      case 'invalid-email':
        return 'Username tidak ditemukan';

      case 'network-request-failed':
        return 'Tidak ada koneksi internet';

      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Coba lagi nanti';

      case 'user-disabled':
        return 'Akun ini telah dinonaktifkan';

      default:
        return 'Gagal masuk. Silakan coba lagi';
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF9F6),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // ==================================================
                // LOGO
                // ==================================================

                _buildLogo(),

                const SizedBox(height: 16),

                // ==================================================
                // TITLE
                // ==================================================

                const Text(
                  'NangkaBaca Digital',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E272E),
                  ),
                ),

                const SizedBox(height: 4),

                const Text(
                  'Aplikasi Membaca Anak & Remaja Desa Nangkakoneng',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    color: Colors.grey,
                  ),
                ),

                const SizedBox(height: 32),

                // ==================================================
                // USERNAME
                // ==================================================

                _buildUsernameField(),

                const SizedBox(height: 16),

                // ==================================================
                // PIN
                // ==================================================

                _buildPinField(),

                const SizedBox(height: 12),

                // ==================================================
                // ERROR
                // ==================================================

                _buildErrorMessage(),

                // ==================================================
                // LOGIN BUTTON
                // ==================================================

                _buildLoginButton(),

                const SizedBox(height: 20),

                // ==================================================
                // REGISTER
                // ==================================================

                _buildRegisterNavigation(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // LOGO
  // ============================================================

  Widget _buildLogo() {
    return RepaintBoundary(
      child: SizedBox(
        width: 120,
        height: 120,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFF44ACFF).withOpacity(0.10),
            shape: BoxShape.rectangle,
          ),
          child: ClipRect(
            child: CachedNetworkImage(
              imageUrl: _logoUrl,

              // Ukuran widget
              width: 120,
              height: 120,

              // Jangan melakukan scaling yang tidak perlu
              fit: BoxFit.contain,

              // ==================================================
              // CACHE
              // ==================================================

              cacheKey: 'nangkabaca_logo',

              // Bitmap yang disimpan di memory hanya 240x240.
              memCacheWidth: 240,
              memCacheHeight: 240,

              // ==================================================
              // TIDAK ADA ANIMASI
              // ==================================================

              fadeInDuration: Duration.zero,
              fadeOutDuration: Duration.zero,

              // ==================================================
              // PLACEHOLDER
              // ==================================================

              placeholder: (context, url) {
                return const Center(
                  child: Icon(
                    Icons.menu_book,
                    size: 50,
                    color: Color(0xFF44ACFF),
                  ),
                );
              },

              // ==================================================
              // ERROR
              // ==================================================

              errorWidget: (context, url, error) {
                return Container(
                  width: 120,
                  height: 120,
                  color: const Color(0xFF44ACFF).withOpacity(0.15),
                  child: const Center(
                    child: Icon(
                      Icons.menu_book,
                      size: 50,
                      color: Color(0xFF44ACFF),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // USERNAME FIELD
  // ============================================================

  Widget _buildUsernameField() {
    return TextField(
      controller: _usernameController,
      textInputAction: TextInputAction.next,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(
        labelText: 'Nama',
        hintText: 'Masukkan nama kamu',
        prefixIcon: const Icon(
          Icons.person_outline,
        ),
        filled: true,
        fillColor: const Color(0xFFF3F4F6),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          vertical: 16,
          horizontal: 16,
        ),
      ),
    );
  }

  // ============================================================
  // PIN FIELD
  // ============================================================

  Widget _buildPinField() {
    return TextField(
      controller: _pinController,
      obscureText: _obscurePin,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      maxLength: 6,
      onSubmitted: (_) {
        if (!_isLoading) {
          _handleLogin();
        }
      },
      decoration: InputDecoration(
        counterText: '',
        labelText: 'PIN',
        hintText: 'Masukkan PIN kamu',
        prefixIcon: const Icon(
          Icons.pin_outlined,
        ),
        suffixIcon: IconButton(
          icon: Icon(
            _obscurePin
                ? Icons.visibility_off
                : Icons.visibility,
            color: Colors.grey,
          ),
          onPressed: () {
            setState(() {
              _obscurePin = !_obscurePin;
            });
          },
        ),
        filled: true,
        fillColor: const Color(0xFFF3F4F6),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          vertical: 16,
          horizontal: 16,
        ),
      ),
    );
  }

  // ============================================================
  // ERROR MESSAGE
  // ============================================================

  Widget _buildErrorMessage() {
    if (_errorMessage == null) {
      return const SizedBox(height: 12);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF1F2),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: const Color(0xFFFF6B6B),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.error_outline,
              color: Color(0xFFFF6B6B),
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _errorMessage!,
                style: const TextStyle(
                  color: Color(0xFFFF6B6B),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // LOGIN BUTTON
  // ============================================================

  Widget _buildLoginButton() {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: _isLoading
            ? null
            : _handleLogin,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF44ACFF),
          disabledBackgroundColor:
              const Color(0xFF44ACFF).withOpacity(0.6),
          disabledForegroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 0,
        ),
        child: _isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Text(
                'Masuk',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
      ),
    );
  }

  // ============================================================
  // REGISTER NAVIGATION
  // ============================================================

  Widget _buildRegisterNavigation() {
    return GestureDetector(
      onTap: _isLoading
          ? null
          : () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const RegisterScreen(),
                ),
              );
            },
      child: RichText(
        textAlign: TextAlign.center,
        text: const TextSpan(
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey,
          ),
          children: [
            TextSpan(
              text: 'Belum punya akun? ',
            ),
            TextSpan(
              text: 'Daftar',
              style: TextStyle(
                color: Color(0xFF44ACFF),
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}