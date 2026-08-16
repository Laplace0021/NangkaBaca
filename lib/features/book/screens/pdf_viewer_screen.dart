import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../models/book_model.dart';
import '../../arena/screens/quiz_screen.dart';
import '../../../core/services/smart_book_cache_manager.dart';

class PdfViewerScreen extends StatefulWidget {
  final Book book;
  final int initialPage;

  const PdfViewerScreen({
    super.key,
    required this.book,
    this.initialPage = 0,
  });

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final User? _currentUser = FirebaseAuth.instance.currentUser;

  String? _localPath;
  bool _isLoading = true;
  String _errorMessage = '';
  int _totalPages = 0;
  late int _currentPage;
  bool _isLandscape = false;
  bool _isFullscreen = false;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage;
    _applyNormalSystemUI();
    _loadPdf();
  }

  @override
  void dispose() {
    _saveReadingCheckpoint();
    _applyNormalSystemUI();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    super.dispose();
  }

  /// 💾 Simpan Checkpoint ke Firestore readingHistory
  Future<void> _saveReadingCheckpoint() async {
    final user = _currentUser;
    if (user == null) return;

    try {
      final actualTotal = _totalPages > 0 ? _totalPages : widget.book.totalPages;
      
      final docRef = _firestore
          .collection('users')
          .doc(user.uid)
          .collection('readingHistory')
          .doc(widget.book.id);

      final doc = await docRef.get(const GetOptions(source: Source.serverAndCache));
      final bool alreadyFinished = doc.exists && (doc.data()?['isFinished'] == true);

      await docRef.set({
        'bookId': widget.book.id,
        'title': widget.book.title,
        'author': widget.book.author,
        'coverUrl': widget.book.coverUrl,
        'fileUrl': widget.book.fileUrl,
        'genre': widget.book.genre,
        'ageGroup': widget.book.ageGroup,
        'currentPage': _currentPage + 1,
        'totalPage': actualTotal > 0 ? actualTotal : 1,
        'isFinished': alreadyFinished,
        'lastReadAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[PdfViewer] Gagal simpan checkpoint: $e');
    }
  }

  void _applyNormalSystemUI() {
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );
  }

  void _toggleOrientation() {
    setState(() {
      _isLandscape = !_isLandscape;
      if (_isLandscape) {
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
      } else {
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
        ]);
      }
    });
  }

  void _toggleFullscreen() {
    setState(() {
      _isFullscreen = !_isFullscreen;
      if (_isFullscreen) {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      } else {
        _applyNormalSystemUI();
      }
    });
  }

  String _sanitizeUrl(String url) {
    String clean = url.trim();
    final markdownMatch = RegExp(r'\((https?:\/\/[^\)]+)\)').firstMatch(clean);
    if (markdownMatch != null) clean = markdownMatch.group(1) ?? clean;
    return clean
        .replaceAll('[', '')
        .replaceAll(']', '')
        .replaceAll('(', '')
        .replaceAll(')', '')
        .replaceAll('"', '')
        .replaceAll("'", "")
        .trim();
  }

