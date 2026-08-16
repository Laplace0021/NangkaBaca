import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import '../../../models/quiz_model.dart';
import '../../../core/services/exp_service.dart'; // sesuaikan path sesuai lokasi file exp_service.dart di project-mu
import 'duel_result_screen.dart';

class DuelQuizPlayer2Screen extends StatefulWidget {
  final String duelId;
  final String bookId;
  final String bookTitle;
  final String player1Uid;
  final String player1Name;
  final int player1Score;

  const DuelQuizPlayer2Screen({
    super.key,
    required this.duelId,
    required this.bookId,
    required this.bookTitle,
    required this.player1Uid,
    required this.player1Name,
    required this.player1Score,
  });

  @override
  State<DuelQuizPlayer2Screen> createState() => _DuelQuizPlayer2ScreenState();
}

class _DuelQuizPlayer2ScreenState extends State<DuelQuizPlayer2Screen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final User? _currentUser = FirebaseAuth.instance.currentUser;
  

  bool _isLoading = true;
  List<QuestionModel> _questions = [];
  int _currentIndex = 0;
  int? _selectedAnswerIndex;
  bool _isAnswerSubmitted = false;
  bool _isSubmitting = false;
  int _score = 0;

  @override
  void initState() {
    super.initState();
    _loadQuizData();
      SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  Future<void> _loadQuizData() async {
    try {
      final String bId = widget.bookId.trim();
      if (bId.isEmpty) {
        throw Exception('Error: ID Buku kosong.');
      }

      final snapshot = await _firestore
          .collection('books')
          .doc(bId)
          .collection('quizQuestions')
          .get()
          .timeout(
            const Duration(seconds: 5),
          );

      if (snapshot.docs.isNotEmpty) {
        _questions = snapshot.docs.map((doc) => QuestionModel.fromFirestore(doc)).toList();
      }
    } catch (e) {
      debugPrint('[DuelQuizP2] Error: $e');
    } finally {
      if (_questions.isEmpty) {
        _questions = [
          QuestionModel(
            question: 'Sistem gagal memuat soal. Ini adalah soal bonus!',
            options: ['Lanjut', 'Gagal', 'Error', 'Keluar'],
            correctAnswerIndex: 0,
          ),
        ];
      }
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _handleOptionSelected(int index) {
    if (_isAnswerSubmitted) return;

    setState(() {
      _selectedAnswerIndex = index;
      _isAnswerSubmitted = true;
    });

    if (index == _questions[_currentIndex].correctAnswerIndex) {
      _score += 1;
    }
  }

  void _handleNextQuestion() {
    if (_currentIndex < _questions.length - 1) {
      setState(() {
        _currentIndex++;
        _selectedAnswerIndex = null;
        _isAnswerSubmitted = false;
      });
    } else {
      _finishDuelPlayer2();
    }
  }

  Future<void> _finishDuelPlayer2() async {
    // Cegah double klik
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);

    final user = _currentUser;
    if (user == null) return;

    final int p1Score = widget.player1Score;
    final int p2Score = _score;

    String? winnerUid;
    if (p1Score > p2Score) {
      winnerUid = widget.player1Uid;
    } else if (p2Score > p1Score) {
      winnerUid = user.uid;
    } // Jika seri, winnerUid tetap null

    // 1. UPDATE ROOM DUEL (Pasti berhasil karena Rules mengizinkan)
    try {
      await _firestore.collection('duels').doc(widget.duelId).update({
        'player2Score': p2Score,
        'status': 'completed',
        'winnerUid': winnerUid,
        'completedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('[DuelQuizP2] Error update duel: $e');
    }

    // 2. BAGIKAN EXP (via ExpService supaya xpLog ikut tercatat).
    // Try-catch dipisah agar tidak menghentikan navigasi jika ditolak Rules.
    // ⚠️ Kalau exp lawan (player1) masih sering gagal masuk, kemungkinan
    // besar penyebabnya Firestore Security Rules yang cuma izinkan user
    // menulis ke dokumennya sendiri — ExpService TIDAK memperbaiki itu,
    // cuma memastikan setiap penulisan yang berhasil ikut tercatat di xpLog.
    try {
      if (winnerUid != null) {
        final String loserUid = (winnerUid == user.uid) ? widget.player1Uid : user.uid;

        await ExpService.addExp(
          uid: winnerUid,
          amount: 100,
          source: ExpSource.duelWon,
          description: 'Menang duel buku "${widget.bookTitle}"',
        );
        await _firestore.collection('users').doc(winnerUid).set({
          'duelWins': FieldValue.increment(1),
        }, SetOptions(merge: true));

        await ExpService.addExp(
          uid: loserUid,
          amount: 30,
          source: ExpSource.duelLost,
          description: 'Kalah duel buku "${widget.bookTitle}"',
        );
        await _firestore.collection('users').doc(loserUid).set({
          'duelLosses': FieldValue.increment(1),
        }, SetOptions(merge: true));
      } else {
        // Seri
        await ExpService.addExp(
          uid: user.uid,
          amount: 50,
          source: ExpSource.duelDraw,
          description: 'Seri duel buku "${widget.bookTitle}"',
        );

        await ExpService.addExp(
          uid: widget.player1Uid,
          amount: 50,
          source: ExpSource.duelDraw,
          description: 'Seri duel buku "${widget.bookTitle}"',
        );
      }
    } catch (e) {
      debugPrint('[DuelQuizP2] EXP diblokir Rules (Abaikan): $e');
    }

    if (!mounted) return;

    // 3. PINDAH HALAMAN (Akan selalu dieksekusi apapun yang terjadi)
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => DuelResultScreen(duelId: widget.duelId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF9F6),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded, color: Color(0xFF0F172A)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Menjawab Tantangan ${widget.player1Name}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF0F172A))),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF44ACFF)))
          : _buildQuizContent(),
    );
  }

  Widget _buildQuizContent() {
    final question = _questions[_currentIndex];
    final progress = (_currentIndex + 1) / _questions.length;
    final isLastQuestion = _currentIndex == _questions.length - 1;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('PERTANYAAN ${_currentIndex + 1} DARI ${_questions.length}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF64748B))),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: progress, minHeight: 6, backgroundColor: const Color(0xFFE2E8F0), valueColor: const AlwaysStoppedAnimation(Color(0xFF44ACFF))),
          ),
          const SizedBox(height: 20),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFE2E8F0))),
            child: Text(question.question, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFF0F172A), height: 1.5)),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: ListView.separated(
              itemCount: question.options.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final isSelected = _selectedAnswerIndex == index;
                final isCorrect = index == question.correctAnswerIndex;

                Color borderColor = const Color(0xFFE2E8F0);
                Color bgColor = Colors.white;
                Color textColor = const Color(0xFF0F172A);

                if (_isAnswerSubmitted) {
                  if (isCorrect) {
                    borderColor = const Color(0xFF10B981);
                    bgColor = const Color(0xFFECFDF5);
                    textColor = const Color(0xFF065F46);
                  } else if (isSelected && !isCorrect) {
                    borderColor = const Color(0xFFEF4444);
                    bgColor = const Color(0xFFFEF2F2);
                    textColor = const Color(0xFF991B1B);
                  }
                }

                return InkWell(
                  onTap: _isAnswerSubmitted ? null : () => _handleOptionSelected(index),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(14), border: Border.all(color: borderColor, width: (_isAnswerSubmitted && (isCorrect || isSelected)) ? 2 : 1)),
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isCorrect && _isAnswerSubmitted ? const Color(0xFF10B981) : (isSelected && _isAnswerSubmitted ? const Color(0xFFEF4444) : const Color(0xFFF1F5F9)),
                          ),
                          child: Center(
                            child: Text(String.fromCharCode(65 + index), style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: (_isAnswerSubmitted && (isCorrect || isSelected)) ? Colors.white : const Color(0xFF64748B))),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Text(question.options[index], style: TextStyle(fontSize: 14, color: textColor, fontWeight: (_isAnswerSubmitted && isCorrect) ? FontWeight.bold : FontWeight.normal))),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _isAnswerSubmitted ? _handleNextQuestion : null,
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF44ACFF), disabledBackgroundColor: const Color(0xFFE2E8F0), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  child: _isSubmitting 
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                    : Text(
                        !_isAnswerSubmitted 
                            ? 'Pilih jawaban' 
                            : (isLastQuestion ? 'Lihat Hasil Akhir 🏆' : 'Soal Selanjutnya ➡️'), 
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                                ),
                              ),
                            ),
          ),
        ],
      ),
    );
  }
  @override
  void dispose() {
    // 🔒 Kembalikan layar ke mode Portrait (Berdiri) saat keluar dari kuis
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    super.dispose();
  }
}