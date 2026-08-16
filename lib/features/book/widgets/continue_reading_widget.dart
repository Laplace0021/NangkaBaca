import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../models/book_model.dart';
import '../screens/pdf_viewer_screen.dart';

class ContinueReadingWidget extends StatelessWidget {
  final String? uid;
  final FirebaseFirestore firestore;

  const ContinueReadingWidget({
    super.key,
    required this.uid,
    required this.firestore,
  });

  @override
  Widget build(BuildContext context) {
    if (uid == null || uid!.isEmpty) return const SizedBox.shrink();

    return StreamBuilder<QuerySnapshot>(
      stream: firestore
          .collection('users')
          .doc(uid)
          .collection('readingHistory')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError || !snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const SizedBox.shrink();
        }

        // 🛡️ 1. Filter ketat: Cek tipe boolean maupun string "true", dan buang data dummy yang judulnya kosong
        final unfinishedDocs = snapshot.data!.docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>?;
          if (data == null) return false;

          // Cek isFinished (dukung boolean & string)
          final dynamic isFinishedVal = data['isFinished'] ?? data['isCompleted'];
          final bool isFinished = isFinishedVal == true || isFinishedVal.toString().toLowerCase() == 'true';

          // Buang jika sudah selesai
          if (isFinished) return false;

          // Buang jika data rusak/dummy tanpa ID atau tanpa Judul
          final String title = (data['title'] ?? '').toString().trim();
          if (title.isEmpty || title == 'Tanpa Judul') return false;

          return true;
        }).toList();

        // Jika tidak ada buku yang sedang dibaca, langsung hilangkan widget
        if (unfinishedDocs.isEmpty) return const SizedBox.shrink();

        // ⏱️ 2. Urutkan berdasarkan waktu baca terakhir
        unfinishedDocs.sort((a, b) {
          final aData = a.data() as Map<String, dynamic>;
          final bData = b.data() as Map<String, dynamic>;
          final Timestamp? aTime = (aData['lastReadAt'] ?? aData['updatedAt']) as Timestamp?;
          final Timestamp? bTime = (bData['lastReadAt'] ?? bData['updatedAt']) as Timestamp?;
          if (aTime == null && bTime == null) return 0;
          if (aTime == null) return 1;
          if (bTime == null) return -1;
          return bTime.compareTo(aTime);
        });

        final lastReadDoc = unfinishedDocs.first;
        final lastRead = lastReadDoc.data() as Map<String, dynamic>;

        final String bookId = lastRead['bookId'] ?? lastReadDoc.id;
        final String bookTitle = (lastRead['title'] ?? '').toString();
        final String author = (lastRead['author'] ?? '').toString();
        final String? coverUrl = lastRead['coverUrl'] as String?;
        final String? fileUrl = lastRead['fileUrl'] as String?;
        final String genre = (lastRead['genre'] ?? 'Buku').toString();

        final int currentPage = ((lastRead['currentPage'] ?? lastRead['lastPage'] ?? 0) as num).toInt();
        final int totalPage = ((lastRead['totalPage'] ?? lastRead['totalPages'] ?? 1) as num).toInt();

        final double progress = totalPage > 0 ? (currentPage / totalPage).clamp(0.0, 1.0) : 0.0;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Lanjut Membaca',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E272E),
                ),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: () {
                  final book = Book(
                    id: bookId,
                    title: bookTitle,
                    author: author,
                    ageGroup: (lastRead['ageGroup'] ?? 'Umum').toString(),
                    coverUrl: coverUrl,
                    fileUrl: fileUrl,
                    genre: genre,
                    totalPages: totalPage,
                  );

                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => PdfViewerScreen(
                        book: book,
                        initialPage: currentPage > 0 ? currentPage - 1 : 0,
                      ),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF9BB5),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      // Cover Buku
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: 70,
                          height: 85,
                          color: Colors.white,
                          child: coverUrl != null && coverUrl.trim().isNotEmpty
                              ? Image.network(
                                  coverUrl.trim(),
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const Icon(Icons.book, color: Colors.grey),
                                )
                              : const Icon(Icons.book, color: Colors.grey),
                        ),
                      ),
                      const SizedBox(width: 16),

                      // Detail Buku & Progress Bar
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              bookTitle,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                height: 1.2,
                                color: Color(0xFF1E272E),
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Halaman $currentPage / $totalPage',
                              style: TextStyle(
                                fontSize: 12,
                                color: const Color.fromARGB(255, 63, 63, 63),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                            children: [
                              Expanded(
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: Colors.white, // ⚪ Warna stroke / garis tepi putih
                                      width: 1.5,          // Ketebalan stroke
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8), // Sesuaikan sedikit agar pas di dalam border
                                    child: LinearProgressIndicator(
                                      value: progress,
                                      minHeight: 6,
                                      backgroundColor: Colors.transparent, // Transparan agar warna background mengikuti container/luar
                                      valueColor: const AlwaysStoppedAnimation<Color>(
                                        Colors.white, // Bagian progress yang terisi berwarna putih
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                '${(progress * 100).toInt()}%',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}