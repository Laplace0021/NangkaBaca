import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:internet_connection_checker/internet_connection_checker.dart';

import '../../admin/screens/admin_dashboard_screen.dart';
import '../../main/screens/app_shell.dart';
import 'login_screen.dart';

class RoleWrapper extends StatefulWidget {
  const RoleWrapper({super.key});

  @override
  State<RoleWrapper> createState() => _RoleWrapperState();
}

class _RoleWrapperState extends State<RoleWrapper>
    with WidgetsBindingObserver {
  // ============================================================
  // CACHE USER
  // ============================================================

  String? _cachedUid;
  String? _cachedRole;

  // ============================================================
  // STATE
  // ============================================================

  bool _isInitialized = false;
  bool _isOffline = false;
  bool _isLoadingUser = false;

  User? _firebaseUser;

  StreamSubscription<User?>? _authSubscription;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _initialize();
  }

  Future<void> _initialize() async {
    // ------------------------------------------------------------
    // 1. Load cached user terlebih dahulu
    // ------------------------------------------------------------

    await _loadCachedUserData();

    if (!mounted) return;

    // ------------------------------------------------------------
    // 2. Check koneksi
    // ------------------------------------------------------------

    await _checkConnectivity();

    if (!mounted) return;

    // ------------------------------------------------------------
    // 3. Ambil user Firebase yang sudah tersimpan
    // ------------------------------------------------------------

    _firebaseUser = FirebaseAuth.instance.currentUser;

    // ------------------------------------------------------------
    // 4. Dengarkan perubahan auth
    // ------------------------------------------------------------

    _authSubscription = FirebaseAuth.instance.authStateChanges().listen(
      (user) {
        if (!mounted) return;

        _handleAuthStateChanged(user);
      },
    );

    // ------------------------------------------------------------
    // 5. Proses current user jika sudah tersedia
    // ------------------------------------------------------------

    await _handleAuthStateChanged(_firebaseUser);

    if (!mounted) return;

    setState(() {
      _isInitialized = true;
    });
  }

  // ============================================================
  // DISPOSE
  // ============================================================

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    _authSubscription?.cancel();

    super.dispose();
  }

  // ============================================================
  // APP LIFECYCLE
  // ============================================================

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshConnectivity();
    }
  }

  Future<void> _refreshConnectivity() async {
    final isConnected =
        await InternetConnectionChecker().hasConnection;

    if (!mounted) return;

    final wasOffline = _isOffline;

    setState(() {
      _isOffline = !isConnected;
    });

    // ----------------------------------------------------------
    // Jika sebelumnya offline kemudian kembali online
    // ----------------------------------------------------------

    if (wasOffline && isConnected) {
      final user = FirebaseAuth.instance.currentUser;

      if (user != null) {
        await _loadOnlineUser(user);
      }
    }
  }

  // ============================================================
  // CONNECTIVITY
  // ============================================================

  Future<void> _checkConnectivity() async {
    try {
      final isConnected =
          await InternetConnectionChecker().hasConnection;

      if (!mounted) return;

      setState(() {
        _isOffline = !isConnected;
      });
    } catch (_) {
      // Jika pengecekan koneksi gagal,
      // anggap offline agar cache tetap bisa digunakan.
      if (!mounted) return;

      setState(() {
        _isOffline = true;
      });
    }
  }

  // ============================================================
  // CACHE
  // ============================================================

  Future<void> _loadCachedUserData() async {
    final prefs = await SharedPreferences.getInstance();

    if (!mounted) return;

    _cachedUid = prefs.getString('user_uid');
    _cachedRole = prefs.getString('user_role');
  }

  Future<void> _saveCachedUserData(
    String uid,
    String role,
  ) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setString('user_uid', uid);
    await prefs.setString('user_role', role);

    if (!mounted) return;

    // ----------------------------------------------------------
    // Hanya update state jika memang berubah.
    // Ini TIDAK dipanggil dari build().
    // ----------------------------------------------------------

    if (_cachedUid != uid || _cachedRole != role) {
      setState(() {
        _cachedUid = uid;
        _cachedRole = role;
      });
    }
  }

  Future<void> _clearCachedUserData() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove('user_uid');
    await prefs.remove('user_role');

    if (!mounted) return;

    setState(() {
      _cachedUid = null;
      _cachedRole = null;
    });
  }

  // ============================================================
  // AUTH STATE
  // ============================================================

  Future<void> _handleAuthStateChanged(User? user) async {
    if (!mounted) return;

    _firebaseUser = user;

    // ----------------------------------------------------------
    // USER LOGOUT / TIDAK ADA FIREBASE USER
    // ----------------------------------------------------------

    if (user == null) {
      // Jika OFFLINE dan masih punya cached user,
      // jangan hapus cache.
      //
      // Ini yang memungkinkan user terakhir masuk
      // ketika internet tidak tersedia.

      if (_isOffline &&
          _cachedUid != null &&
          _cachedUid!.isNotEmpty) {
        if (mounted) {
          setState(() {
            _isLoadingUser = false;
          });
        }

        return;
      }

      // Kalau ONLINE dan Firebase memang tidak punya user,
      // cache tidak boleh dipakai sebagai login aktif.
      if (!_isOffline) {
        await _clearCachedUserData();
      }

      if (!mounted) return;

      setState(() {
        _isLoadingUser = false;
      });

      return;
    }

    // ----------------------------------------------------------
    // FIREBASE USER ADA
    // ----------------------------------------------------------

    if (_isOffline) {
      // --------------------------------------------------------
      // OFFLINE
      // --------------------------------------------------------
      //
      // Kalau cache UID cocok dengan Firebase user,
      // langsung gunakan role dari cache.
      //

      if (_cachedUid == user.uid &&
          _cachedRole != null &&
          _cachedRole!.isNotEmpty) {
        if (!mounted) return;

        setState(() {
          _isLoadingUser = false;
        });

        return;
      }

      // Tidak ada cache yang cocok.
      // Jangan paksa Firestore ketika offline.
      if (!mounted) return;

      setState(() {
        _isLoadingUser = false;
      });

      return;
    }

    // ----------------------------------------------------------
    // ONLINE
    // ----------------------------------------------------------

    await _loadOnlineUser(user);
  }

  // ============================================================
  // LOAD ONLINE USER
  // ============================================================

  Future<void> _loadOnlineUser(User user) async {
    if (!mounted) return;

    setState(() {
      _isLoadingUser = true;
    });

    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (!mounted) return;

      // --------------------------------------------------------
      // USER DOCUMENT TIDAK ADA
      // --------------------------------------------------------

      if (!userDoc.exists) {
        await _clearCachedUserData();

        if (!mounted) return;

        setState(() {
          _isLoadingUser = false;
        });

        return;
      }

      // --------------------------------------------------------
      // AMBIL ROLE
      // --------------------------------------------------------

      final data = userDoc.data();

      final String role =
          data?['role']?.toString() ?? 'user';

      // --------------------------------------------------------
      // SIMPAN CACHE
      // --------------------------------------------------------

      await _saveCachedUserData(
        user.uid,
        role,
      );

      if (!mounted) return;

      setState(() {
        _firebaseUser = user;
        _isLoadingUser = false;
      });
    } catch (e) {
      // --------------------------------------------------------
      // Jika gagal mengambil Firestore:
      // coba gunakan cache.
      // --------------------------------------------------------

      if (!mounted) return;

      if (_cachedUid == user.uid &&
          _cachedRole != null &&
          _cachedRole!.isNotEmpty) {
        setState(() {
          _isLoadingUser = false;
        });

        return;
      }

      setState(() {
        _isLoadingUser = false;
      });
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    // ----------------------------------------------------------
    // Tunggu cache + connectivity selesai
    // ----------------------------------------------------------

    if (!_isInitialized) {
      return const _LoadingScreen(
        message: 'Menyiapkan aplikasi...',
      );
    }

    // ==========================================================
    // OFFLINE MODE
    // ==========================================================

    if (_isOffline) {
      // --------------------------------------------------------
      // CASE 1:
      // Ada cached user
      //
      // LANGSUNG MASUK APP
      // --------------------------------------------------------

      if (_cachedUid != null &&
          _cachedUid!.isNotEmpty &&
          _cachedRole != null &&
          _cachedRole!.isNotEmpty) {
        return _buildCachedHome();
      }

      // --------------------------------------------------------
      // Tidak ada user terakhir
      // --------------------------------------------------------

      return const LoginScreen();
    }

    // ==========================================================
    // ONLINE MODE
    // ==========================================================

    final user = _firebaseUser;

    // ----------------------------------------------------------
    // Belum login
    // ----------------------------------------------------------

    if (user == null) {
      return const LoginScreen();
    }

    // ----------------------------------------------------------
    // Sedang mengambil role
    // ----------------------------------------------------------

    if (_isLoadingUser) {
      return const _LoadingScreen(
        message: 'Memuat data profil...',
      );
    }

    // ----------------------------------------------------------
    // Setelah login online:
    // gunakan cached role yang sudah disimpan
    // ----------------------------------------------------------

    final role = _cachedRole ?? 'user';

    if (role == 'admin') {
      return const AdminDashboardScreen();
    }

    return const AppShell();
  }

  // ============================================================
  // OFFLINE HOME
  // ============================================================

  Widget _buildCachedHome() {
    debugPrint(
      '📱 OFFLINE MODE',
    );

    debugPrint(
      '👤 Cached UID: $_cachedUid',
    );

    debugPrint(
      '🎭 Cached Role: $_cachedRole',
    );

    if (_cachedRole == 'admin') {
      return const AdminDashboardScreen();
    }

    return const AppShell();
  }
}

// ================================================================
// LOADING SCREEN
// ================================================================

class _LoadingScreen extends StatelessWidget {
  final String message;

  const _LoadingScreen({
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFFFAF9F6),
      body: Center(
        child: CircularProgressIndicator(
          color: Color(0xFF44ACFF),
        ),
      ),
    );
  }
}