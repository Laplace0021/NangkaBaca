  import 'package:cloud_firestore/cloud_firestore.dart';

  class Book {
    final String id;
    final String title;
    final String author;
    final String ageGroup;
    final String genre;
    final String? coverUrl;
    final String? fileUrl;
    final int totalPages;

    Book({
      required this.id,
      required this.title,
      required this.author,
      required this.ageGroup,
      required this.genre,
      this.coverUrl,
      this.fileUrl,
      required this.totalPages,
    });

  factory Book.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    String? parseUrl(dynamic val) {
      if (val == null) return null;
      final str = val.toString().trim();
      // Pastikan URL diawali http:// atau https://
      if (str.startsWith('http://') || str.startsWith('https://')) {
        return str;
      }
      return null; // Kembalikan null jika URL tidak valid / kosong
    }

    return Book(
      id: doc.id,
      title: data['title'] as String? ?? 'Tanpa Judul',
      author: data['author'] as String? ?? '',
      ageGroup: data['ageGroup'] as String? ?? 'Umum',
      genre: data['category'] as String? ?? 'Umum',
      coverUrl: parseUrl(data['coverUrl'] ?? data['CoverUrl']),
      fileUrl: parseUrl(data['fileUrl']),
      totalPages: (data['totalPages'] as num?)?.toInt() ?? 0,
    );
  }
  }