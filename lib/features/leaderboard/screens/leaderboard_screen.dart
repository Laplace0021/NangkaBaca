import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  int _selectedTab = 0;
  late Future<List<Map<String, dynamic>>> _leaderboardFuture;
  int _refreshKey = 0;

  @override
  void initState() {
    super.initState();
    _leaderboardFuture = _loadLeaderboard();
  }

  void _onTabChanged(int index) {
    if (_selectedTab == index) return;
    setState(() {
      _selectedTab = index;
      _refreshKey++;
      _leaderboardFuture = _loadLeaderboard();
    });
  }

  DateTime? _startDateForTab() {
    final now = DateTime.now();
    if (_selectedTab == 0) {
      return now.subtract(const Duration(days: 7));
    } else if (_selectedTab == 1) {
      return DateTime(now.year, now.month, 1);
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> _loadLeaderboard() async {
    final usersSnapshot =
        await FirebaseFirestore.instance.collection('users').get();

    final users = usersSnapshot.docs
        .where((doc) => (doc.data()['role'] ?? 'user') == 'user')
        .toList();

    final startDate = _startDateForTab();

    if (startDate == null) {
      return users.map((doc) {
        final data = doc.data();
        return {
          'uid': doc.id,
          'name': data['name'] ?? 'Pembaca',
          'exp': (data['exp'] as num?)?.toInt() ?? 0,
        };
      }).toList()
        ..sort((a, b) => (b['exp'] as int).compareTo(a['exp'] as int));
    }

    final xpLogSnapshot = await FirebaseFirestore.instance
        .collectionGroup('xpLog')
        .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(startDate))
        .get();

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
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFA8D4EF),
        statusBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFA8D4EF),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // --- HEADER & TAB FILTER (TIDAK DI-REFRESH) ---
              Container(
                width: double.infinity,
                color: const Color(0xFFA8D4EF),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF1E272E)),
                          onPressed: () => Navigator.pop(context),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                        const SizedBox(width: 12),
                        const Text(
                          'Papan Juara Baca',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E272E),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFFFF).withOpacity(0.4),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          _buildTabItem('Minggu Ini', 0),
                          _buildTabItem('Bulan Ini', 1),
                          _buildTabItem('Semua Masa', 2),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // --- CONTENT LEADERBOARD (HANYA INI YANG DI-REFRESH) ---
              Expanded(
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  key: ValueKey(_refreshKey),
                  future: _leaderboardFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return Container(
                        width: double.infinity,
                        decoration: const BoxDecoration(
                          color: Color(0xFFFFFFFF),
                          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                        ),
                        child: const Center(
                          child: CircularProgressIndicator(color: Color(0xFFA8D4EF)),
                        ),
                      );
                    }

                    if (snapshot.hasError) {
                      return Container(
                        width: double.infinity,
                        decoration: const BoxDecoration(
                          color: Color(0xFFFFFFFF),
                          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                        ),
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              'Gagal memuat leaderboard: ${snapshot.error}',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      );
                    }

                    final processedUsers = snapshot.data ?? [];

                    if (processedUsers.isEmpty) {
                      return Container(
                        width: double.infinity,
                        decoration: const BoxDecoration(
                          color: Color(0xFFFFFFFF),
                          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                        ),
                        child: const Center(
                          child: Text(
                            'Belum ada data leaderboard',
                            style: TextStyle(color: Color(0xFF64748B)),
                          ),
                        ),
                      );
                    }

                    int currentUserRank = 0;
                    Map<String, dynamic>? currentUserData;

                    for (int i = 0; i < processedUsers.length; i++) {
                      if (processedUsers[i]['uid'] == currentUserId) {
                        currentUserRank = i + 1;
                        currentUserData = processedUsers[i];
                        break;
                      }
                    }

                    final top3 = processedUsers.take(3).toList();
                    final remainingUsers = processedUsers.skip(3).toList();

                    return Container(
                      width: double.infinity,
                      decoration: const BoxDecoration(
                        color: Color(0xFFFFFFFF),
                        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                      ),
                      child: Column(
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              physics: const BouncingScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
                              child: Column(
                                children: [
                                  // PODIUM TOP 3
                                  _buildPodiumSection(top3),
                                  const SizedBox(height: 24),

                                  // LIST RANK 4 KE BAWAH
                                  ListView.builder(
                                    itemCount: remainingUsers.length,
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    itemBuilder: (context, index) {
                                      final user = remainingUsers[index];
                                      final rank = index + 4;

                                      return Container(
                                        margin: const EdgeInsets.only(bottom: 10),
                                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFFFFFF),
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(color: const Color(0xFFE2E8F0)),
                                        ),
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Row(
                                              children: [
                                                SizedBox(
                                                  width: 28,
                                                  child: Text(
                                                    '$rank',
                                                    style: const TextStyle(
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 15,
                                                      color: Color(0xFF64748B),
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                Text(
                                                  user['name'],
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 14,
                                                    color: Color(0xFF1E272E),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            Text(
                                              '${user['exp']} EXP',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                color: Color(0xFF1E272E),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // STICKY FOOTER: POSISI USER
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            decoration: const BoxDecoration(
                              color: Color(0xFFFE9EC7),
                              border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      currentUserRank > 0 ? '$currentUserRank' : '-',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        color: Color(0xFF1E272E),
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    const Text(
                                      'Kamu',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                        color: Color(0xFF1E272E),
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  '${currentUserData != null ? currentUserData['exp'] : 0} EXP',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: Color(0xFF1E272E),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabItem(String title, int index) {
    bool isSelected = _selectedTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => _onTabChanged(index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFFE9EC7) : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: const Color(0xFF1E272E),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPodiumSection(List<Map<String, dynamic>> top3) {
    final rank1 = top3.isNotEmpty ? top3[0] : null;
    final rank2 = top3.length > 1 ? top3[1] : null;
    final rank3 = top3.length > 2 ? top3[2] : null;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _buildPodiumColumn(
          name: rank2 != null ? rank2['name'] : 'Kosong',
          exp: rank2 != null ? rank2['exp'] : 0,
          rank: 2,
          boxHeight: rank2 != null ? 75 : 40,
          boxColor: rank2 != null ? const Color(0xFFF9F6C4) : const Color(0xFFF1F5F9),
        ),
        const SizedBox(width: 12),
        _buildPodiumColumn(
          name: rank1 != null ? rank1['name'] : 'Kosong',
          exp: rank1 != null ? rank1['exp'] : 0,
          rank: 1,
          boxHeight: rank1 != null ? 100 : 40,
          boxColor: rank1 != null ? const Color(0xFFFE9EC7) : const Color(0xFFF1F5F9),
        ),
        const SizedBox(width: 12),
        _buildPodiumColumn(
          name: rank3 != null ? rank3['name'] : 'Kosong',
          exp: rank3 != null ? rank3['exp'] : 0,
          rank: 3,
          boxHeight: rank3 != null ? 60 : 40,
          boxColor: rank3 != null ? const Color(0xFFF9F6C4) : const Color(0xFFF1F5F9),
        ),
      ],
    );
  }

  Widget _buildPodiumColumn({
    required String name,
    required int exp,
    required int rank,
    required double boxHeight,
    required Color boxColor,
  }) {
    return Expanded(
      child: Column(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFFFFFFF),
              border: Border.all(color: const Color(0xFFCBD5E1), width: 1.5),
            ),
            child: const Icon(Icons.person, color: Color(0xFF64748B), size: 24),
          ),
          const SizedBox(height: 4),
          Text(
            name,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1E272E),
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            name != 'Kosong' ? '$exp EXP' : '-',
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            height: boxHeight,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: boxColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Text(
              '$rank',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E272E),
              ),
            ),
          ),
        ],
      ),
    );
  }
}