import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'admin_quiz_questions_screen.dart'; // Sesuaikan path jika berbeda

class AdminManageQuizzesScreen extends StatelessWidget {
  const AdminManageQuizzesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Color(0xFF1E293B)),
        title: const Text(
          'Kelola Kuis',
          style: TextStyle(
            color: Color(0xFF1E293B),
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
      ),

      // ============================================================
      // DAFTAR BUKU -> pilih salah satu untuk kelola kuisnya
      // ============================================================

      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('books')
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Gagal mengambil data buku.\n\n'
                  '${snapshot.error}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
            );
          }

          final docs = snapshot.data?.docs ?? [];

          if (docs.isEmpty) {
            return const Center(
              child: Text(
                'Belum ada buku terdaftar.\n'
                'Tambahkan buku terlebih dahulu di menu Kelola Buku.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF64748B),
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final bookId = docs[index].id;
              final title = data['title'] ?? 'Tanpa Judul';
              final author = data['author'] ?? '-';
              final cover = data['coverUrl'] ?? '';

              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFE2E8F0),
                  ),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),

                  // ==================================================
                  // COVER
                  // ==================================================

                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: cover.toString().isNotEmpty
                        ? Image.network(
                            cover,
                            width: 40,
                            height: 55,
                            fit: BoxFit.cover,
                            cacheWidth: 120,
                            filterQuality: FilterQuality.low,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                width: 40,
                                height: 55,
                                color: Colors.red[50],
                                child: const Icon(
                                  Icons.broken_image_rounded,
                                  size: 20,
                                  color: Colors.red,
                                ),
                              );
                            },
                          )
                        : Container(
                            width: 40,
                            height: 55,
                            color: Colors.red[50],
                            child: const Icon(
                              Icons.book,
                              size: 20,
                              color: Colors.red,
                            ),
                          ),
                  ),

                  // ==================================================
                  // TITLE + AUTHOR
                  // ==================================================

                  title: Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      author,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),

                  trailing: const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: Color(0xFF94A3B8),
                  ),

                  // ==================================================
                  // BUKA REVIEW SOAL KUIS UNTUK BUKU INI
                  // ==================================================

                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AdminQuizQuestionsScreen(
                          bookId: bookId,
                          bookTitle: title,
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}