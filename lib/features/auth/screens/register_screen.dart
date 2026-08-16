import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/services/auth_service.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  // ============================================================
  // CONTROLLERS
  // ============================================================

  final TextEditingController _usernameController =
      TextEditingController();

  final TextEditingController _pinController =
      TextEditingController();

  final TextEditingController _confirmPinController =
      TextEditingController();

  // ============================================================
  // SERVICES
  // ============================================================

  final AuthService _authService = AuthService();

  // ============================================================
  // STATE
  // ============================================================

  bool _isLoading = false;
  bool _obscurePin = true;
  bool _obscureConfirmPin = true;

  String? _errorMessage;

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    _usernameController.dispose();
    _pinController.dispose();
    _confirmPinController.dispose();
    super.dispose();
  }

  // ============================================================
  // REGISTER
  // ============================================================

  Future<void> _handleRegister() async {
    if (_isLoading) return;

    final username = _usernameController.text.trim();
    final pin = _pinController.text.trim();
    final confirmPin = _confirmPinController.text.trim();

    // ==========================================================
    // VALIDASI
    // ==========================================================

    if (username.isEmpty ||
        pin.isEmpty ||
        confirmPin.isEmpty) {
      setState(() {
        _errorMessage = 'Semua kolom harus diisi';
      });
      return;
    }

    if (username.length < 3) {
      setState(() {
        _errorMessage = 'Nama minimal 3 karakter';
      });
      return;
    }

    if (pin.length < 4 || pin.length > 6) {
      setState(() {
        _errorMessage = 'PIN minimal terdiri dari 6 angka';
      });
      return;
    }

    if (!RegExp(r'^\d+$').hasMatch(pin)) {
      setState(() {
        _errorMessage = 'PIN hanya boleh berisi angka';
      });
      return;
    }

    if (pin != confirmPin) {
      setState(() {
        _errorMessage = 'PIN tidak cocok';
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
      // REGISTER FIREBASE
      // ========================================================

      final User? user = await _authService.register(
        username: username,
        pin: pin,
      );

      if (!mounted) return;

      if (user == null) {
        setState(() {
          _errorMessage = 'Gagal membuat akun';
          _isLoading = false;
        });
        return;
      }

      // ========================================================
      // BERHASIL
      //
      // Tidak melakukan Navigator ke AppShell.
      //
      // Firebase Auth akan memperbarui authStateChanges().
      // RoleWrapper/AppShell dapat menangani user yang baru login.
      // ========================================================

      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(
                Icons.check_circle,
                color: Colors.white,
                size: 20,
              ),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Akun berhasil dibuat! Selamat datang.',
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = _readableError(e.code);
      });

      debugPrint(
        'Firebase Register Error: ${e.code} - ${e.message}',
      );
    } catch (e, stackTrace) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage =
            'Gagal mendaftar. Silakan coba lagi.';
      });

      debugPrint('Register Error: $e');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  // ============================================================
  // FIREBASE ERROR
  // ============================================================

  String _readableError(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'Nama pengguna sudah digunakan';

      case 'weak-password':
        return 'PIN terlalu lemah';

      case 'invalid-email':
        return 'Format username tidak valid';

      case 'network-request-failed':
        return 'Tidak ada koneksi internet';

      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Coba lagi nanti';

      case 'operation-not-allowed':
        return 'Metode pendaftaran belum diaktifkan';

      default:
        return 'Gagal mendaftar. Silakan coba lagi';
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
                // TITLE
                // ==================================================

                const SizedBox(height: 16),

                const Text(
                  'Buat Akun Baru',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E272E),
                  ),
                ),

                const SizedBox(height: 4),

                const Text(
                  'Daftar dengan Nama Panggilan & PIN Rahasiamu',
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

                const SizedBox(height: 16),

                // ==================================================
                // CONFIRM PIN
                // ==================================================

                _buildConfirmPinField(),

                const SizedBox(height: 12),

                // ==================================================
                // ERROR
                // ==================================================

                _buildErrorMessage(),

                const SizedBox(height: 12),

                // ==================================================
                // REGISTER BUTTON
                // ==================================================

                _buildRegisterButton(),

                const SizedBox(height: 20),

                // ==================================================
                // LOGIN NAVIGATION
                // ==================================================

                _buildLoginNavigation(),

                const SizedBox(height: 16),

                // ==================================================
                // VERSION
                // ==================================================

                const Text(
                  'NangkaBaca Digital v1.0.0',
                  style: TextStyle(
                    fontSize: 11,
                    color: Color(0xFFCBD5E1),
                  ),
                ),
              ],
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
        hintText: 'Masukkan nama panggilanmu',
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
      textInputAction: TextInputAction.next,
      maxLength: 6,
      decoration: InputDecoration(
        counterText: '',
        labelText: 'PIN',
        hintText: 'Buat PIN (6 angka)',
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
  // CONFIRM PIN FIELD
  // ============================================================

  Widget _buildConfirmPinField() {
    return TextField(
      controller: _confirmPinController,
      obscureText: _obscureConfirmPin,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      maxLength: 6,
      onSubmitted: (_) {
        if (!_isLoading) {
          _handleRegister();
        }
      },
      decoration: InputDecoration(
        counterText: '',
        labelText: 'Konfirmasi PIN',
        hintText: 'Ketik ulang PIN kamu',
        prefixIcon: const Icon(
          Icons.pin_outlined,
        ),
        suffixIcon: IconButton(
          icon: Icon(
            _obscureConfirmPin
                ? Icons.visibility_off
                : Icons.visibility,
            color: Colors.grey,
          ),
          onPressed: () {
            setState(() {
              _obscureConfirmPin =
                  !_obscureConfirmPin;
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
      return const SizedBox.shrink();
    }

    return Container(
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
    );
  }

  // ============================================================
  // REGISTER BUTTON
  // ============================================================

  Widget _buildRegisterButton() {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: _isLoading
            ? null
            : _handleRegister,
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
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: Colors.white,
                ),
              )
            : const Text(
                'Daftar Sekarang',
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
  // LOGIN NAVIGATION
  // ============================================================

  Widget _buildLoginNavigation() {
    return GestureDetector(
      onTap: _isLoading
          ? null
          : () {
              Navigator.of(context).pop();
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
              text: 'Sudah punya akun? ',
            ),
            TextSpan(
              text: 'Masuk',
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