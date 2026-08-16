import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../models/book_model.dart';
import '../../../../models/quiz_model.dart';
import '../../../../core/services/exp_service.dart'; // sesuaikan path sesuai lokasi file exp_service.dart di project-mu
import 'reward_screen.dart';

class QuizScreen extends StatefulWidget {
  final Book book;
  const QuizScreen({super.key, required this.book});

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final User? _currentUser = FirebaseAuth.instance.currentUser;

  static const int expPerCorrectAnswer = 20;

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
    // 🔍 Query langsung ke subkoleksi: books/{bookId}/quizQuestions
    final snapshot = await _firestore
        .collection('books')
        .doc(widget.book.id)
        .collection('quizQuestions')
        .get(const GetOptions(source: Source.serverAndCache))
        .timeout(
          const Duration(seconds: 4),
          onTimeout: () => throw TimeoutException('Firestore timeout'),
        );

    if (snapshot.docs.isNotEmpty) {
      _questions = snapshot.docs
          .map((doc) => QuestionModel.fromFirestore(doc))
          .toList();
    }
  } catch (e) {
    debugPrint('[QuizScreen] Error/fallback fetch subcollection quiz: $e');
  } finally {
    // Fallback data jika database buku ini belum memiliki dokumen soal
    if (_questions.isEmpty) {
      _questions = [
        QuestionModel(
          id: 'fb_1',
          question: 'Mengapa Buaya penjaga jembatan menolak Kiko si Kancil menyeberang sungai?',
          options: [
            'Karena sungai sedang banjir',
            'Kiko tidak tahu kata sandi digital jembatan',
            'Buaya ingin memakan Kiko',
            'Sungai dijaga oleh anjing herder',
          ],
          correctAnswerIndex: 1,
        ),
      ];
    }
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }
}

  /// 🔘 User selects an option: evaluate and show answers immediately
  void _handleOptionSelected(int index) {
    if (_isAnswerSubmitted) return;

    setState(() {
      _selectedAnswerIndex = index;
      _isAnswerSubmitted = true;
    });

    final isCorrect = index == _questions[_currentIndex].correctAnswerIndex;
    if (isCorrect) {
      _score += 1;
    }
  }

  /// ➡️ User explicitly taps the button to proceed
  void _handleNextQuestion() {
    if (_currentIndex < _questions.length - 1) {
      setState(() {
        _currentIndex++;
        _selectedAnswerIndex = null;
        _isAnswerSubmitted = false;
      });
    } else {
      _finishQuiz();
    }
  }

