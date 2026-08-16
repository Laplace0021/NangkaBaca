import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminLeaderboardScreen extends StatelessWidget {
  const AdminLeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: const IconThemeData(color: Color(0xFF1E272E)),
        title: const Text('Papan Peringkat', style: TextStyle(color: Color(0xFF1E272E), fontWeight: FontWeight.bold)),
      ),
      body: StreamBuilder<QuerySnapshot>(
        // Mengurutkan berdasarkan EXP tertinggi, ambil batas 50 teratas
        stream: FirebaseFirestore.instance.collection('users').orderBy('exp', descending: true).limit(50).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: Color(0xFF44ACFF)));
          }
          final users = snapshot.data?.docs ?? [];
          if (users.isEmpty) return const Center(child: Text('Belum ada data EXP.'));

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: users.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final data = users[index].data() as Map<String, dynamic>;
              final name = data['name'] ?? data['username'] ?? 'Pembaca';
              final exp = data['exp'] ?? 0;
              final rank = index + 1;

              // Memberi warna medali untuk peringkat 1, 2, 3
              Color rankColor = const Color(0xFF94A3B8); // Default abu-abu
              if (rank == 1) rankColor = const Color(0xFFFFD700); // Emas
              if (rank == 2) rankColor = const Color(0xFFC0C0C0); // Perak
              if (rank == 3) rankColor = const Color(0xFFCD7F32); // Perunggu

              return Container(
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE2E8F0))),
                child: ListTile(
                  leading: Container(
                    width: 36, height: 36,
                    decoration: BoxDecoration(color: rankColor.withOpacity(0.2), shape: BoxShape.circle),
                    child: Center(child: Text('#$rank', style: TextStyle(fontWeight: FontWeight.bold, color: rank <= 3 ? rankColor : const Color(0xFF1E272E)))),
                  ),
                  title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF1E272E))),
                  trailing: Text('$exp EXP', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14, color: Color(0xFF44ACFF))),
                ),
              );
            },
          );
        },
      ),
    );
  }
}