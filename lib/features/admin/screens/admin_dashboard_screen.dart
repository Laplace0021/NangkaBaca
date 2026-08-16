import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/services/auth_service.dart';
import 'admin_manage_books_screen.dart'; // Sesuaikan path jika berbeda
import 'admin_manage_quizzes_screen.dart'; // Pastikan file ini ada
import 'admin_manage_users_screen.dart';
import 'admin_manage_reports_screen.dart';
import 'admin_leaderboard_screen.dart';


class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});
  Future<void> _handleLogout(BuildContext context) async {
    final authService = AuthService();
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar Akun'),
        content: const Text('Apakah kamu yakin ingin keluar dari Mode Admin?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF5252),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (shouldLogout == true && context.mounted) {
      try {
        // 1. Bersihkan cache lokal Firestore agar data akun lama benar-benar hilang
        await FirebaseFirestore.instance.terminate();
        await FirebaseFirestore.instance.clearPersistence();
        // 2. Lakukan proses Sign Out Firebase Auth
        await authService.signOut();
        // 3. Aktifkan kembali jaringan Firestore untuk sesi berikutnya
        await FirebaseFirestore.instance.enableNetwork();
        // Biarkan StreamBuilder/RoleWrapper di akar aplikasi yang menangani navigasi otomatis ke LoginScreen
      } catch (e) {
        debugPrint('Error saat logout: $e');
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal keluar akun: $e')),
          );
        }
      }
    }
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF9F6),
      appBar: AppBar(
        title: const Text(
          'Dashboard Admin',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: Color(0xFF1E293B),
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('books').snapshots(),
        builder: (context, bookSnapshot) {
          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('users').snapshots(),
            builder: (context, userSnapshot) {
              // FIX: soal kuis tersimpan di subkoleksi books/{bookId}/quizQuestions,
              // bukan di koleksi top-level 'quizzes' (yang memang tidak pernah
              // ditulis oleh app manapun). Pakai collectionGroup agar bisa
              // menghitung semua soal dari seluruh buku sekaligus.
              return StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collectionGroup('quizQuestions')
                    .snapshots(),
                builder: (context, quizSnapshot) {
                  return StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance.collection('duels').snapshots(),
                    builder: (context, duelSnapshot) {
                      
                      final totalBuku = bookSnapshot.hasData ? bookSnapshot.data!.docs.length : 0;
                      final totalUser = userSnapshot.hasData ? userSnapshot.data!.docs.length : 0;
                      final totalKuis = quizSnapshot.hasData ? quizSnapshot.data!.docs.length : 0;
                      final totalDuel = duelSnapshot.hasData ? duelSnapshot.data!.docs.length : 0;
                      return SingleChildScrollView(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'RINGKASAN DATA',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF64748B),
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 10),
                            GridView.count(
                              crossAxisCount: 2,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              childAspectRatio: 1.5,
                              children: [
                                _buildStatCard('Total Pengguna', '$totalUser', 'Akun terdaftar'),
                                _buildStatCard('Total Buku', '$totalBuku', 'Buku tersedia'),
                                _buildStatCard('Total Kuis', '$totalKuis', 'Soal kuis tersimpan'),
                                _buildStatCard('Sesi Duel', '$totalDuel', 'Total dimainkan'),
                              ],
                            ),
                            const SizedBox(height: 24),
                            const Text(
                              'MANAJEMEN DATA',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF64748B),
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 10),
                            
                            _buildMenuCard(
                              context,
                              title: 'Kelola Buku',
                              subtitle: '$totalBuku Buku terdaftar',
                              icon: Icons.menu_book_rounded,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => const AdminManageBooksScreen()),
                                );
                              },
                            ),
                            const SizedBox(height: 10),
                            _buildMenuCard(
                              context,
                              title: 'Kelola Kuis',
                              subtitle: '$totalKuis Soal kuis tersimpan',
                              icon: Icons.help_outline_rounded,
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => const AdminManageQuizzesScreen()),
                                );
                              },
                            ),
                            const SizedBox(height: 10),
                            _buildMenuCard(
                            context,
                            title: 'Kelola Pengguna',
                            subtitle: '$totalUser Pengguna terdaftar',
                            icon: Icons.people_alt_rounded,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const AdminManageUsersScreen()),
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                          _buildMenuCard(
                          context,
                          title: 'Papan Peringkat (Leaderboard)',
                          subtitle: 'Lihat peringkat EXP pembaca',
                          icon: Icons.leaderboard_rounded,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const AdminLeaderboardScreen()),
                            );
                          },
                        ),
                          const SizedBox(height: 10),
                          _buildMenuCard(
                            context,
                            title: 'Laporan & Keluhan',
                            subtitle: 'Masukan dari pengguna',
                            icon: Icons.error_outline_rounded,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const AdminManageReportsScreen()),
                              );
                            },
                          ),
                            const SizedBox(height: 30),
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: ElevatedButton(
                                onPressed: () => _handleLogout(context),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFBAE6FD),
                                  foregroundColor: const Color(0xFF0369A1),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Text(
                                  'Keluar dari Mode Admin',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
  Widget _buildStatCard(String title, String value, String subtitle) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF472B6).withOpacity(0.2),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 9,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }
  Widget _buildMenuCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Material(
        color: Colors.transparent, // Mencegah warning ListTile background
        borderRadius: BorderRadius.circular(12),
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF08A),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: const Color(0xFFCA8A04), size: 22),
          ),
          title: Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: Color(0xFF1E293B),
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF64748B),
              ),
            ),
          ),
          trailing: const Icon(
            Icons.arrow_forward_ios_rounded,
            size: 14,
            color: Color(0xFF94A3B8),
          ),
          onTap: onTap,
        ),
      ),
    );
  }
}