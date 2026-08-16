import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminManageUsersScreen extends StatelessWidget {
  const AdminManageUsersScreen({super.key});

  // Fungsi mengubah role pengguna
  Future<void> _changeUserRole(String uid, String newRole, BuildContext context) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({'role': newRole});
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Role berhasil diubah menjadi $newRole'), backgroundColor: Colors.green));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal mengubah role: $e'), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: const IconThemeData(color: Color(0xFF1E272E)),
        title: const Text('Kelola Pengguna', style: TextStyle(color: Color(0xFF1E272E), fontWeight: FontWeight.bold)),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('users').orderBy('exp', descending: true).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: Color(0xFF44ACFF)));
          }
          final users = snapshot.data?.docs ?? [];
          if (users.isEmpty) return const Center(child: Text('Belum ada pengguna.'));

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: users.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final data = users[index].data() as Map<String, dynamic>;
              final uid = users[index].id;
              final name = data['name'] ?? data['username'] ?? 'Tanpa Nama';
              final role = data['role'] ?? 'user';
              final exp = data['exp'] ?? 0;

              return Container(
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE2E8F0))),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: role == 'admin' ? const Color(0xFFADDCEE) : const Color(0xFFE2E8F0),
                    child: Icon(role == 'admin' ? Icons.admin_panel_settings : Icons.person, color: const Color(0xFF1E272E)),
                  ),
                  title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  subtitle: Text('Role: $role • $exp EXP', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) => _changeUserRole(uid, value, context),
                    itemBuilder: (context) => [
                      const PopupMenuItem(value: 'user', child: Text('Jadikan User Biasa')),
                      const PopupMenuItem(value: 'admin', child: Text('Jadikan Admin')),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}