import 'dart:io';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/services/auth_service.dart';
import '../../auth/screens/login_screen.dart';
import '../../book/screens/manage_offline_storage.dart';
import 'user_report_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Map<String, dynamic> _calculateLevelInfo(int totalExp) {
    int level = 1;
    int expForNextLevel = 100;
    int currentLevelExp = totalExp;

    while (currentLevelExp >= expForNextLevel) {
      currentLevelExp -= expForNextLevel;
      level++;
      expForNextLevel = level * 100;
    }

    String title = 'Pembaca Pemula';

    if (level >= 10) {
      title = 'Suhu Membaca';
    } else if (level >= 5) {
      title = 'Pembaca Setia';
    } else if (level >= 3) {
      title = 'Pembaca Rajin';
    }

    return {
      'level': level,
      'title': title,
      'currentExp': currentLevelExp,
      'maxExp': expForNextLevel,
    };
  }

  Future<int> _fetchCurrentUserRank(String uid) async {
    try {
      final snapshot = await FirebaseFirestore.instance.collection('users').get();

      var docs = snapshot.docs.where((doc) {
        final data = doc.data();
        final role = (data['role'] ?? 'user').toString().toLowerCase();
        return role == 'user';
      }).toList();

      docs.sort((a, b) {
        final dataA = a.data();
        final dataB = b.data();
        
        final expA = (dataA['exp'] is num) ? (dataA['exp'] as num).toInt() : 0;
        final expB = (dataB['exp'] is num) ? (dataB['exp'] as num).toInt() : 0;
        
        return expB.compareTo(expA);
      });

      final index = docs.indexWhere((doc) => doc.id == uid);
      return index == -1 ? 0 : index + 1;
    } catch (e) {
      debugPrint('Error fetching rank: $e');
      return 0;
    }
  }

  Future<void> _handleLogout(BuildContext context) async {
    final authService = AuthService();

    final shouldLogout = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF0F5),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.logout_rounded,
                color: Color(0xFFFF5252),
                size: 32,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Keluar Akun',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E272E),
              ),
            ),
          ],
        ),
        content: const Text(
          'Apakah kamu yakin ingin keluar?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            color: Color(0xFF64748B),
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: const BorderSide(color: Color(0xFFE2E8F0)),
                    ),
                  ),
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text(
                    'Batal',
                    style: TextStyle(
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF5252),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    elevation: 0,
                  ),
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text(
                    'Keluar',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (shouldLogout != true || !context.mounted) return;

    try {
      await FirebaseFirestore.instance.terminate();
      await FirebaseFirestore.instance.clearPersistence();
      await authService.signOut();
      await FirebaseFirestore.instance.enableNetwork();

      if (!context.mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const LoginScreen(),
        ),
        (route) => false,
      );
    } catch (e) {
      debugPrint('Error saat logout: $e');

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal keluar akun: $e'),
          backgroundColor: const Color(0xFFFF5252),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Scaffold(
        body: Center(
          child: Text('User tidak ditemukan'),
        ),
      );
    }

    final firestore = FirebaseFirestore.instance;

    return Scaffold(
      backgroundColor: const Color(0xFFBCE3F7),
      body: SafeArea(
        top: false,
        bottom: false,
        child: StreamBuilder<DocumentSnapshot>(
          stream: firestore
              .collection('users')
              .doc(user.uid)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(
                  color: Color(0xFF44ACFF),
                ),
              );
            }

            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Gagal memuat profil.\n\n${snapshot.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                    ),
                  ),
                ),
              );
            }

            if (!snapshot.hasData || !snapshot.data!.exists) {
              return const Center(
                child: Text(
                  'Data profil tidak ditemukan.',
                  style: TextStyle(
                    color: Color(0xFF64748B),
                  ),
                ),
              );
            }

            final data = snapshot.data!.data() as Map<String, dynamic>;

            final String name = (data['name'] ?? '').toString().trim();
            final String displayName = name.isNotEmpty ? name : 'Pengguna';
            final int totalExp = (data['exp'] as num?)?.toInt() ?? 0;
            final levelInfo = _calculateLevelInfo(totalExp);
            final int level = levelInfo['level'];
            final String title = levelInfo['title'];

            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header Biru
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                    color: const Color(0xFFBCE3F7),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(height: 20),
                        const Text(
                          'Profil Saya',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1E272E),
                          ),
                        ),
                        const SizedBox(height: 16),
                        CircleAvatar(
                          radius: 44,
                          backgroundColor: Colors.white,
                          child: Text(
                            displayName.isNotEmpty ? displayName[0].toUpperCase() : '?',
                            style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E272E),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          displayName,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E272E),
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF0F5),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFFFF9BB5),
                              width: 1.5,
                            ),
                          ),
                          child: Text(
                            'Level $level  $title',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1E272E),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  // Konten Putih
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                    child: Container(
                      width: double.infinity,
                      color: Colors.white,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Level Card
                          _buildLevelCard(data),
                          
                          const SizedBox(height: 20),

                          // Statistik Saya
                          const Text(
                            'Statistik Saya',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1E272E),
                            ),
                          ),
                          const SizedBox(height: 12),
                          
                          // 3 Mini Cards
                          _buildStatCards(data, user.uid),
                          
                          const SizedBox(height: 12),

                          // 2 Big Cards (Win/Lose)
                          _buildWinLoseCards(data),
                          
                          const SizedBox(height: 20),

                          // Storage Card
                          const StorageInfoCardWidget(),
                          
                          const SizedBox(height: 16),

                          // Laporan & Keluhan
                          _buildProfileActionTile(
                            icon: Icons.report_problem_outlined,
                            title: 'Laporan & Keluhan',
                            subtitle: 'Sampaikan masalah atau masukan',
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const UserReportScreen(),
                                ),
                              );
                            },
                          ),
                          
                          const SizedBox(height: 12),

                          // Logout Button
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(
                                  color: Color(0xFFE2E8F0),
                                  width: 1.5,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: () => _handleLogout(context),
                              child: const Text(
                                'Keluar Akun',
                                style: TextStyle(
                                  color: Color(0xFFEF4444),
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                          
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildLevelCard(Map<String, dynamic> userData) {
    final int exp = (userData['exp'] as num?)?.toInt() ?? 0;
    final levelInfo = _calculateLevelInfo(exp);

    final int level = levelInfo['level'];
    final String levelTitle = levelInfo['title'];
    final int currentExp = levelInfo['currentExp'];
    final int maxExp = levelInfo['maxExp'];
    final double progress = maxExp > 0 ? (currentExp / maxExp).clamp(0.0, 1.0) : 0.0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFFF0F5),
            Color(0xFFBCE3F7),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFFF9BB5),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Level Saya',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Level $level',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E272E),
                ),
              ),
              Text(
                '$currentExp / $maxExp EXP',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            levelTitle,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: Colors.white,
              color: const Color(0xFFFF9BB5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCards(Map<String, dynamic> userData, String uid) {
    final int booksRead = (userData['completedBooksCount'] as num?)?.toInt() ?? 0;
    final int quizDone = (userData['quizDone'] as num?)?.toInt() ?? 0;

    return Row(
      children: [
        Expanded(
          child: _buildMiniStatCard(
            'Buku Dibaca',
            '$booksRead',
            Icons.menu_book_rounded,
            const Color(0xFFFF9BB5),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildMiniStatCard(
            'Kuis Selesai',
            '$quizDone',
            Icons.quiz_rounded,
            const Color(0xFF44ACFF),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FutureBuilder<int>(
            future: _fetchCurrentUserRank(uid),
            builder: (context, rankSnapshot) {
              final rank = rankSnapshot.data ?? 0;
              return _buildMiniStatCard(
                'Peringkat',
                rankSnapshot.connectionState == ConnectionState.waiting
                    ? '...'
                    : (rank > 0 ? '#$rank' : '-'),
                Icons.leaderboard_rounded,
                const Color(0xFFFFD700),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildWinLoseCards(Map<String, dynamic> userData) {
    final int duelWins = (userData['duelWins'] as num?)?.toInt() ?? 0;
    final int duelLosses = (userData['duelLosses'] as num?)?.toInt() ?? 0;

    return Row(
      children: [
        Expanded(
          child: _buildBigStatCard(
            'Jumlah Menang',
            '$duelWins',
            Icons.emoji_events_rounded,
            const Color(0xFF10B981),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildBigStatCard(
            'Jumlah Kalah',
            '$duelLosses',
            Icons.close_rounded,
            const Color(0xFFEF4444),
          ),
        ),
      ],
    );
  }

  Widget _buildMiniStatCard(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 18,
            color: color,
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E272E),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBigStatCard(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              icon,
              size: 20,
              color: color,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E272E),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileActionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                icon,
                size: 20,
                color: const Color(0xFFEA580C),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E272E),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: Color(0xFF94A3B8),
            ),
          ],
        ),
      ),
    );
  }
}

// Storage Info Card
class StorageInfoCardWidget extends StatefulWidget {
  const StorageInfoCardWidget({super.key});

  @override
  State<StorageInfoCardWidget> createState() => _StorageInfoCardWidgetState();
}

class _StorageInfoCardWidgetState extends State<StorageInfoCardWidget> {
  double _cacheSizeInMb = 0.0;
  bool _isLoading = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _calculateCacheSize();
  }

  Future<void> _calculateCacheSize() async {
    try {
      final Directory appDir = await getApplicationDocumentsDirectory();
      final Directory cacheDir = Directory('${appDir.path}/book_cache');

      if (!await cacheDir.exists()) {
        if (!mounted) return;
        setState(() {
          _cacheSizeInMb = 0.0;
          _isLoading = false;
        });
        return;
      }

      final files = cacheDir.listSync(recursive: true);
      int totalBytes = 0;

      for (final entity in files) {
        if (entity is File && entity.path.toLowerCase().endsWith('.pdf')) {
          totalBytes += await entity.length();
        }
      }

      if (!mounted) return;

      setState(() {
        _cacheSizeInMb = totalBytes / (1024 * 1024);
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error menghitung cache: $e');
      if (!mounted) return;
      setState(() {
        _cacheSizeInMb = 0.0;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const double maxLimitMb = 500.0;
    final double progress = (_cacheSizeInMb / maxLimitMb).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.sd_storage_rounded,
                color: Color(0xFF44ACFF),
                size: 20,
              ),
              SizedBox(width: 8),
              Text(
                'Penyimpanan Buku Offline',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E272E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _isLoading
              ? const LinearProgressIndicator()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Terpakai: ${_cacheSizeInMb.toStringAsFixed(1)} MB',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        Text(
                          'Batas: ${maxLimitMb.toStringAsFixed(0)} MB',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress,
                        backgroundColor: const Color(0xFFE2E8F0),
                        color: progress > 0.8 ? Colors.orange : const Color(0xFF44ACFF),
                        minHeight: 6,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 36,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ManageOfflineStorageScreen(),
                            ),
                          );
                          _calculateCacheSize();
                        },
                        icon: const Icon(
                          Icons.settings_outlined,
                          size: 16,
                          color: Color(0xFF1E272E),
                        ),
                        label: const Text(
                          'Kelola Buku Terunduh',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF1E272E),
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(
                            color: Color(0xFFE2E8F0),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ],
      ),
    );
  }
}