import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../book/screens/pdf_viewer_screen.dart';
import '../../../models/book_model.dart';
import '../../../core/services/smart_book_cache_manager.dart';

class BookshelfScreen extends StatefulWidget {
  const BookshelfScreen({super.key});

  @override
  State<BookshelfScreen> createState() => _BookshelfScreenState();
}

class _BookshelfScreenState extends State<BookshelfScreen> {
  int _selectedTab = 0;

  // ============================================================
  // URL VALIDATION
  // ============================================================

  bool _isValidHttpUrl(String? url) {
    if (url == null) return false;

    final cleanUrl = url.trim();

    if (cleanUrl.isEmpty) return false;

    final uri = Uri.tryParse(cleanUrl);

    return uri != null &&
        uri.hasScheme &&
        (uri.scheme == 'http' || uri.scheme == 'https');
  }

  // ============================================================
  // DELETE BOOK FROM BOOKSHELF
  // ============================================================

  void _confirmDelete(
    BuildContext context,
    String docId,
    String title,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),

        title: const Text(
          'Hapus dari Rak?',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),

        content: Text(
          'Apakah kamu ingin menghapus "$title" '
          'dari rak buku kamu?',
        ),

        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
            },
            child: const Text(
              'Batal',
              style: TextStyle(
                color: Color(0xFF64748B),
              ),
            ),
          ),

          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF5252),

              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),

            onPressed: () async {
              Navigator.pop(ctx);

              final user =
                  FirebaseAuth.instance.currentUser;

              if (user == null) return;

              try {
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(user.uid)
                    .collection('readingHistory')
                    .doc(docId)
                    .delete();

                if (!context.mounted) return;

                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Buku berhasil dihapus dari rak.',
                    ),
                    backgroundColor: Color(0xFF10B981),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              } catch (e) {
                if (!context.mounted) return;

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Gagal menghapus buku: $e',
                    ),
                    backgroundColor: Colors.redAccent,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },

            child: const Text(
              'Hapus',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // OPEN BOOK
  // ============================================================

  Future<void> _openBook({
    required BuildContext context,
    required Book book,
    required int currentPage,
  }) async {
    // ----------------------------------------------------------
    // CEK APAKAH PDF SUDAH DIDOWNLOAD
    // ----------------------------------------------------------

    final isCached =
        await SmartBookCacheManager.isBookCached(
      book.id,
    );

    if (!context.mounted) return;

    // ----------------------------------------------------------
    // BELUM DIDOWNLOAD
    // ----------------------------------------------------------

    if (!isCached) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Buku ini belum tersedia untuk dibaca offline. '
            'Silakan download buku terlebih dahulu dari Detail Buku.',
          ),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );

      return;
    }

    // ----------------------------------------------------------
    // BUKA PDF VIEWER
    // ----------------------------------------------------------

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PdfViewerScreen(
          book: book,

          // Firestore menyimpan halaman mulai dari 1.
          // PDFView menggunakan index mulai dari 0.
          initialPage:
              currentPage > 0 ? currentPage - 1 : 0,
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final user =
        FirebaseAuth.instance.currentUser;

    final firestore =
        FirebaseFirestore.instance;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFBCE3F7),
        statusBarIconBrightness: Brightness.dark,
      ),

      child: Scaffold(
        backgroundColor:
            const Color(0xFFBCE3F7),

        body: Column(
          crossAxisAlignment:
              CrossAxisAlignment.start,

          children: [
            // ==================================================
            // HEADER
            // ==================================================

            SafeArea(
              bottom: false,

              child: Container(
                width: double.infinity,

                padding:
                    const EdgeInsets.fromLTRB(
                  20,
                  16,
                  20,
                  16,
                ),

                color:
                    const Color(0xFFBCE3F7),

                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  children: [
                    // ------------------------------------------
                    // TITLE
                    // ------------------------------------------

                    const Text(
                      'Rak Buku Saya',

                      style: TextStyle(
                        fontSize: 22,
                        fontWeight:
                            FontWeight.w800,
                        color:
                            Color(0xFF1E272E),
                      ),
                    ),

                    const SizedBox(height: 14),

                    // ------------------------------------------
                    // TABS
                    // ------------------------------------------

                    if (user == null)
                      const SizedBox.shrink()
                    else
                      StreamBuilder<QuerySnapshot>(
                        stream: firestore
                            .collection('users')
                            .doc(user.uid)
                            .collection('readingHistory')
                            .snapshots(),

                        builder:
                            (context, snapshot) {
                          int unreadCount = 0;
                          int finishedCount = 0;

                          if (snapshot.hasData) {
                            for (final doc
                                in snapshot.data!.docs) {
                              if (doc.id ==
                                  '_placeholder') {
                                continue;
                              }

                              final data =
                                  doc.data()
                                      as Map<String, dynamic>;

                              final bool isFinished =
                                  data['isFinished'] ==
                                          true ||
                                      data['isCompleted'] ==
                                          true;

                              if (isFinished) {
                                finishedCount++;
                              } else {
                                unreadCount++;
                              }
                            }
                          }

                          return Row(
                            children: [
                              // ==================================
                              // SEDANG DIBACA
                              // ==================================

                              Expanded(
                                child:
                                    GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _selectedTab = 0;
                                    });
                                  },

                                  child:
                                      AnimatedContainer(
                                    duration:
                                        const Duration(
                                      milliseconds: 200,
                                    ),

                                    padding:
                                        const EdgeInsets
                                            .symmetric(
                                      vertical: 10,
                                    ),

                                    decoration:
                                        BoxDecoration(
                                      color:
                                          _selectedTab ==
                                                  0
                                              ? const Color(
                                                  0xFFFF9BB5,
                                                )
                                              : const Color(
                                                  0xFFA8D4EF,
                                                ),

                                      borderRadius:
                                          BorderRadius
                                              .circular(
                                        10,
                                      ),
                                    ),

                                    alignment:
                                        Alignment.center,

                                    child: Text(
                                      'Sedang Dibaca '
                                      '($unreadCount)',

                                      style: TextStyle(
                                        fontWeight:
                                            FontWeight
                                                .bold,
                                        fontSize: 13,
                                        color:
                                            _selectedTab ==
                                                    0
                                                ? const Color(
                                                    0xFF1E272E,
                                                  )
                                                : const Color(
                                                    0xFF64748B,
                                                  ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),

                              const SizedBox(width: 12),

                              // ==================================
                              // SELESAI
                              // ==================================

                              Expanded(
                                child:
                                    GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _selectedTab = 1;
                                    });
                                  },

                                  child:
                                      AnimatedContainer(
                                    duration:
                                        const Duration(
                                      milliseconds: 200,
                                    ),

                                    padding:
                                        const EdgeInsets
                                            .symmetric(
                                      vertical: 10,
                                    ),

                                    decoration:
                                        BoxDecoration(
                                      color:
                                          _selectedTab ==
                                                  1
                                              ? const Color(
                                                  0xFFFF9BB5,
                                                )
                                              : const Color(
                                                  0xFFA8D4EF,
                                                ),

                                      borderRadius:
                                          BorderRadius
                                              .circular(
                                        10,
                                      ),
                                    ),

                                    alignment:
                                        Alignment.center,

                                    child: Text(
                                      'Selesai '
                                      '($finishedCount)',

                                      style: TextStyle(
                                        fontWeight:
                                            FontWeight
                                                .bold,
                                        fontSize: 13,
                                        color:
                                            _selectedTab ==
                                                    1
                                                ? const Color(
                                                    0xFF1E272E,
                                                  )
                                                : const Color(
                                                    0xFF64748B,
                                                  ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),

            // ==================================================
            // BOOK LIST
            // ==================================================

            Expanded(
              child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),

                child: Container(
                  width: double.infinity,

                  color: Colors.white,

                  child: user == null
                      ? const Center(
                          child: Text(
                            'Silakan login terlebih dahulu',
                          ),
                        )
                      : StreamBuilder<QuerySnapshot>(
                          stream: firestore
                              .collection('users')
                              .doc(user.uid)
                              .collection('readingHistory')
                              .snapshots(),

                          builder:
                              (context, snapshot) {
                            // ----------------------------------
                            // LOADING
                            // ----------------------------------

                            if (snapshot
                                    .connectionState ==
                                ConnectionState.waiting) {
                              return const Center(
                                child:
                                    CircularProgressIndicator(
                                  color:
                                      Color(0xFF44ACFF),
                                ),
                              );
                            }

                            // ----------------------------------
                            // ERROR
                            // ----------------------------------

                            if (snapshot.hasError) {
                              return Center(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.all(
                                    24,
                                  ),

                                  child: Text(
                                    'Gagal memuat rak buku.\n\n'
                                    '${snapshot.error}',
                                    textAlign:
                                        TextAlign.center,
                                    style:
                                        const TextStyle(
                                      color:
                                          Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                              );
                            }

                            // ----------------------------------
                            // FILTER DOCUMENT
                            // ----------------------------------

                            final allDocs =
                                snapshot.data?.docs
                                        .where((doc) {
                                      // Placeholder
                                      if (doc.id ==
                                          '_placeholder') {
                                        return false;
                                      }

                                      final data =
                                          doc.data()
                                              as Map<
                                                  String,
                                                  dynamic>?;

                                      if (data == null) {
                                        return false;
                                      }

                                      final title =
                                          (data['title'] ??
                                                  '')
                                              .toString()
                                              .trim();

                                      if (title.isEmpty ||
                                          title ==
                                              'Tanpa Judul') {
                                        return false;
                                      }

                                      final bool
                                          isFinished =
                                          data['isFinished'] ==
                                                  true ||
                                              data['isCompleted'] ==
                                                  true;

                                      return _selectedTab ==
                                              0
                                          ? !isFinished
                                          : isFinished;
                                    })
                                        .toList() ??
                                    [];

                            // ----------------------------------
                            // EMPTY STATE
                            // ----------------------------------

                            if (allDocs.isEmpty) {
                              return Center(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.all(
                                    24,
                                  ),

                                  child: Column(
                                    mainAxisAlignment:
                                        MainAxisAlignment
                                            .center,

                                    children: [
                                      Icon(
                                        _selectedTab ==
                                                0
                                            ? Icons
                                                .auto_stories_rounded
                                            : Icons
                                                .emoji_events_rounded,

                                        size: 56,

                                        color:
                                            const Color(
                                          0xFFCBD5E1,
                                        ),
                                      ),

                                      const SizedBox(
                                        height: 12,
                                      ),

                                      Text(
                                        _selectedTab ==
                                                0
                                            ? 'Belum ada buku '
                                                'yang sedang dibaca'
                                            : 'Belum ada buku '
                                                'yang diselesaikan',

                                        textAlign:
                                            TextAlign.center,

                                        style:
                                            const TextStyle(
                                          fontSize: 14,
                                          fontWeight:
                                              FontWeight.w600,
                                          color:
                                              Color(
                                            0xFF64748B,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }

                            // ----------------------------------
                            // LIST
                            // ----------------------------------

                            return ListView.builder(
                              padding:
                                  const EdgeInsets
                                      .symmetric(
                                horizontal: 20,
                                vertical: 16,
                              ),

                              itemCount:
                                  allDocs.length,

                              itemBuilder:
                                  (context, index) {
                                final item =
                                    allDocs[index]
                                            .data()
                                        as Map<
                                            String,
                                            dynamic>;

                                final String docId =
                                    allDocs[index].id;

                                // ------------------------------
                                // BOOK DATA
                                // ------------------------------

                                final String title =
                                    (item['title'] ??
                                            'Buku Tanpa Judul')
                                        .toString();

                                final String author =
                                    (item['author'] ??
                                            'Penulis')
                                        .toString();

                                final String coverUrl =
                                    (item['coverUrl'] ??
                                            '')
                                        .toString();

                                final String pdfUrl =
                                    (item['fileUrl'] ??
                                            item['pdfUrl'] ??
                                            '')
                                        .toString();

                                final int currentPage =
                                    ((item['currentPage'] ??
                                                item['lastPage'] ??
                                                1) as num)
                                        .toInt();

                                final int totalPages =
                                    ((item['totalPage'] ??
                                                item['totalPages'] ??
                                                1) as num)
                                        .toInt();

                                final String category =
                                    (item['genre'] ??
                                            'Umum')
                                        .toString();

                                final String ageGroup =
                                    (item['ageGroup'] ??
                                            'Umum')
                                        .toString();

                                // ------------------------------
                                // PROGRESS
                                // ------------------------------

                                final double progress =
                                    totalPages > 0
                                        ? (currentPage /
                                                totalPages)
                                            .clamp(
                                            0.0,
                                            1.0,
                                          )
                                        : 0.0;

                                // ------------------------------
                                // COVER
                                // ------------------------------

                                final bool hasValidCover =
                                    _isValidHttpUrl(
                                  coverUrl,
                                );

                                // ------------------------------
                                // BOOK MODEL
                                // ------------------------------

                                final bookItem = Book(
                                  id: item['bookId'] ??
                                      docId,

                                  title: title,

                                  author: author,

                                  ageGroup:
                                      ageGroup,

                                  genre: category,

                                  coverUrl:
                                      coverUrl,

                                  fileUrl:
                                      pdfUrl,

                                  totalPages:
                                      totalPages,
                                );

                                // ------------------------------
                                // CARD
                                // ------------------------------

                                return Container(
                                  margin:
                                      const EdgeInsets
                                          .only(
                                    bottom: 14,
                                  ),

                                  decoration:
                                      BoxDecoration(
                                    color:
                                        Colors.white,

                                    borderRadius:
                                        BorderRadius
                                            .circular(
                                      12,
                                    ),

                                    border:
                                        Border.all(
                                      color:
                                          const Color(
                                        0xFFE2E8F0,
                                      ),

                                      width: 1.2,
                                    ),

                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors
                                            .grey
                                            .withOpacity(
                                          0.05,
                                        ),

                                        spreadRadius:
                                            1,

                                        blurRadius:
                                            4,

                                        offset:
                                            const Offset(
                                          0,
                                          2,
                                        ),
                                      ),
                                    ],
                                  ),

                                  child: Material(
                                    color:
                                        Colors
                                            .transparent,

                                    child: InkWell(
                                      borderRadius:
                                          BorderRadius
                                              .circular(
                                        12,
                                      ),

                                      // ==========================
                                      // OPEN BOOK
                                      // ==========================

                                      onTap: () {
                                        if (pdfUrl
                                            .trim()
                                            .isEmpty) {
                                          ScaffoldMessenger
                                              .of(
                                            context,
                                          ).showSnackBar(
                                            const SnackBar(
                                              content:
                                                  Text(
                                                'File PDF belum tersedia.',
                                              ),
                                              backgroundColor:
                                                  Colors
                                                      .redAccent,
                                              behavior:
                                                  SnackBarBehavior
                                                      .floating,
                                            ),
                                          );

                                          return;
                                        }

                                        _openBook(
                                          context:
                                              context,
                                          book:
                                              bookItem,
                                          currentPage:
                                              currentPage,
                                        );
                                      },

                                      child:
                                          Padding(
                                        padding:
                                            const EdgeInsets
                                                .all(
                                          12,
                                        ),

                                        child: Row(
                                          children: [
                                            // ======================
                                            // COVER
                                            // ======================

                                            ClipRRect(
                                              borderRadius:
                                                  BorderRadius
                                                      .circular(
                                                8,
                                              ),

                                              child:
                                                  hasValidCover
                                                      ? Image.network(
                                                          coverUrl
                                                              .trim(),

                                                          width:
                                                              58,

                                                          height:
                                                              75,

                                                          fit: BoxFit
                                                              .cover,

                                                          errorBuilder:
                                                              (
                                                            _,
                                                            __,
                                                            ___,
                                                          ) =>
                                                                  _buildPlaceholder(),
                                                        )
                                                      : _buildPlaceholder(),
                                            ),

                                            const SizedBox(
                                              width: 14,
                                            ),

                                            // ======================
                                            // BOOK INFO
                                            // ======================

                                            Expanded(
                                              child:
                                                  Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment
                                                        .start,

                                                children: [
                                                  // ------------------
                                                  // TITLE
                                                  // ------------------

                                                  Text(
                                                    title,

                                                    style:
                                                        const TextStyle(
                                                      fontSize:
                                                          14,
                                                      fontWeight:
                                                          FontWeight
                                                              .bold,
                                                      color:
                                                          Color(
                                                        0xFF1E272E,
                                                      ),
                                                    ),

                                                    maxLines:
                                                        1,

                                                    overflow:
                                                        TextOverflow
                                                            .ellipsis,
                                                  ),

                                                  const SizedBox(
                                                    height:
                                                        2,
                                                  ),

                                                  // ------------------
                                                  // AUTHOR
                                                  // ------------------

                                                  Text(
                                                    'Penulis: $author',

                                                    style:
                                                        const TextStyle(
                                                      fontSize:
                                                          12,
                                                      color:
                                                          Color(
                                                        0xFF64748B,
                                                      ),
                                                    ),

                                                    maxLines:
                                                        1,

                                                    overflow:
                                                        TextOverflow
                                                            .ellipsis,
                                                  ),

                                                  const SizedBox(
                                                    height:
                                                        10,
                                                  ),

                                                  // ------------------
                                                  // PROGRESS
                                                  // ------------------

                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child:
                                                            ClipRRect(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(
                                                            6,
                                                          ),

                                                          child:
                                                              LinearProgressIndicator(
                                                            value:
                                                                progress,

                                                            minHeight:
                                                                8,

                                                            backgroundColor:
                                                                const Color(
                                                              0xFFF1F5F9,
                                                            ),

                                                            valueColor:
                                                                const AlwaysStoppedAnimation<
                                                                    Color>(
                                                              Color(
                                                                0xFFFF9BB5,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),

                                                      const SizedBox(
                                                        width:
                                                            8,
                                                      ),

                                                      Text(
                                                        '${(progress * 100).toInt()}%',

                                                        style:
                                                            const TextStyle(
                                                          fontSize:
                                                              11,
                                                          fontWeight:
                                                              FontWeight
                                                                  .bold,
                                                          color:
                                                              Color(
                                                            0xFF1E272E,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),

                                            const SizedBox(
                                              width: 8,
                                            ),

                                            // ======================
                                            // RIGHT ACTIONS
                                            // ======================

                                            Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,

                                              crossAxisAlignment:
                                                  CrossAxisAlignment
                                                      .end,

                                              children: [
                                                const Icon(
                                                  Icons
                                                      .chevron_right_rounded,

                                                  color:
                                                      Color(
                                                    0xFFCBD5E1,
                                                  ),

                                                  size: 22,
                                                ),

                                                const SizedBox(
                                                  height:
                                                      12,
                                                ),

                                                // ------------------
                                                // DELETE
                                                // ------------------

                                                Material(
                                                  color: Colors
                                                      .transparent,

                                                  child:
                                                      InkWell(
                                                    borderRadius:
                                                        BorderRadius
                                                            .circular(
                                                      20,
                                                    ),

                                                    onTap:
                                                        () {
                                                      _confirmDelete(
                                                        context,
                                                        docId,
                                                        title,
                                                      );
                                                    },

                                                    child:
                                                        Container(
                                                      padding:
                                                          const EdgeInsets
                                                              .all(
                                                        6,
                                                      ),

                                                      decoration:
                                                          BoxDecoration(
                                                        color:
                                                            const Color(
                                                          0xFFFFF1F2,
                                                        ),

                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(
                                                          8,
                                                        ),
                                                      ),

                                                      child:
                                                          const Icon(
                                                        Icons
                                                            .delete_outline_rounded,

                                                        color:
                                                            Color(
                                                          0xFFFF5252,
                                                        ),

                                                        size:
                                                            18,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // PLACEHOLDER COVER
  // ============================================================

  Widget _buildPlaceholder() {
    return Container(
      width: 58,
      height: 75,

      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),

        borderRadius:
            BorderRadius.circular(8),

        border: Border.all(
          color: const Color(0xFFE2E8F0),
        ),
      ),

      alignment:
          Alignment.center,

      child: const Text(
        'Cover',

        style: TextStyle(
          fontSize: 11,
          color: Color(0xFF94A3B8),
          fontWeight:
              FontWeight.w600,
        ),
      ),
    );
  }
}