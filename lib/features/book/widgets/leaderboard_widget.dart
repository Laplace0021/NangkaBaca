import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../leaderboard/screens/leaderboard_screen.dart';

class LeaderboardWidget extends StatefulWidget {
  final String? currentUid;
  final FirebaseFirestore firestore;

  const LeaderboardWidget({
    super.key,
    required this.currentUid,
    required this.firestore,
  });

  @override
  State<LeaderboardWidget> createState() => _LeaderboardWidgetState();
}

class _LeaderboardWidgetState extends State<LeaderboardWidget> {
  late Future<List<Map<String, dynamic>>> _weeklyLeaderboardFuture;

  @override
  void initState() {
    super.initState();
    _weeklyLeaderboardFuture = _loadWeeklyLeaderboard();
  }

  /// Logika perhitungan Mingguan (7 hari terakhir) meniru LeaderboardScreen
  Future<List<Map<String, dynamic>>> _loadWeeklyLeaderboard() async {
    final usersSnapshot = await widget.firestore.collection('users').get();

    final users = usersSnapshot.docs
        .where((doc) => (doc.data()['role'] ?? 'user') == 'user')
        .toList();

    // 7 hari terakhir
    final startDate = DateTime.now().subtract(const Duration(days: 7));

    // Ambil xpLog dalam rentang waktu mingguan
    final xpLogSnapshot = await widget.firestore
        .collectionGroup('xpLog')
        .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(startDate))
        .get();

    // Jumlahkan amount per uid
    final Map<String, int> expByUid = {};
    for (final logDoc in xpLogSnapshot.docs) {
      final uid = logDoc.reference.parent.parent?.id;
      if (uid == null) continue;
      final amount = (logDoc.data()['amount'] as num?)?.toInt() ?? 0;
      expByUid[uid] = (expByUid[uid] ?? 0) + amount;
    }

    return users.map((doc) {
      final data = doc.data();
      return {
        'uid': doc.id,
        'name': data['name'] ?? 'Pembaca',
        'exp': expByUid[doc.id] ?? 0,
      };
    }).toList()
      ..sort((a, b) => (b['exp'] as int).compareTo(a['exp'] as int));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ============================================================
          // HEADER
          // ============================================================
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Papan Peringkat Mingguan',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E272E),
                ),
              ),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const LeaderboardScreen(),
                    ),
                  );
                },
                child: const Text(
                  'Lihat Semua',
                  style: TextStyle(
                    fontSize: 14,
                    color: Color(0xFF44ACFF),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // ============================================================
          // LEADERBOARD DATA FUTURE BUILDER
          // ============================================================
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _weeklyLeaderboardFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Container(
                  height: 180,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF9BB5),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFFF7096), width: 1.5),
                  ),
                  child: const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                );
              }

              if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty) {
                return const SizedBox.shrink();
              }

              final processedUsers = snapshot.data!;
              final top5Users = processedUsers.take(5).toList();

              return Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFFF9BB5), // Warna latar pink pastel utama
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFFFF7096), // Border pink tegas
                    width: 1.5,
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14.5),
                  child: Column(
                    children: List.generate(
                      top5Users.length,
                      (index) {
                        final user = top5Users[index];
                        final String userId = user['uid'];
                        final String userName = user['name'];
                        final int userExp = user['exp'];

                        final bool isCurrentUser = userId == widget.currentUid;

                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: isCurrentUser ? Colors.white : Colors.transparent,
                            border: isCurrentUser
                                ? const Border(
                                    top: BorderSide(color: Color(0xFFCBD5E1), width: 1),
                                    bottom: BorderSide(color: Color(0xFFCBD5E1), width: 1),
                                  )
                                : null,
                          ),
                          child: Row(
                            children: [
                              // Rank Number
                              SizedBox(
                                width: 24,
                                child: Text(
                                  '${index + 1}',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1E272E),
                                  ),
                                ),
                              ),

                              const SizedBox(width: 12),

                              // Avatar Placeholder Bulat
                              const CircleAvatar(
                                radius: 16,
                                backgroundColor: Color(0xFFE2E8F0),
                                child: Icon(
                                  Icons.person,
                                  size: 18,
                                  color: Color(0xFF94A3B8),
                                ),
                              ),

                              const SizedBox(width: 12),

                              // User Name
                              Expanded(
                                child: Text(
                                  isCurrentUser ? '$userName (Kamu)' : userName,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: isCurrentUser ? FontWeight.bold : FontWeight.w600,
                                    color: const Color(0xFF1E272E),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),

                              // EXP Mingguan
                              Text(
                                '$userExp EXP',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF1E272E),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}