import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import '../../../models/book_model.dart';
import '../../../models/quiz_model.dart';

class DuelQuizPlayer1Screen extends StatefulWidget {
  final Book book;
  final String opponentUid;
  final String opponentName;

  const DuelQuizPlayer1Screen({
    super.key,
    required this.book,
    required this.opponentUid,
    required this.opponentName,
  });

  @override
  State<DuelQuizPlayer1Screen> createState() => _DuelQuizPlayer1ScreenState();
}

class _DuelQuizPlayer1ScreenState extends State<DuelQuizPlayer1Screen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final User? _currentUser = FirebaseAuth.instance.currentUser;

  bool _isLoading = true;
  List<QuestionModel> _questions = [];
  int _currentIndex = 0;
  int? _selectedAnswerIndex;
  bool _isAnswerSubmitted = false;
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
      // 🛠️ FIX: Validasi ID sebelum memanggil Firestore
      final String bookId = widget.book.id.trim();
      if (bookId.isEmpty) {
        throw Exception('Error: ID Buku kosong, tidak bisa load soal.');
      }

      // 🛠️ FIX: Hapus GetOptions agar tidak bentrok dengan Cache internal
      final snapshot = await _firestore
          .collection('books')
          .doc(bookId)
          .collection('quizQuestions')
          .get() 
          .timeout(
            const Duration(seconds: 5),
          );

      if (snapshot.docs.isNotEmpty) {
        _questions = snapshot.docs.map((doc) => QuestionModel.fromFirestore(doc)).toList();
      }
    } catch (e) {
      debugPrint('[DuelQuizP1] Error: $e');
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
      _finishDuelPlayer1();
    }
  }

  Future<void> _finishDuelPlayer1() async {
    final user = _currentUser;
    if (user == null) return;

    try {
      // Simpan tantangan baru ke koleksi duels (Status: waiting_opponent)
      await _firestore.collection('duels').add({
        'bookId': widget.book.id,
        'bookTitle': widget.book.title,
        'bookCoverUrl': widget.book.coverUrl,
        'player1Uid': user.uid,
        'player1Name': user.displayName ?? user.email?.split('@').first ?? 'Player 1',
        'player1Score': _score,
        'player2Uid': widget.opponentUid,
        'player2Name': widget.opponentName,
        'player2Score': 0,
        'status': 'waiting_opponent',
        'winnerUid': null,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      // Pop-up notifikasi bahwa tantangan sukses dikirim
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Tantangan Terkirim! ⚔️',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: Text(
            'Skor kamu ($_score Benar) sudah disimpan.\n'
            'Lawanmu (${widget.opponentName}) akan mengerjakan kuis ini saat membuka aplikasi.',
          ),
          actions: [
            Center(
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF44ACFF),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.popUntil(context, (route) => route.isFirst);
                },
                child: const Text(
                  'Kembali ke Beranda',
                  style: TextStyle(color: Colors.white),
                ),
          ),
        ),
      ],
    ),
      );
    } catch (e) {
      debugPrint('[DuelQuizP1] Error save: $e');
    }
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
        title: Text('Duel vs ${widget.opponentName}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF0F172A))),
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
                  child: Text(!_isAnswerSubmitted ? 'Pilih jawaban' : (isLastQuestion ? 'Kirim Tantangan ⚔️' : 'Soal Selanjutnya ➡️'), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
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