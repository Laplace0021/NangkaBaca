import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../models/duel_model.dart';

class DuelResultScreen extends StatelessWidget {
  final String duelId;
  const DuelResultScreen({super.key, required this.duelId});

  @override
  Widget build(BuildContext context) {
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Color(0xFF1E272E)),
          onPressed: () => Navigator.popUntil(context, (route) => route.isFirst),
        ),
        title: const Text('Hasil Pertandingan', style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF1E272E))),
        centerTitle: true,
      ),
      body: FutureBuilder<DocumentSnapshot>(
        future: FirebaseFirestore.instance.collection('duels').doc(duelId).get(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: Color(0xFF44ACFF)));
          }

          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: Text('Data duel tidak ditemukan'));
          }

          final duel = DuelModel.fromFirestore(snapshot.data!);

          final bool isP1 = currentUserId == duel.player1Uid;
          final int myScore = isP1 ? duel.player1Score : duel.player2Score;
          final int opponentScore = isP1 ? duel.player2Score : duel.player1Score;
          final String opponentName = isP1 ? duel.player2Name : duel.player1Name;

          final bool isWin = myScore > opponentScore;
          final bool isDraw = myScore == opponentScore;

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              children: [
                const Spacer(),
                Icon(
                  isWin ? Icons.emoji_events_rounded : (isDraw ? Icons.handshake_rounded : Icons.sentiment_dissatisfied_rounded),
                  size: 80,
                  color: isWin ? const Color(0xFFFF9F43) : (isDraw ? const Color(0xFF44ACFF) : const Color(0xFF94A3B8)),
                ),
                const SizedBox(height: 16),
                Text(
                  isWin ? 'HORE, KAMU MENANG! 🏆' : (isDraw ? 'PERTANDINGAN SERI! 🤝' : 'YAH, KAMU KALAH! ⚔️'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Color(0xFF1E272E)),
                ),
                const SizedBox(height: 8),
                Text(
                  isWin ? '+100 EXP Ditambahkan' : (isDraw ? '+50 EXP Ditambahkan' : '+30 EXP Partisipasi'),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF10B981)),
                ),
                const SizedBox(height: 32),

                // Card Skor
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Column(
                        children: [
                          const Text('Kamu', style: TextStyle(color: Color(0xFF64748B), fontSize: 13)),
                          const SizedBox(height: 4),
                          Text('$myScore', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF1E272E))),
                        ],
                      ),
                      const Text('VS', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFFFF7A9A))),
                      Column(
                        children: [
                          Text(opponentName, style: const TextStyle(color: Color(0xFF64748B), fontSize: 13)),
                          const SizedBox(height: 4),
                          Text('$opponentScore', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF1E272E))),
                        ],
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () => Navigator.popUntil(context, (route) => route.isFirst),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF44ACFF), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                    child: const Text('Kembali ke Beranda', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}