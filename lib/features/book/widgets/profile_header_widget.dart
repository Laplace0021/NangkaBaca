import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ProfileHeaderWidget extends StatelessWidget {
  final String? uid;
  final FirebaseFirestore firestore;

  const ProfileHeaderWidget({
    super.key,
    required this.uid,
    required this.firestore,
  });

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

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: const Color(0xFFBCE3F7),
      child: SafeArea(
        bottom: false, // Jangan batasi bawah agar konten menyatu dengan mulus
        child: StreamBuilder<DocumentSnapshot>(
          stream: uid != null
              ? firestore.collection('users').doc(uid).snapshots()
              : null,
          builder: (context, snapshot) {
            // Tampilan Loading dengan struktur tinggi yang konsisten agar tidak "ketiban"
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Selamat membaca,',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey[700],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Container(
                      width: 140,
                      height: 26,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Placeholder baris level & progress bar loading
                    Container(
                      width: double.infinity,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ],
                ),
              );
            }

            String name = 'Pembaca Cilik';
            int totalExp = 0;
            bool isAdmin = false;

            if (snapshot.hasData && snapshot.data != null && snapshot.data!.exists) {
              final data = snapshot.data!.data() as Map<String, dynamic>?;
              name = data?['name'] ?? name;
              totalExp = data?['exp'] ?? 0;
              isAdmin = data?['role'] == 'admin';
            }

            final levelInfo = _calculateLevelInfo(totalExp);
            final int level = levelInfo['level'];
            final String levelTitle = levelInfo['title'];
            final int currentExp = levelInfo['currentExp'];
            final int maxExp = levelInfo['maxExp'];
            final double progress = (currentExp / maxExp).clamp(0.0, 1.0);

            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Selamat membaca,',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (isAdmin)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF6C5CE7),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'ADMIN',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E272E),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Level $level $levelTitle',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[800],
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '$currentExp / $maxExp EXP',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E272E),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Progress Bar dengan Warna Dibalik & Stroke Putih
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Colors.white,
                              width: 1.5,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 6,
                              backgroundColor: Colors.transparent,
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${(progress * 100).toInt()}%',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E272E),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}