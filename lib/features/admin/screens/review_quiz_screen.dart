import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/services/ai_service.dart';
import '../../../models/quiz_model.dart';

class ReviewQuizScreen extends StatefulWidget {
  final String bookId;
  final String bookTitle;
  final String bookSynopsis;
  final String targetAgeGroup;

  const ReviewQuizScreen({
    Key? key,
    required this.bookId,
    required this.bookTitle,
    required this.bookSynopsis,
    this.targetAgeGroup = '6-8 Tahun',
  }) : super(key: key);

  @override
  State<ReviewQuizScreen> createState() => _ReviewQuizScreenState();
}

class _ReviewQuizScreenState extends State<ReviewQuizScreen> {
  // Disarankan membaca key dari environment / secure config
final AIService _aiService = AIService(
  apiKey: const String.fromEnvironment('GEMINI_API_KEY'),
);
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _isLoading = false;
  List<QuestionModel> _questions = [];

  // 1. Fungsi Panggil AI Gemini
  Future<void> _generateQuizWithAI() async {
    setState(() => _isLoading = true);
    try {
      final generatedQuestions = await _aiService.generateQuizFromSynopsis(
        bookTitle: widget.bookTitle,
        synopsis: widget.bookSynopsis,
        targetAgeGroup: widget.targetAgeGroup,
      );

      setState(() {
        _questions = generatedQuestions;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kuis berhasil dibuat oleh AI! Silakan tinjau.'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal membuat kuis: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // 2. Simpan Soal ke Sub-koleksi Firestore: books/{bookId}/quizQuestions
  Future<void> _saveAndPublishQuiz() async {
    if (_questions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada soal untuk disimpan.')),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final collectionRef = _firestore
          .collection('books')
          .doc(widget.bookId)
          .collection('quizQuestions');

      // Hapus kuis lama sebelum menimpa
      final oldDocs = await collectionRef.get();
      final batch = _firestore.batch();

      for (var doc in oldDocs.docs) {
        batch.delete(doc.reference);
      }

      // Tambahkan soal kuis baru
      for (var i = 0; i < _questions.length; i++) {
        final newDoc = collectionRef.doc();
        final q = _questions[i];

        batch.set(newDoc, {
          'question': q.question,
          'options': q.options,
          'correctAnswerIndex': q.correctAnswerIndex,
          'status': 'published',
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      // Eksekusi Batch commit
      await batch.commit();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kuis berhasil dipublikasikan ke Firestore!'),
            backgroundColor: Color(0xFF10B981),
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          'Tinjau Kuis: ${widget.bookTitle}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF44ACFF),
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Color(0xFF44ACFF)),
                  SizedBox(height: 16),
                  Text('Memproses kuis... Mohon tunggu.'),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Tombol trigger AI
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: const Color(0xFF6C5CE7),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    onPressed: _generateQuizWithAI,
                    icon: const Icon(Icons.auto_awesome, color: Colors.white),
                    label: Text(
                      _questions.isEmpty
                          ? 'Buat Kuis Otomatis (AI)'
                          : 'Generate Ulang dengan AI',
                      style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Daftar Soal yang bisa diedit Admin
                  if (_questions.isNotEmpty) ...[
                    const Text(
                      'Hasil Kuis AI (Silakan Edit Jika Perlu):',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E272E)),
                    ),
                    const SizedBox(height: 12),
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _questions.length,
                      itemBuilder: (context, qIndex) {
                        final item = _questions[qIndex];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 16),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(color: Color(0xFFE2E8F0)),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Soal ${qIndex + 1}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF6C5CE7),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextFormField(
                                  initialValue: item.question,
                                  decoration: const InputDecoration(
                                    labelText: 'Pertanyaan',
                                    border: OutlineInputBorder(),
                                  ),
                                  maxLines: 2,
                                  onChanged: (val) {
                                    _questions[qIndex] = QuestionModel(
                                      question: val,
                                      options: item.options,
                                      correctAnswerIndex: item.correctAnswerIndex,
                                    );
                                  },
                                ),
                                const SizedBox(height: 14),
                                const Text(
                                  'Pilihan Jawaban (Pilih Radio untuk Kunci Jawaban):',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                ...List.generate(item.options.length, (optIndex) {
                                  return RadioListTile<int>(
                                    value: optIndex,
                                    groupValue: item.correctAnswerIndex,
                                    contentPadding: EdgeInsets.zero,
                                    activeColor: const Color(0xFF10B981),
                                    title: TextFormField(
                                      initialValue: item.options[optIndex],
                                      decoration: InputDecoration(
                                        labelText: 'Opsi ${String.fromCharCode(65 + optIndex)}',
                                        isDense: true,
                                      ),
                                      onChanged: (val) {
                                        final newOptions = List<String>.from(item.options);
                                        newOptions[optIndex] = val;
                                        _questions[qIndex] = QuestionModel(
                                          question: item.question,
                                          options: newOptions,
                                          correctAnswerIndex: item.correctAnswerIndex,
                                        );
                                      },
                                    ),
                                    onChanged: (val) {
                                      if (val != null) {
                                        setState(() {
                                          _questions[qIndex] = QuestionModel(
                                            question: item.question,
                                            options: item.options,
                                            correctAnswerIndex: val,
                                          );
                                        });
                                      }
                                    },
                                  );
                                }),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    SafeArea(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        onPressed: _saveAndPublishQuiz,
                        child: const Text(
                          'Simpan & Publikasikan Kuis',
                          style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}