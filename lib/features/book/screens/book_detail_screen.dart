import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../models/book_model.dart';
import 'pdf_viewer_screen.dart';
import '../../../core/services/smart_book_cache_manager.dart';

class BookDetailScreen extends StatefulWidget {
  final Book book;

  const BookDetailScreen({
    super.key,
    required this.book,
  });

  @override
  State<BookDetailScreen> createState() =>
      _BookDetailScreenState();
}

class _BookDetailScreenState extends State<BookDetailScreen> {
  // ============================================================
  // DOWNLOAD STATE
  // ============================================================

  bool _isDownloading = false;
  double _downloadProgress = 0.0;
  bool _isCached = false;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();
    _checkCache();
  }

  // ============================================================
  // CHECK WHETHER BOOK IS ALREADY DOWNLOADED
  // ============================================================

  Future<void> _checkCache() async {
    final cached =
        await SmartBookCacheManager.isBookCached(
      widget.book.id,
    );

    if (!mounted) return;

    setState(() {
      _isCached = cached;
    });
  }

  // ============================================================
  // DOWNLOAD BOOK FOR OFFLINE
  // ============================================================

  Future<void> _downloadOffline() async {
    final pdfUrl =
        widget.book.fileUrl?.trim() ?? '';

    if (pdfUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'File PDF belum tersedia.',
          ),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (_isCached || _isDownloading) {
      return;
    }

    setState(() {
      _isDownloading = true;
      _downloadProgress = 0.0;
    });

    final file =
        await SmartBookCacheManager.downloadBook(
      widget.book.id,
      pdfUrl,
      (progress) {
        if (!mounted) return;

        setState(() {
          _downloadProgress = progress;
        });
      },
    );

    if (!mounted) return;

    setState(() {
      _isDownloading = false;
    });

    if (file != null && await file.exists()) {
      setState(() {
        _isCached = true;
        _downloadProgress = 1.0;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '📥 Buku berhasil disimpan untuk dibaca offline.',
          ),
          backgroundColor: Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      setState(() {
        _downloadProgress = 0.0;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Gagal mengunduh buku. Periksa koneksi internet.',
          ),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // ============================================================
  // SAVE BOOK TO READING HISTORY / BOOKSHELF
  // ============================================================

  Future<void> _saveToBookshelf(
    BuildContext context,
  ) async {
    final user =
        FirebaseAuth.instance.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Silakan login terlebih dahulu',
          ),
        ),
      );
      return;
    }

    try {
      final docRef = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('readingHistory')
          .doc(widget.book.id);

      final doc = await docRef.get(
        const GetOptions(
          source: Source.serverAndCache,
        ),
      );

      final bool alreadyFinished =
          doc.exists &&
              (doc.data()?['isFinished'] == true);

      final int existingPage =
          doc.exists
              ? ((doc.data()?['currentPage'] ?? 1)
                  as num)
                  .toInt()
              : 1;

      await docRef.set(
        {
          'bookId': widget.book.id,
          'title': widget.book.title,
          'author': widget.book.author,
          'coverUrl': widget.book.coverUrl,
          'fileUrl': widget.book.fileUrl,
          'genre': widget.book.genre,
          'ageGroup': widget.book.ageGroup,
          'currentPage': existingPage,
          'totalPage':
              widget.book.totalPages > 0
                  ? widget.book.totalPages
                  : 1,
          'isFinished': alreadyFinished,
          'lastReadAt':
              FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Buku berhasil disimpan ke Rak Buku! 📚',
            ),
            backgroundColor: Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Gagal menyimpan: $e',
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,

        // ======================================================
        // APP BAR
        // ======================================================

        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back,
              color: Color(0xFF1E272E),
            ),
            onPressed: () =>
                Navigator.pop(context),
          ),
          title: const Text(
            'Detail Buku',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E272E),
            ),
          ),
          centerTitle: false,
        ),

        // ======================================================
        // BODY
        // ======================================================

        body: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 24,
          ),
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),

              // ==================================================
              // COVER + BOOK INFORMATION
              // ==================================================

              Row(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius:
                        BorderRadius.circular(10),
                    child: Container(
                      width: 100,
                      height: 135,
                      color: const Color(0xFFF1F5F9),
                      child:
                          widget.book.coverUrl != null &&
                                  widget.book.coverUrl!
                                      .isNotEmpty
                              ? Image.network(
                                  widget.book.coverUrl!
                                      .trim(),
                                  fit: BoxFit.cover,
                                  errorBuilder:
                                      (_, __, ___) =>
                                          const Icon(
                                    Icons.menu_book,
                                    size: 40,
                                    color: Colors.grey,
                                  ),
                                )
                              : const Icon(
                                  Icons.menu_book,
                                  size: 40,
                                  color: Colors.grey,
                                ),
                    ),
                  ),

                  const SizedBox(width: 16),

                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        // ----------------------------------------
                        // GENRE
                        // ----------------------------------------

                        Container(
                          padding:
                              const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration:
                              BoxDecoration(
                            color:
                                const Color(0xFFFFD6E0),
                            borderRadius:
                                BorderRadius.circular(6),
                          ),
                          child: Text(
                            widget.book.genre.isNotEmpty
                                ? widget.book.genre
                                : 'Fabel Nusantara',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight:
                                  FontWeight.bold,
                              color:
                                  Color(0xFFD81B60),
                            ),
                          ),
                        ),

                        const SizedBox(height: 8),

                        // ----------------------------------------
                        // TITLE
                        // ----------------------------------------

                        Text(
                          widget.book.title,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight:
                                FontWeight.bold,
                            color:
                                Color(0xFF1E272E),
                          ),
                        ),

                        const SizedBox(height: 4),

                        // ----------------------------------------
                        // AUTHOR
                        // ----------------------------------------

                        Text(
                          'Karya: ${widget.book.author.isNotEmpty ? widget.book.author : "Kak Slamet"}',
                          style: const TextStyle(
                            fontSize: 13,
                            color:
                                Color(0xFF64748B),
                          ),
                        ),

                        const SizedBox(height: 8),

                        // ----------------------------------------
                        // READING TIME
                        // ----------------------------------------

                        Row(
                          children: [
                            const Icon(
                              Icons.access_time_rounded,
                              size: 14,
                              color:
                                  Color(0xFF64748B),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '± ${widget.book.totalPages > 0 ? widget.book.totalPages * 2 : 15} Menit Baca',
                              style:
                                  const TextStyle(
                                fontSize: 12,
                                color:
                                    Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              const Divider(
                color: Color(0xFFFFF7C2),
                thickness: 2,
              ),

              const SizedBox(height: 16),

              // ==================================================
              // SYNOPSIS
              // ==================================================

              const Text(
                'Sinopsis Buku',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E272E),
                ),
              ),

              const SizedBox(height: 8),

              const Text(
                'Cerita ini menceritakan petualangan si Kancil di zaman teknologi baru. '
                'Ia harus menghadapi para buaya penjaga jembatan yang kini menggunakan komputer tablet. '
                'Bagaimana cara Kancil menyeberangi sungai?',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: Color(0xFF475569),
                ),
              ),

              const Spacer(),

              // ==================================================
              // OFFLINE STATUS
              // ==================================================

              Row(
                children: [
                  Icon(
                    _isCached
                        ? Icons.offline_pin
                        : Icons.cloud_download,
                    color: _isCached
                        ? Colors.green
                        : Colors.grey,
                    size: 18,
                  ),

                  const SizedBox(width: 6),

                  Text(
                    _isCached
                        ? 'Tersedia Offline'
                        : 'Belum Diunduh',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              // ==================================================
              // DOWNLOAD PROGRESS
              // ==================================================

              if (_isDownloading) ...[
                LinearProgressIndicator(
                  value: _downloadProgress > 0
                      ? _downloadProgress
                      : null,
                  minHeight: 4,
                  borderRadius:
                      BorderRadius.circular(10),
                  backgroundColor:
                      const Color(0xFFE2E8F0),
                ),

                const SizedBox(height: 8),

                Text(
                  'Mengunduh '
                  '${(_downloadProgress * 100).toInt()}%',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF64748B),
                  ),
                ),

                const SizedBox(height: 8),
              ],

              // ==================================================
              // MULAI BACA
              // ==================================================

              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                onPressed: () async {
                final isCached =
                    await SmartBookCacheManager.isBookCached(
                  widget.book.id,
                );

                if (!context.mounted) return;

                if (!isCached) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Buku ini belum tersedia untuk dibaca offline. '
                        'Silakan download terlebih dahulu.',
                      ),
                      backgroundColor: Colors.orange,
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                  return;
                }

                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        PdfViewerScreen(book: widget.book),
                  ),
                );
              },
                  style:
                      ElevatedButton.styleFrom(
                    backgroundColor:
                        const Color(0xFF9CD0EE),
                    foregroundColor:
                        const Color(0xFF1E272E),
                    elevation: 0,
                    shape:
                        RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(10),
                      side: const BorderSide(
                        color: Color(0xFF64748B),
                        width: 0.5,
                      ),
                    ),
                  ),
                  child: const Text(
                    'Mulai Baca Sekarang',
                    style: TextStyle(
                      fontWeight:
                          FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // ==================================================
              // DOWNLOAD OFFLINE
              // HANYA MUNCUL JIKA BELUM CACHED
              // ==================================================

              if (!_isCached)
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    onPressed: _isDownloading
                        ? null
                        : _downloadOffline,
                    style:
                        ElevatedButton.styleFrom(
                      backgroundColor:
                          const Color(0xFFF8FAFC),
                      foregroundColor:
                          const Color(0xFF1E272E),
                      disabledBackgroundColor:
                          const Color(0xFFE2E8F0),
                      disabledForegroundColor:
                          const Color(0xFF94A3B8),
                      elevation: 0,
                      shape:
                          RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(10),
                        side: const BorderSide(
                          color: Color(0xFF64748B),
                          width: 0.5,
                        ),
                      ),
                    ),
                    child: _isDownloading
                        ? const Row(
                            mainAxisAlignment:
                                MainAxisAlignment
                                    .center,
                            children: [
                              SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Color(
                                      0xFF1E272E),
                                ),
                              ),
                              SizedBox(width: 10),
                              Text(
                                'Mengunduh...',
                                style:
                                    TextStyle(
                                  fontWeight:
                                      FontWeight
                                          .bold,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          )
                        : const Row(
                            mainAxisAlignment:
                                MainAxisAlignment
                                    .center,
                            children: [
                              Icon(
                                Icons
                                    .download_rounded,
                                size: 20,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Download Offline',
                                style:
                                    TextStyle(
                                  fontWeight:
                                      FontWeight
                                          .bold,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),

              const SizedBox(height: 10),

              // ==================================================
              // SAVE TO BOOKSHELF
              // ==================================================

              SafeArea(
                child: Padding(
                  padding:
                      const EdgeInsets.only(
                    bottom: 12,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      onPressed: () =>
                          _saveToBookshelf(
                        context,
                      ),
                      style:
                          ElevatedButton.styleFrom(
                        backgroundColor:
                            const Color(0xFF9CD0EE),
                        foregroundColor:
                            const Color(0xFF1E272E),
                        elevation: 0,
                        shape:
                            RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(
                                  10),
                          side: const BorderSide(
                            color:
                                Color(0xFF64748B),
                            width: 0.5,
                          ),
                        ),
                      ),
                      child: const Text(
                        'Simpan Ke Rak Buku',
                        style: TextStyle(
                          fontWeight:
                              FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}