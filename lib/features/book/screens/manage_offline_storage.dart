import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/services/smart_book_cache_manager.dart';

class ManageOfflineStorageScreen extends StatefulWidget {
  const ManageOfflineStorageScreen({super.key});

  @override
  State<ManageOfflineStorageScreen> createState() =>
      _ManageOfflineStorageScreenState();
}

class _ManageOfflineStorageScreenState
    extends State<ManageOfflineStorageScreen> {
  List<File> _cachedFiles = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCachedBooks();
  }

  // ============================================================
  // LOAD CACHED BOOKS
  // ============================================================

  Future<void> _loadCachedBooks() async {
    try {
      final files =
          await SmartBookCacheManager.getCachedBooks();

      if (!mounted) return;

      setState(() {
        _cachedFiles = files;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint(
        'Error loading cached books: $e',
      );

      if (!mounted) return;

      setState(() {
        _cachedFiles = [];
        _isLoading = false;
      });
    }
  }

  // ============================================================
  // DELETE BOOK
  // ============================================================

  Future<void> _deleteBook(File file) async {
    try {
      final fileName =
          file.uri.pathSegments.last;

      final bookId =
          fileName.replaceFirst(
        RegExp(r'\.pdf$'),
        '',
      );
      await SmartBookCacheManager.deleteBook(
        bookId,
      );
      await _loadCachedBooks();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '🗑️ Buku berhasil dihapus dari penyimpanan offline.',
          ),
        ),
      );
    } catch (e) {
      debugPrint(
        'Error deleting cached book: $e',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Gagal menghapus buku.',
          ),
        ),
      );
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,

        iconTheme: const IconThemeData(
          color: Color(0xFF1E293B),
        ),

        title: const Text(
          'Kelola Buku Offline',
          style: TextStyle(
            color: Color(0xFF1E293B),
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : _cachedFiles.isEmpty
              ? const Center(
                  child: Text(
                    'Belum ada buku yang diunduh.',
                    style: TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 13,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _cachedFiles.length,
                  itemBuilder: (context, index) {
                    final file =
                        _cachedFiles[index];
                    final fileName =
                        file.uri.pathSegments.last;
                    final bookName =
                        fileName.replaceFirst(
                      RegExp(r'\.pdf$'),
                      '',
                    );
                    return Card(
                      elevation: 0,

                      color: const Color(
                        0xFFF8FAFC,
                      ),
                      shape:
                          RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(12),
                        side: const BorderSide(
                          color: Color(0xFFE2E8F0),
                        ),
                      ),
                      margin:
                          const EdgeInsets.only(
                        bottom: 12,
                      ),
                      child: ListTile(
                        leading: Container(
                          padding:
                              const EdgeInsets.all(8),
                          decoration:
                              BoxDecoration(
                            color: Colors.red
                                .withOpacity(0.1),

                            borderRadius:
                                BorderRadius.circular(
                              8,
                            ),
                          ),

                          child: const Icon(
                            Icons
                                .picture_as_pdf_rounded,
                            color: Colors.red,
                            size: 24,
                          ),
                        ),
                        title: Text(
                          bookName,
                          style: const TextStyle(
                            fontWeight:
                                FontWeight.bold,
                            fontSize: 14,
                            color:
                                Color(0xFF1E293B),
                          ),
                        ),
                        subtitle:
                            FutureBuilder<int>(
                          future: file.length(),
                          builder:
                              (context, snapshot) {
                            final size =
                                (snapshot.data ??
                                        0) /
                                    (1024 * 1024);
                            return Text(
                              'Ukuran: '
                              '${size.toStringAsFixed(1)} MB',
                              style:
                                  const TextStyle(
                                fontSize: 12,
                                color:
                                    Color(0xFF64748B),
                              ),
                            );
                          },
                        ),
                        trailing:
                            IconButton(
                          icon: const Icon(
                            Icons
                                .delete_outline_rounded,
                            color: Colors.red,
                          ),
                          onPressed: () =>
                              _deleteBook(file),
                          tooltip:
                              'Hapus Unduhan',
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}