Future<void> _loadPdf() async {
  final pdfUrl = _sanitizeUrl(
    widget.book.fileUrl ?? '',
  );

  if (pdfUrl.isEmpty) {
    if (!mounted) return;

    setState(() {
      _errorMessage = 'File PDF belum tersedia.';
      _isLoading = false;
    });

    return;
  }

  try {
    // ==========================================================
    // 1. CEK PDF YANG SUDAH ADA DI HP
    // ==========================================================

    final cachedFile =
        await SmartBookCacheManager.getCachedPdf(
      widget.book.id,
    );

    if (cachedFile != null &&
        await cachedFile.exists()) {
      if (!mounted) return;

      setState(() {
        _localPath = cachedFile.path;
        _isLoading = false;
      });

      debugPrint(
        '[PdfViewer] Membuka PDF lokal: ${cachedFile.path}',
      );

      return;
    }

    // ==========================================================
    // 2. BELUM ADA CACHE
    //
    // DOWNLOAD TERLEBIH DAHULU
    // ==========================================================

    if (!mounted) return;

    setState(() {
      _errorMessage = '';
    });

    debugPrint(
      '[PdfViewer] PDF belum cached. Mengunduh...',
    );

    final downloadedFile =
        await SmartBookCacheManager.downloadBook(
      widget.book.id,
      pdfUrl,
      (progress) {
        debugPrint(
          '[PdfViewer] Download: ${(progress * 100).toInt()}%',
        );
      },
    );

    // ==========================================================
    // 3. HASIL DOWNLOAD
    // ==========================================================

    if (downloadedFile != null &&
        await downloadedFile.exists()) {
      if (!mounted) return;

      setState(() {
        _localPath = downloadedFile.path;
        _isLoading = false;
      });

      debugPrint(
        '[PdfViewer] PDF berhasil diunduh: '
        '${downloadedFile.path}',
      );

      return;
    }

    // ==========================================================
    // 4. GAGAL DOWNLOAD
    // ==========================================================

    if (!mounted) return;

    setState(() {
      _errorMessage =
          'Buku belum tersedia offline dan gagal diunduh. '
          'Periksa koneksi internet.';
      _isLoading = false;
    });
  } catch (e) {
    debugPrint(
      '[PdfViewer] Error membuka PDF: $e',
    );

    if (!mounted) return;

    setState(() {
      _errorMessage =
          'Gagal membuka buku. '
          'Pastikan koneksi internet tersedia '
          'atau download buku terlebih dahulu.';
      _isLoading = false;
    });
  }
}
  @override
  Widget build(BuildContext context) {
    final progressRatio = _totalPages > 0 ? (_currentPage + 1) / _totalPages : 0.0;
    final progressPercent = (progressRatio * 100).toInt();
    // 🚩 Cek apakah pembaca sudah sampai di halaman terakhir
    final bool isEndPage = _totalPages > 0 && (_currentPage >= _totalPages - 1);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: _isFullscreen
            ? null
            : AppBar(
                backgroundColor: Colors.white,
                elevation: 0,
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back, color: Color(0xFF1E272E)),
                  onPressed: () => Navigator.pop(context),
                ),
                title: Text(
                  '${widget.book.title} — Bab 1',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E272E),
                  ),
                ),
                centerTitle: true,
                actions: [
                  IconButton(
                    tooltip: _isLandscape ? 'Mode Potret' : 'Mode Lanskap',
                    icon: Icon(
                      _isLandscape ? Icons.screen_lock_portrait_rounded : Icons.screen_lock_landscape_rounded,
                      color: const Color(0xFF1E272E),
                    ),
                    onPressed: _toggleOrientation,
                  ),
                  IconButton(
                    tooltip: 'Mode Layar Penuh',
                    icon: const Icon(Icons.fullscreen_rounded, color: Color(0xFF1E272E)),
                    onPressed: _toggleFullscreen,
                  ),
                ],
              ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator(color: Color(0xFF44ACFF)))
            : _errorMessage.isNotEmpty
                ? Center(child: Text(_errorMessage))
                : Stack(
                    children: [
                      Column(
                        children: [
                          Expanded(
                            child: PDFView(
                              filePath: _localPath,
                              defaultPage: _currentPage,
                              enableSwipe: true,
                              swipeHorizontal: true,
                              autoSpacing: true,
                              pageFling: true,
                              fitPolicy: FitPolicy.BOTH,
                              onRender: (pages) => setState(() => _totalPages = pages ?? 0),
                              onPageChanged: (page, _) {
                                if (page != null) {
                                  setState(() => _currentPage = page);
                                  _saveReadingCheckpoint();
                                }
                              },
                            ),
                          ),

                          // Status Progress Bacaan Bagian Bawah
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Halaman ${_currentPage + 1} dari $_totalPages',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF64748B),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Row(
                                  children: [
                                    SizedBox(
                                      width: 80,
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(4),
                                        child: LinearProgressIndicator(
                                          value: progressRatio.clamp(0.0, 1.0),
                                          minHeight: 6,
                                          backgroundColor: const Color(0xFFFFF0F5),
                                          valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFF7A9A)),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '$progressPercent%',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1E272E),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          // 🔘 Tombol Aksi Bawah Dinamis (Kuis vs Keluar Dulu)
                          SafeArea(
                            child: Padding(
                              padding: const EdgeInsets.only(left: 24, right: 24, bottom: 16),
                              child: SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: isEndPage
                                    // 🎯 HALAMAN TERAKHIR: Buka Kuis
                                    ? ElevatedButton(
                                        onPressed: () {
                                          _saveReadingCheckpoint();
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) => QuizScreen(book: widget.book),
                                            ),
                                          );
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: const Color(0xFF44ACFF),
                                          foregroundColor: Colors.white,
                                          elevation: 0,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                        ),
                                        child: const Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(Icons.emoji_events_rounded, size: 20, color: Colors.white),
                                            SizedBox(width: 8),
                                            Text(
                                              'Selesai Bab & Mulai Kuis',
                                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                            ),
                                          ],
                                        ),
                                      )
                                    // 🚪 BELUM TERAKHIR: Keluar Dulu & Simpan
                                    : OutlinedButton(
                                        onPressed: () async {
                                          await _saveReadingCheckpoint();
                                          if (context.mounted) {
                                            Navigator.pop(context);
                                          }
                                        },
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: const Color(0xFF64748B),
                                          side: const BorderSide(color: Color(0xFFCBD5E1)),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                        ),
                                        child: const Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(Icons.bookmark_outline_rounded, size: 18, color: Color(0xFF64748B)),
                                            SizedBox(width: 8),
                                            Text(
                                              'Keluar Dulu (Simpan Bacaan)',
                                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                                            ),
                                          ],
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_isFullscreen)
                        Positioned(
                          top: 16,
                          right: 16,
                          child: SafeArea(
                            child: CircleAvatar(
                              backgroundColor: Colors.black.withOpacity(0.5),
                              child: IconButton(
                                icon: const Icon(Icons.fullscreen_exit_rounded, color: Colors.white),
                                onPressed: _toggleFullscreen,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
      ),
    );
  }
}