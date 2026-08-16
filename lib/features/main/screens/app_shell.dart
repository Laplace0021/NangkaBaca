import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../book/screens/home_screen.dart';
import '../../profile/screens/profile_screen.dart';
import '../../bookshelf/screens/bookshelf_screen.dart';
import '../../arena/screens/arena_screen.dart';
import '../../leaderboard/screens/leaderboard_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _currentIndex = 0;
  DateTime? _lastPressedAt;

  final List<Widget> _pages = [
    const HomeScreen(),
    const ArenaScreen(),
    const BookshelfScreen(),
    const LeaderboardScreen(),
    const ProfileScreen(),
  ];

  // ============================================================
  // CHECK REAL INTERNET CONNECTION
  // ============================================================

  Future<bool> _checkConnection() async {
    try {
      final result = await InternetAddress.lookup(
        'google.com',
      ).timeout(
        const Duration(seconds: 2),
      );

      return result.isNotEmpty &&
          result.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  // ============================================================
  // ARENA OFFLINE ALERT
  // ============================================================

  void _showOfflineArenaAlert() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Row(
          children: [
            Icon(
              Icons.wifi_off_rounded,
              color: Colors.orange,
            ),
            SizedBox(width: 8),
            Text(
              'Akses Dibatasi',
              style: TextStyle(
                fontSize: 16,
              ),
            ),
          ],
        ),
        content: const Text(
          'Kamu tidak bisa mengakses arena dalam mode offline. '
          'Silakan hubungkan ke internet.',
          style: TextStyle(
            fontSize: 13,
            color: Color(0xFF64748B),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'OK',
              style: TextStyle(
                color: Color(0xFF0F172A),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop) return;

          // If not on Home, return to Home first
          if (_currentIndex != 0) {
            setState(() {
              _currentIndex = 0;
            });
            return;
          }

          // Double press to exit
          final now = DateTime.now();

          if (_lastPressedAt == null ||
              now.difference(_lastPressedAt!) >
                  const Duration(seconds: 2)) {
            _lastPressedAt = now;

            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Tekan sekali lagi untuk keluar dari aplikasi',
                ),
                duration: Duration(seconds: 2),
              ),
            );

            return;
          }

          const platform =
              MethodChannel('app.channel.shared.data');

          try {
            await platform.invokeMethod(
              'moveTaskToBack',
            );
          } catch (_) {
            SystemNavigator.pop();
          }
        },

        child: Scaffold(
          body: IndexedStack(
            index: _currentIndex,
            children: _pages,
          ),

          // ======================================================
          // BOTTOM NAVIGATION
          // ======================================================

          bottomNavigationBar: BottomNavigationBar(
            currentIndex: _currentIndex,

            onTap: (index) async {
              const int arenaIndex = 1;
              const int leaderboardIndex = 3;

              // ==================================================
              // ARENA
              // Must be online
              // ==================================================

              if (index == arenaIndex) {
                final isConnected =
                    await _checkConnection();

                if (!isConnected) {
                  _showOfflineArenaAlert();
                  return;
                }
              }

              // ==================================================
              // LEADERBOARD
              // Can be opened offline
              // ==================================================

              if (index == leaderboardIndex) {
                final isConnected =
                    await _checkConnection();

                if (!isConnected) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(
                    const SnackBar(
                      content: Text(
                        '🌐 Kamu offline. Data peringkat '
                        'yang ditampilkan mungkin tidak terbaru.',
                      ),
                      backgroundColor: Colors.orange,
                      duration: Duration(seconds: 3),
                    ),
                  );
                }
              }

              // ==================================================
              // CHANGE PAGE
              // ==================================================

              setState(() {
                _currentIndex = index;
              });
            },

            type: BottomNavigationBarType.fixed,

            backgroundColor: Colors.white,

            selectedItemColor:
                const Color(0xFF44ACFF),

            unselectedItemColor:
                const Color(0xFF8A94A6),

            selectedFontSize: 12,
            unselectedFontSize: 12,

            items: const [
              BottomNavigationBarItem(
                icon: Icon(
                  Icons.home_outlined,
                ),
                activeIcon: Icon(
                  Icons.home,
                ),
                label: 'Beranda',
              ),

              BottomNavigationBarItem(
                icon: Icon(
                  Icons.sports_esports_outlined,
                ),
                activeIcon: Icon(
                  Icons.sports_esports,
                ),
                label: 'Arena',
              ),

              BottomNavigationBarItem(
                icon: Icon(
                  Icons.bookmark_border,
                ),
                activeIcon: Icon(
                  Icons.bookmark,
                ),
                label: 'Rak Buku',
              ),

              BottomNavigationBarItem(
                icon: Icon(
                  Icons.emoji_events_outlined,
                ),
                activeIcon: Icon(
                  Icons.emoji_events,
                ),
                label: 'Peringkat',
              ),

              BottomNavigationBarItem(
                icon: Icon(
                  Icons.person_outline,
                ),
                activeIcon: Icon(
                  Icons.person,
                ),
                label: 'Profil',
              ),
            ],
          ),
        ),
      ),
    );
  }
}