Future<void> _finishQuiz() async {
    final user = _currentUser;
    if (user == null) return;

    final int earnedExp = _score * expPerCorrectAnswer;

    try {
      final userDocRef = _firestore.collection('users').doc(user.uid);
      final historyDocRef = userDocRef.collection('readingHistory').doc(widget.book.id);
      final quizAttemptRef = userDocRef.collection('quizAttempts').doc(widget.book.id);

      // Cek apakah data attempt sudah ada sebelumnya
      final quizAttemptSnapshot = await quizAttemptRef.get();
      final bool alreadyQuizCompleted = quizAttemptSnapshot.exists;

      // 1. SELALU SIMPAN / PERBARUI QUIZ ATTEMPT DI FIRESTORE
      await quizAttemptRef.set({
        'bookId': widget.book.id,
        'title': widget.book.title,
        'score': _score,
        'total': _questions.length,
        'completedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // 2. TAMBAH STATISTIK KUIS SELESAI (Hanya jika belum pernah)
      if (!alreadyQuizCompleted) {
        await userDocRef.set({
          'quizDone': FieldValue.increment(1),
          'completedBooksCount': FieldValue.increment(1),
        }, SetOptions(merge: true));
      }

      // 3. SIMPAN STATUS BUKU / READING HISTORY
      await historyDocRef.set({
        'bookId': widget.book.id,
        'title': widget.book.title,
        'author': widget.book.author,
        'coverUrl': widget.book.coverUrl,
        'fileUrl': widget.book.fileUrl,
        'genre': widget.book.genre,
        'ageGroup': widget.book.ageGroup,
        'currentPage': widget.book.totalPages > 0 ? widget.book.totalPages : 1,
        'totalPage': widget.book.totalPages > 0 ? widget.book.totalPages : 1,
        'isFinished': true,
        'quizScore': _score,
        'quizTotal': _questions.length,
        'lastReadAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // 4. TAMBAH EXP (Hanya jika mendapatkan exp)
      if (earnedExp > 0) {
        await ExpService.addExp(
          uid: user.uid,
          amount: earnedExp,
          source: ExpSource.quizPassed,
          description: 'Kuis buku "${widget.book.title}" (skor $_score/${_questions.length})',
        );
      }

      debugPrint('[QuizScreen] Quiz berhasil diselesaikan dan disimpan ke Firestore.');
    } catch (e) {
      debugPrint('[QuizScreen] ❌ ERROR saat finish quiz: $e');
    }

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => RewardScreen(
          book: widget.book,
          gainedExp: earnedExp,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFFAF9F6),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.close_rounded, color: Color(0xFF0F172A)),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            'Kuis: ${widget.book.title}',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Color(0xFF0F172A),
            ),
          ),
          centerTitle: true,
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator(color: Color(0xFF44ACFF)))
            : _buildQuizContent(),
      ),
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
          // Header Progress
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'PERTANYAAN ${_currentIndex + 1} DARI ${_questions.length}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF64748B),
                  letterSpacing: 0.5,
                ),
              ),
              Text(
                '${(progress * 100).toInt()}%',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF44ACFF),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 6,
              backgroundColor: const Color(0xFFE2E8F0),
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF44ACFF)),
            ),
          ),
          const SizedBox(height: 20),

          // Question Card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Text(
              question.question,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F172A),
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Options List with Visual Feedback
          Expanded(
            child: ListView.separated(
              itemCount: question.options.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final optionText = question.options[index];
                final isSelected = _selectedAnswerIndex == index;
                final isCorrect = index == question.correctAnswerIndex;

                Color borderColor = const Color(0xFFE2E8F0);
                Color bgColor = Colors.white;
                Color textColor = const Color(0xFF0F172A);
                Color badgeBgColor = const Color(0xFFF1F5F9);
                Color badgeTextColor = const Color(0xFF64748B);
                Widget? checkIcon;

                if (_isAnswerSubmitted) {
                  if (isCorrect) {
                    borderColor = const Color(0xFF10B981);
                    bgColor = const Color(0xFFECFDF5);
                    textColor = const Color(0xFF065F46);
                    badgeBgColor = const Color(0xFF10B981);
                    badgeTextColor = Colors.white;
                    checkIcon = const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981), size: 20);
                  } else if (isSelected && !isCorrect) {
                    borderColor = const Color(0xFFEF4444);
                    bgColor = const Color(0xFFFEF2F2);
                    textColor = const Color(0xFF991B1B);
                    badgeBgColor = const Color(0xFFEF4444);
                    badgeTextColor = Colors.white;
                    checkIcon = const Icon(Icons.cancel_rounded, color: Color(0xFFEF4444), size: 20);
                  }
                }

                return InkWell(
                  onTap: _isAnswerSubmitted ? null : () => _handleOptionSelected(index),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: bgColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: borderColor,
                        width: (_isAnswerSubmitted && (isCorrect || isSelected)) ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: badgeBgColor,
                          ),
                          child: Center(
                            child: Text(
                              String.fromCharCode(65 + index),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: badgeTextColor,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            optionText,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: (_isAnswerSubmitted && isCorrect)
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: textColor,
                            ),
                          ),
                        ),
                        if (checkIcon != null) checkIcon,
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // 🔘 Action Button: "Soal Selanjutnya" / "Lihat Hasil"
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: _isAnswerSubmitted ? _handleNextQuestion : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF44ACFF),
                    disabledBackgroundColor: const Color(0xFFE2E8F0),
                    foregroundColor: Colors.white,
                    disabledForegroundColor: const Color(0xFF94A3B8),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    !_isAnswerSubmitted
                        ? 'Pilih satu jawaban'
                        : (isLastQuestion ? 'Lihat Hasil Kuis 🏆' : 'Soal Selanjutnya ➡️'),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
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