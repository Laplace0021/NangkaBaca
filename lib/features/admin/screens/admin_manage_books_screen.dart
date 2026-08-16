import 'dart:io';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';

import '../../../core/services/cloudinary_service.dart';

class AdminManageBooksScreen extends StatefulWidget {
  const AdminManageBooksScreen({super.key});

  @override
  State<AdminManageBooksScreen> createState() => _AdminManageBooksScreenState();
}

class _AdminManageBooksScreenState extends State<AdminManageBooksScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ValueNotifier<String> _searchQueryNotifier = ValueNotifier<String>('');
  String _selectedCategory = 'Semua';

  @override
  void dispose() {
    _searchController.dispose();
    _searchQueryNotifier.dispose();
    super.dispose();
  }

  void _showBookModal(BuildContext context, {DocumentSnapshot? bookDoc}) {
    final bool isEditing = bookDoc != null;
    final data = isEditing ? bookDoc.data() as Map<String, dynamic> : {};

    final titleCtrl = TextEditingController(text: data['title'] ?? '');
    final authorCtrl = TextEditingController(text: data['author'] ?? '');
    final categoryCtrl = TextEditingController(text: data['category'] ?? '');
    final descCtrl = TextEditingController(text: data['description'] ?? '');

    final coverCtrl = TextEditingController(text: data['coverUrl'] ?? '');
    final fileUrlCtrl = TextEditingController(text: data['fileUrl'] ?? '');

    final fileSizeCtrl = TextEditingController(text: (data['fileSizeMb'] ?? 0.0).toString());
    final pagesCtrl = TextEditingController(text: (data['totalPages'] ?? 1).toString());

    bool isUploadingCover = false;
    bool isUploadingPdf = false;
    bool isSaving = false;

    String? uploadedCoverName;
    String? uploadedPdfName;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setStateModal) {
          
          // ========================================================
          // UPLOAD COVER
          // ========================================================
          Future<void> pickAndUploadCover() async {
            final List<PlatformFile> files = await FilePicker.pickFiles(
              type: FileType.image,
              allowMultiple: false,
            );

            if (files.isEmpty || files.first.path == null) {
              return;
            }

            final PlatformFile selectedFile = files.first;

            setStateModal(() {
              isUploadingCover = true;
              uploadedCoverName = selectedFile.name;
              coverCtrl.text = selectedFile.path!;
            });

            try {
              final File file = File(selectedFile.path!);
              final String? url = await CloudinaryService.uploadFile(file);

              if (url != null && url.isNotEmpty) {
                setStateModal(() {
                  coverCtrl.text = url;
                  isUploadingCover = false;
                });
              } else {
                throw Exception('Gagal mendapatkan URL dari server');
              }
            } catch (e) {
              setStateModal(() {
                coverCtrl.clear();
                uploadedCoverName = null;
                isUploadingCover = false;
              });

              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Upload cover gagal. Silakan coba lagi.')),
                );
              }
            }
          }

          // ========================================================
          // UPLOAD PDF
          // ========================================================
          Future<void> pickAndUploadPdf() async {
            final List<PlatformFile> files = await FilePicker.pickFiles(
              type: FileType.custom,
              allowedExtensions: ['pdf'],
              allowMultiple: false,
            );

            if (files.isEmpty || files.first.path == null) {
              return;
            }

            final PlatformFile selectedFile = files.first;

            setStateModal(() {
              isUploadingPdf = true;
              uploadedPdfName = selectedFile.name;
            });

            try {
              final File file = File(selectedFile.path!);
              final int bytes = await file.length();
              final double mb = bytes / (1024 * 1024);
              fileSizeCtrl.text = mb.toStringAsFixed(2);

              final String? url = await CloudinaryService.uploadFile(file);

              if (url != null && url.isNotEmpty) {
                setStateModal(() {
                  fileUrlCtrl.text = url;
                  isUploadingPdf = false;
                });
              } else {
                throw Exception('Gagal mendapatkan URL PDF');
              }
            } catch (e) {
              setStateModal(() {
                fileUrlCtrl.clear();
                uploadedPdfName = null;
                isUploadingPdf = false;
              });

              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Upload PDF gagal. Silakan coba lagi.')),
                );
              }
            }
          }

          // ========================================================
          // UI MODAL TAMBAH / EDIT BUKU
          // ========================================================
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            backgroundColor: Colors.white,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 24,
            ),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // HEADER
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isEditing ? 'Edit Buku' : 'Tambah Buku Baru',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 20),
                          onPressed: isSaving ? null : () => Navigator.pop(ctx),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // 1. FILE PDF
                    const Text(
                      'File Dokumen Buku (PDF)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 4),
                    InkWell(
                      onTap: (isUploadingPdf || isUploadingCover) ? null : pickAndUploadPdf,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          vertical: 20,
                          horizontal: 16,
                        ),
                        decoration: BoxDecoration(
                          color: fileUrlCtrl.text.isNotEmpty
                              ? const Color(0xFFF0FDF4)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: fileUrlCtrl.text.isNotEmpty
                                ? const Color(0xFF86EFAC)
                                : const Color(0xFFCBD5E1),
                          ),
                        ),
                        child: Column(
                          children: [
                            if (isUploadingPdf)
                              const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            else
                              Icon(
                                fileUrlCtrl.text.isNotEmpty
                                    ? Icons.check_circle_rounded
                                    : Icons.upload_file_rounded,
                                size: 30,
                                color: fileUrlCtrl.text.isNotEmpty
                                    ? const Color(0xFF16A34A)
                                    : const Color(0xFF64748B),
                              ),
                            const SizedBox(height: 8),
                            Text(
                              isUploadingPdf
                                  ? 'Mengunggah PDF...'
                                  : fileUrlCtrl.text.isNotEmpty
                                      ? 'PDF berhasil diunggah'
                                      : 'Pilih file PDF buku',
                              style: TextStyle(
                                fontSize: 12,
                                color: isUploadingPdf
                                    ? const Color(0xFF64748B)
                                    : fileUrlCtrl.text.isNotEmpty
                                        ? const Color(0xFF166534)
                                        : const Color(0xFF64748B),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (uploadedPdfName != null && !isUploadingPdf) ...[
                              const SizedBox(height: 5),
                              Text(
                                uploadedPdfName!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              const SizedBox(height: 3),
                              const Text(
                                'Tap untuk mengganti file',
                                style: TextStyle(
                                  fontSize: 9,
                                  color: Color(0xFF94A3B8),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // 2. JUDUL
                    const Text(
                      'Judul Buku',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextField(
                      controller: titleCtrl,
                      style: const TextStyle(fontSize: 12),
                      decoration: InputDecoration(
                        hintText: 'Masukkan judul lengkap...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        isDense: true,
                        filled: true,
                        fillColor: Colors.white,
                      ),
                    ),

                    const SizedBox(height: 12),

                    // 3. PENULIS
                    const Text(
                      'Penulis / Pengarang',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextField(
                      controller: authorCtrl,
                      style: const TextStyle(fontSize: 12),
                      decoration: InputDecoration(
                        hintText: 'Nama penulis atau penerbit...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        isDense: true,
                        filled: true,
                        fillColor: Colors.white,
                      ),
                    ),

                    const SizedBox(height: 12),

                    // 4. COVER + KATEGORI
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Unggah Cover',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF475569),
                                ),
                              ),
                              const SizedBox(height: 4),
                              InkWell(
                                onTap: (isUploadingPdf || isUploadingCover) ? null : pickAndUploadCover,
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  height: 100,
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: coverCtrl.text.isNotEmpty
                                        ? const Color(0xFFF0FDF4)
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: coverCtrl.text.isNotEmpty
                                          ? const Color(0xFF86EFAC)
                                          : const Color(0xFFCBD5E1),
                                    ),
                                  ),
                                  child: isUploadingCover
                                      ? const Center(
                                          child: SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          ),
                                        )
                                      : coverCtrl.text.isNotEmpty
                                          ? Stack(
                                              children: [
                                                ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(7),
                                                  child: Image.network(
                                                    coverCtrl.text,
                                                    width: double.infinity,
                                                    height: double.infinity,
                                                    fit: BoxFit.cover,
                                                    cacheWidth: 200,
                                                    errorBuilder: (context, error, stackTrace) {
                                                      return const Center(
                                                        child: Icon(
                                                          Icons.broken_image_rounded,
                                                          color: Colors.red,
                                                        ),
                                                      );
                                                    },
                                                  ),
                                                ),
                                                Positioned(
                                                  right: 4,
                                                  top: 4,
                                                  child: Container(
                                                    padding: const EdgeInsets.all(3),
                                                    decoration: const BoxDecoration(
                                                      color: Color(0xFF16A34A),
                                                      shape: BoxShape.circle,
                                                    ),
                                                    child: const Icon(
                                                      Icons.check,
                                                      size: 14,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            )
                                          : const Center(
                                              child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Icon(
                                                    Icons.image_outlined,
                                                    size: 24,
                                                    color: Color(0xFF64748B),
                                                  ),
                                                  SizedBox(height: 4),
                                                  Text(
                                                    'Pilih Gambar',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color: Color(0xFF64748B),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                ),
                              ),
                              if (uploadedCoverName != null &&
                                  !isUploadingCover) ...[
                                const SizedBox(height: 4),
                                Text(
                                  uploadedCoverName!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 9,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Genre / Kategori',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF475569),
                                ),
                              ),
                              const SizedBox(height: 4),
                              TextField(
                                controller: categoryCtrl,
                                style: const TextStyle(fontSize: 12),
                                decoration: InputDecoration(
                                  hintText: 'Cth: Fabel',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  isDense: true,
                                  filled: true,
                                  fillColor: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // 5. DESKRIPSI
                    const Text(
                      'Sinopsis / Deskripsi Buku',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextField(
                      controller: descCtrl,
                      maxLines: 3,
                      style: const TextStyle(fontSize: 12),
                      decoration: InputDecoration(
                        hintText: 'Tuliskan cerita singkat buku ini...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                    ),

                    const SizedBox(height: 20),

                    // SAVE / UPDATE BUTTON
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF5AC8FA),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                        onPressed: isSaving ||
                                isUploadingPdf ||
                                isUploadingCover
                            ? null
                            : () async {
                                if (titleCtrl.text.trim().isEmpty ||
                                    fileUrlCtrl.text.trim().isEmpty) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Judul dan File PDF wajib diisi!',
                                      ),
                                    ),
                                  );
                                  return;
                                }

                                setStateModal(() {
                                  isSaving = true;
                                });

                                try {
                                  if (isEditing) {
                                    await FirebaseFirestore.instance
                                        .collection('books')
                                        .doc(bookDoc.id)
                                        .update({
                                      'title': titleCtrl.text.trim(),
                                      'author': authorCtrl.text.trim(),
                                      'category': categoryCtrl.text.trim(),
                                      'description': descCtrl.text.trim(),
                                      'coverUrl': coverCtrl.text.trim(),
                                      'fileUrl': fileUrlCtrl.text.trim(),
                                      'fileSizeMb': double.tryParse(
                                            fileSizeCtrl.text.replaceAll(',', '.'),
                                          ) ??
                                          0.0,
                                      'totalPages': int.tryParse(pagesCtrl.text) ?? 1,
                                    });
                                  } else {
                                    final lastBook = await FirebaseFirestore
                                        .instance
                                        .collection('books')
                                        .orderBy('createdAt', descending: true)
                                        .limit(1)
                                        .get();

                                    String newId = 'buku_001';

                                    if (lastBook.docs.isNotEmpty) {
                                      final int currentNum = int.tryParse(
                                            lastBook.docs.first.id
                                                .replaceAll('buku_', ''),
                                          ) ??
                                          0;

                                      newId =
                                          'buku_${(currentNum + 1).toString().padLeft(3, '0')}';
                                    }

                                    await FirebaseFirestore.instance
                                        .collection('books')
                                        .doc(newId)
                                        .set({
                                      'bookId': newId,
                                      'title': titleCtrl.text.trim(),
                                      'author': authorCtrl.text.trim(),
                                      'category': categoryCtrl.text.trim(),
                                      'description': descCtrl.text.trim(),
                                      'coverUrl': coverCtrl.text.trim(),
                                      'fileUrl': fileUrlCtrl.text.trim(),
                                      'fileSizeMb': double.tryParse(
                                            fileSizeCtrl.text.replaceAll(',', '.'),
                                          ) ??
                                          0.0,
                                      'totalPages': int.tryParse(pagesCtrl.text) ?? 1,
                                      'createdAt': FieldValue.serverTimestamp(),
                                    });
                                  }

                                  if (ctx.mounted) {
                                    Navigator.pop(ctx);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          isEditing
                                              ? 'Buku berhasil diperbarui.'
                                              : 'Buku berhasil ditambahkan.',
                                        ),
                                        backgroundColor: const Color(0xFF16A34A),
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  debugPrint('Error save book: $e');
                                  setStateModal(() {
                                    isSaving = false;
                                  });

                                  if (ctx.mounted) {
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(
                                        content: Text('Gagal menyimpan buku: $e'),
                                      ),
                                    );
                                  }
                                }
                              },
                        child: isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                isEditing ? 'Simpan Perubahan' : 'Simpan Buku',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ==============================================================
  // DELETE DIALOG
  // ==============================================================
  Widget _buildDeleteDialog(BuildContext ctx, String docId) {
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      title: const Text(
        'Hapus Buku?',
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: const Text(
        'Buku ini akan dihapus permanen. Aksi ini tidak bisa dibatalkan.',
        style: TextStyle(
          fontSize: 13,
          color: Colors.grey,
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(ctx),
          style: OutlinedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            side: const BorderSide(color: Colors.grey),
          ),
          child: const Text(
            'Batal',
            style: TextStyle(color: Colors.grey),
          ),
        ),
        ElevatedButton(
          onPressed: () async {
            try {
              await FirebaseFirestore.instance
                  .collection('books')
                  .doc(docId)
                  .delete();

              if (ctx.mounted) {
                Navigator.pop(ctx);
              }
            } catch (e) {
              debugPrint('Error delete book: $e');

              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(
                    content: Text('Gagal menghapus buku: $e'),
                  ),
                );
              }
            }
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFEF4444),
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: const Text(
            'Ya, Hapus',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }

  // ==============================================================
  // BUILD
  // ==============================================================
@override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(
          color: Color(0xFF1E293B),
        ),
        title: const Text(
          'Daftar Buku',
          style: TextStyle(
            color: Color(0xFF1E293B),
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
      ),
      body: Column(
        children: [
          // 🔍 SEARCH BAR & FILTER DROPDOWN (Tidak akan mereset halaman / keyboard)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    onChanged: (val) {
                      _searchQueryNotifier.value = val; // Update tanpa setState penuh
                    },
                    decoration: InputDecoration(
                      hintText: 'Cari judul atau penulis...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: ValueListenableBuilder<String>(
                        valueListenable: _searchQueryNotifier,
                        builder: (context, query, child) {
                          return query.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    _searchQueryNotifier.value = '';
                                  },
                                )
                              : const SizedBox.shrink();
                        },
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      isDense: true,
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance.collection('books').snapshots(),
                  builder: (context, snapshot) {
                    final docs = snapshot.data?.docs ?? [];
                    final categories = ['Semua', ...docs.map((d) => (d.data() as Map<String, dynamic>)['category']?.toString() ?? 'Lainnya').toSet()];

                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: categories.contains(_selectedCategory) ? _selectedCategory : 'Semua',
                          items: categories.map((cat) {
                            return DropdownMenuItem(
                              value: cat,
                              child: Text(cat, style: const TextStyle(fontSize: 12)),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) setState(() => _selectedCategory = val);
                          },
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          // LIST BUKU DENGAN STREAMBUILDER
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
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
                        'Gagal mengambil data buku.\n\n${snapshot.error}',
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
                      'Belum ada buku terdaftar.',
                      style: TextStyle(
                        color: Color(0xFF64748B),
                      ),
                    ),
                  );
                }

                return ValueListenableBuilder<String>(
                  valueListenable: _searchQueryNotifier,
                  builder: (context, searchQuery, child) {
                    final filteredDocs = docs.where((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      final title = (data['title'] ?? '').toString().toLowerCase();
                      final author = (data['author'] ?? '').toString().toLowerCase();
                      final category = (data['category'] ?? 'Lainnya').toString();

                      final matchesSearch = title.contains(searchQuery.toLowerCase()) || author.contains(searchQuery.toLowerCase());
                      final matchesCategory = _selectedCategory == 'Semua' || category == _selectedCategory;

                      return matchesSearch && matchesCategory;
                    }).toList();

                    if (filteredDocs.isEmpty) {
                      return const Center(
                        child: Text(
                          'Tidak ada buku yang cocok.',
                          style: TextStyle(color: Color(0xFF64748B)),
                        ),
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: filteredDocs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final doc = filteredDocs[index];
                        final data = doc.data() as Map<String, dynamic>;
                        final docId = doc.id;
                        final category = data['category'] ?? 'Tanpa Kategori';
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
                            title: Text(
                              data['title'] ?? 'Tanpa Judul',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                "${data['author'] ?? '-'}\nKategori: $category",
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ),
                            isThreeLine: true,
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 38,
                                  height: 38,
                                  child: ElevatedButton(
                                    onPressed: () => _showBookModal(context, bookDoc: doc),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFE0F2FE),
                                      foregroundColor: const Color(0xFF0284C7),
                                      padding: EdgeInsets.zero,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.edit_outlined,
                                      size: 18,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                SizedBox(
                                  width: 38,
                                  height: 38,
                                  child: ElevatedButton(
                                    onPressed: () => showDialog(
                                      context: context,
                                      builder: (ctx) => _buildDeleteDialog(ctx, docId),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFFEF2F2),
                                      foregroundColor: const Color(0xFFEF4444),
                                      padding: EdgeInsets.zero,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 18,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: GestureDetector(
        onTap: () => _showBookModal(context),
        child: Container(
          width: 180,
          height: 48,
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_rounded, size: 20, color: Colors.white),
              SizedBox(width: 8),
              Text(
                'Tambah Buku',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}