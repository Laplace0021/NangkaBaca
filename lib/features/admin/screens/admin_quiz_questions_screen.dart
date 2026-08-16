import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:http/http.dart' as http;
import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../../../core/services/ai_service.dart'; // Sesuaikan path jika berbeda

class AdminQuizQuestionsScreen extends StatefulWidget {
  final String bookId;
  final String bookTitle;
  const AdminQuizQuestionsScreen({
    super.key,
    required this.bookId,
    required this.bookTitle,
  });

  @override
  State<AdminQuizQuestionsScreen> createState() =>
      _AdminQuizQuestionsScreenState();
}

class _AdminQuizQuestionsScreenState extends State<AdminQuizQuestionsScreen> {
  // Batas jumlah karakter teks PDF yang dikirim ke AI, agar prompt tidak
  // terlalu besar (biaya & limit token). ~15000 karakter cukup untuk
  // menangkap keseluruhan cerita buku anak yang umumnya pendek.
  static const int _maxPdfCharsForPrompt = 15000;

  /// Mengunduh PDF dari [pdfUrl] lalu mengekstrak teksnya.
  /// Melempar Exception dengan pesan yang jelas jika PDF gagal diunduh
  /// atau tidak memiliki teks yang bisa diekstrak (mis. PDF hasil scan).
  Future<String> _extractPdfText(String pdfUrl) async {
    final response = await http.get(Uri.parse(pdfUrl));

    if (response.statusCode != 200) {
      throw Exception(
        'Gagal mengunduh file PDF (status ${response.statusCode}).',
      );
    }

    final PdfDocument document = PdfDocument(inputBytes: response.bodyBytes);

    try {
      final String text = PdfTextExtractor(document).extractText();

      if (text.trim().isEmpty) {
        throw Exception(
          'PDF tidak memiliki teks yang bisa diekstrak. '
          'Kemungkinan PDF ini berupa hasil scan/gambar, bukan teks asli.',
        );
      }

      return text.length > _maxPdfCharsForPrompt
          ? text.substring(0, _maxPdfCharsForPrompt)
          : text;
    } finally {
      document.dispose();
    }
  }

  // ==================================================================
  // AI GENERATE
  // ==================================================================

  Future<void> _generateQuizWithAI() async {
    final aiService = AIService(
      apiKey: const String.fromEnvironment('GEMINI_API_KEY'),
    );

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      // 1. Ambil data buku asli dari Firestore untuk mendapatkan fileUrl PDF-nya
      final bookDoc = await FirebaseFirestore.instance
          .collection('books')
          .doc(widget.bookId)
          .get();

      if (!bookDoc.exists) {
        throw Exception('Data buku tidak ditemukan di database.');
      }

      final bookData = bookDoc.data() as Map<String, dynamic>;
      final String? fileUrl = bookData['fileUrl'];

      if (fileUrl == null || fileUrl.isEmpty) {
        throw Exception('Buku ini belum memiliki file PDF.');
      }

      // 2. Unduh & ekstrak teks asli dari PDF buku (bukan dari deskripsi manual)
      final String pdfText = await _extractPdfText(fileUrl);

      // 3. Generate kuis menggunakan AI berdasarkan isi PDF asli
      final questions = await aiService.generateQuizFromSynopsis(
        bookTitle: widget.bookTitle,
        synopsis: pdfText,
        targetAgeGroup: 'Anak Sekolah Dasar',
      );

      // 4. Simpan hasil ke subkoleksi quizQuestions (status draft untuk direview admin)
      final batch = FirebaseFirestore.instance.batch();
      final questionsRef = FirebaseFirestore.instance
          .collection('books')
          .doc(widget.bookId)
          .collection('quizQuestions');

      for (var q in questions) {
        final docRef = questionsRef.doc();
        batch.set(docRef, {
          'question': q.question,
          'options': q.options,
          'correctAnswerIndex': q.correctAnswerIndex,
          'isPublished': false, // Status Draft untuk direview admin
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();

      if (mounted) {
        Navigator.pop(context); // Tutup loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Berhasil men-generate soal kuis dari AI!')),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // Tutup loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal generate kuis: $e')),
        );
      }
    }
  }

  // ==================================================================
  // PUBLISH / UNPUBLISH
  // ==================================================================

  Future<void> _setPublished(String docId, bool value) async {
    await FirebaseFirestore.instance
        .collection('books')
        .doc(widget.bookId)
        .collection('quizQuestions')
        .doc(docId)
        .update({'isPublished': value});

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            value ? 'Soal dipublish.' : 'Soal dikembalikan ke draft.',
          ),
        ),
      );
    }
  }

  // ==================================================================
  // ADD / EDIT (soal manual atau hasil AI yang direview)
  // ==================================================================

  void _showQuestionModal({String? docId, Map<String, dynamic>? initial}) {
    final bool isEdit = docId != null;

    final List initialOpts = initial?['options'] ?? [];
    final qCtrl = TextEditingController(text: initial?['question'] ?? '');
    final optA = TextEditingController(
      text: initialOpts.isNotEmpty ? initialOpts[0].toString() : '',
    );
    final optB = TextEditingController(
      text: initialOpts.length > 1 ? initialOpts[1].toString() : '',
    );
    final optC = TextEditingController(
      text: initialOpts.length > 2 ? initialOpts[2].toString() : '',
    );
    final optD = TextEditingController(
      text: initialOpts.length > 3 ? initialOpts[3].toString() : '',
    );
    int correctIdx = initial?['correctAnswerIndex'] ?? 0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setStateModal) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
              left: 20,
              right: 20,
              top: 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEdit ? 'Edit Soal Kuis ✏️' : 'Tambah Soal Kuis 📝',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: qCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Pertanyaan',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: optA,
                    decoration: const InputDecoration(
                      labelText: 'Opsi A',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: optB,
                    decoration: const InputDecoration(
                      labelText: 'Opsi B',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: optC,
                    decoration: const InputDecoration(
                      labelText: 'Opsi C',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: optD,
                    decoration: const InputDecoration(
                      labelText: 'Opsi D',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Text(
                        'Jawaban Benar: ',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 10),
                      DropdownButton<int>(
                        value: correctIdx,
                        items: const [
                          DropdownMenuItem(value: 0, child: Text('Opsi A')),
                          DropdownMenuItem(value: 1, child: Text('Opsi B')),
                          DropdownMenuItem(value: 2, child: Text('Opsi C')),
                          DropdownMenuItem(value: 3, child: Text('Opsi D')),
                        ],
                        onChanged: (val) {
                          if (val != null) setStateModal(() => correctIdx = val);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () async {
                        if (qCtrl.text.isEmpty || optA.text.isEmpty) return;

                        final questionsRef = FirebaseFirestore.instance
                            .collection('books')
                            .doc(widget.bookId)
                            .collection('quizQuestions');

                        final payload = {
                          'question': qCtrl.text.trim(),
                          'options': [
                            optA.text.trim(),
                            optB.text.trim(),
                            optC.text.trim(),
                            optD.text.trim(),
                          ],
                          'correctAnswerIndex': correctIdx,
                        };

                        if (isEdit) {
                          // Edit tidak mengubah status publish saat ini —
                          // publish/unpublish dilakukan lewat aksi terpisah.
                          await questionsRef.doc(docId).update(payload);
                        } else {
                          await questionsRef.add({
                            ...payload,
                            'isPublished': true,
                            'createdAt': FieldValue.serverTimestamp(),
                          });
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: Text(
                        isEdit ? 'Simpan Perubahan' : 'Simpan Soal',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: const IconThemeData(color: Color(0xFF1E272E)),
        title: Text(
          widget.bookTitle,
          style: const TextStyle(
            color: Color(0xFF1E272E),
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('books')
            .doc(widget.bookId)
            .collection('quizQuestions')
            .orderBy('createdAt')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return const Center(
              child: Text('Belum ada soal. Klik Tambah di bawah.'),
            );
          }

          return ListView.separated(
            // Extra bottom padding so the last item(s) can scroll above
            // the two stacked floating buttons (Generate AI + Tambah Soal)
            // instead of being hidden behind them.
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final String q = data['question'] ?? '';
              final List opts = data['options'] ?? [];
              final int correct = data['correctAnswerIndex'] ?? 0;
              final bool isPublished = data['isPublished'] ?? true;
              final docId = docs[index].id;

              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isPublished
                        ? const Color(0xFFE2E8F0)
                        : const Color(0xFFF59E0B),
                    width: isPublished ? 1 : 1.5,
                  ),
                ),
                child: ListTile(
                  title: Text(
                    '${index + 1}. $q',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    'Jawaban benar: '
                    '${opts.isNotEmpty && correct < opts.length ? opts[correct] : '-'}'
                    '${isPublished ? '' : '  •  Draft (belum direview)'}',
                  ),
                  trailing: PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert, color: Color(0xFF64748B)),
                    onSelected: (value) {
                      switch (value) {
                        case 'edit':
                          _showQuestionModal(docId: docId, initial: data);
                          break;
                        case 'publish':
                          _setPublished(docId, true);
                          break;
                        case 'unpublish':
                          _setPublished(docId, false);
                          break;
                        case 'delete':
                          FirebaseFirestore.instance
                              .collection('books')
                              .doc(widget.bookId)
                              .collection('quizQuestions')
                              .doc(docId)
                              .delete();
                          break;
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit_outlined, size: 18),
                            SizedBox(width: 8),
                            Text('Edit'),
                          ],
                        ),
                      ),
                      if (!isPublished)
                        const PopupMenuItem(
                          value: 'publish',
                          child: Row(
                            children: [
                              Icon(Icons.check_circle_outline, size: 18, color: Colors.green),
                              SizedBox(width: 8),
                              Text('Publish'),
                            ],
                          ),
                        )
                      else
                        const PopupMenuItem(
                          value: 'unpublish',
                          child: Row(
                            children: [
                              Icon(Icons.undo_rounded, size: 18, color: Colors.orange),
                              SizedBox(width: 8),
                              Text('Kembalikan ke Draft'),
                            ],
                          ),
                        ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline, size: 18, color: Colors.red),
                            SizedBox(width: 8),
                            Text('Hapus'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.extended(
            heroTag: 'generateAiBtn',
            backgroundColor: const Color(0xFF0369A1),
            onPressed: _generateQuizWithAI,
            icon: const Icon(Icons.auto_awesome, color: Colors.white),
            label: const Text(
              'Generate AI',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 12),
          FloatingActionButton.extended(
            heroTag: 'addManualBtn',
            backgroundColor: const Color(0xFF10B981),
            onPressed: () => _showQuestionModal(),
            icon: const Icon(Icons.add, color: Colors.white),
            label: const Text(
              'Tambah Soal',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}