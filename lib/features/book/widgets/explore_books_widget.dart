import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../models/book_model.dart';
import '../screens/book_detail_screen.dart';

class ExploreBooksWidget extends StatefulWidget {
  final FirebaseFirestore firestore;
  final String selectedCategory;
  final ValueChanged<String> onCategorySelected;
  final ScrollController scrollController;

  const ExploreBooksWidget({
    super.key,
    required this.firestore,
    required this.selectedCategory,
    required this.onCategorySelected,
    required this.scrollController,
  });

  @override
  State<ExploreBooksWidget> createState() => _ExploreBooksWidgetState();
}

class _ExploreBooksWidgetState extends State<ExploreBooksWidget> {
  late final TextEditingController _searchController;
  late final FocusNode _searchFocusNode;
  late final ValueNotifier<String> _searchQueryNotifier;
  
  final GlobalKey _headerKey = GlobalKey();
  Timer? _scrollTimer;
  bool _isScrolling = false;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _searchFocusNode = FocusNode();
    _searchQueryNotifier = ValueNotifier<String>('');

    _searchFocusNode.addListener(() {
      if (_searchFocusNode.hasFocus) {
        Future.delayed(const Duration(milliseconds: 300), () {
          _scrollToThisWidget();
        });
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    _searchQueryNotifier.dispose();
    _scrollTimer?.cancel();
    super.dispose();
  }

  void _scrollToThisWidget() {
    if (_isScrolling) return;
    
    _scrollTimer?.cancel();
    _scrollTimer = Timer(const Duration(milliseconds: 150), () {
      if (!mounted) return;
      
      _isScrolling = true;
      
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          _isScrolling = false;
          return;
        }
        
        final contextKey = _headerKey.currentContext;
        if (contextKey != null && widget.scrollController.hasClients) {
          try {
            final RenderBox box = contextKey.findRenderObject() as RenderBox;
            final Offset position = box.localToGlobal(Offset.zero);
            
            final double currentOffset = widget.scrollController.offset;
            
            // 🎯 Beri gap 3 di bagian atas
            final double topGap = 3.0;
            final double targetOffset = currentOffset + position.dy - topGap;
            
            final double clampedTarget = targetOffset.clamp(
              widget.scrollController.position.minScrollExtent,
              widget.scrollController.position.maxScrollExtent,
            );
            
            if ((clampedTarget - currentOffset).abs() < 5) {
              _isScrolling = false;
              return;
            }
            
            widget.scrollController.animateTo(
              clampedTarget,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
            ).then((_) {
              _isScrolling = false;
            }).catchError((_) {
              _isScrolling = false;
            });
          } catch (e) {
            _isScrolling = false;
          }
        } else {
          _isScrolling = false;
        }
      });
    });
  }

  bool _isValidHttpUrl(String? url) {
    if (url == null) return false;
    final cleanUrl = url.trim();
    if (cleanUrl.isEmpty) return false;
    final uri = Uri.tryParse(cleanUrl);
    if (uri == null) return false;
    return uri.hasScheme && (uri.scheme == 'http' || uri.scheme == 'https');
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final topPadding = MediaQuery.of(context).padding.top;
    final availableHeight = screenHeight - topPadding;

    return Container(
      key: _headerKey,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      constraints: BoxConstraints(
        minHeight: availableHeight,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFFFAF9F6)
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 3),
          const Text(
            'Jelajahi Buku',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E272E),
            ),
          ),
          const SizedBox(height: 12),

          // SEARCH BAR
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              onChanged: (value) {
                _searchQueryNotifier.value = value.toLowerCase().trim();
                Future.delayed(const Duration(milliseconds: 200), () {
                  _scrollToThisWidget();
                });
              },
              decoration: const InputDecoration(
                hintText: 'Cari buku atau penulis...',
                hintStyle: TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                prefixIcon: Icon(Icons.search, color: Color(0xFF94A3B8)),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // STREAM BUILDER
          StreamBuilder<QuerySnapshot>(
            stream: widget.firestore.collection('books').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(color: Color(0xFF44ACFF)),
                  ),
                );
              }

              if (snapshot.hasError) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'Gagal memuat buku.',
                      style: TextStyle(color: Color(0xFF64748B)),
                    ),
                  ),
                );
              }

              final docs = snapshot.data?.docs ?? [];

              if (docs.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'Belum ada buku tersedia.',
                      style: TextStyle(color: Color(0xFF64748B)),
                    ),
                  ),
                );
              }

              // Kategori Logic
              final Set<String> categorySet = {};
              for (final doc in docs) {
                final data = doc.data() as Map<String, dynamic>;
                final category = data['category']?.toString().trim() ?? '';
                if (category.isNotEmpty) categorySet.add(category);
              }
              final List<String> categories = ['Semua', ...categorySet.toList()..sort()];
              final String activeCategory = categories.contains(widget.selectedCategory)
                  ? widget.selectedCategory
                  : 'Semua';

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // CATEGORY CHIPS
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: categories.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final category = categories[index];
                        final bool isSelected = activeCategory == category;

                        return GestureDetector(
                          onTap: () {
                            FocusScope.of(context).unfocus();
                            widget.onCategorySelected(category);
                            Future.delayed(const Duration(milliseconds: 300), () {
                              _scrollToThisWidget();
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected ? const Color(0xFFFF9BB5) : Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isSelected ? const Color(0xFFFF9BB5) : const Color(0xFFE2E8F0),
                                width: 1.5,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                category,
                                style: TextStyle(
                                  color: isSelected ? const Color(0xFF1E272E) : const Color(0xFF64748B),
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 12),

                  // FILTER & GRID BOOKS
                  ValueListenableBuilder<String>(
                    valueListenable: _searchQueryNotifier,
                    builder: (context, searchQuery, _) {
                      final filteredDocs = docs.where((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        final category = data['category']?.toString().trim() ?? '';
                        final title = data['title']?.toString().toLowerCase() ?? '';
                        final author = data['author']?.toString().toLowerCase() ?? '';

                        final selected = activeCategory.trim().toLowerCase();

                        final matchesCategory =
                            activeCategory == 'Semua' || category.toLowerCase() == selected;

                        final matchesSearch = searchQuery.isEmpty ||
                            title.contains(searchQuery) ||
                            author.contains(searchQuery);

                        return matchesCategory && matchesSearch;
                      }).toList();

                      if (filteredDocs.isEmpty) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(64),
                            child: Text(
                              'Buku tidak ditemukan.',
                              style: TextStyle(color: Color(0xFF64748B)),
                            ),
                          ),
                        );
                      }

                      return AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        switchInCurve: Curves.easeIn,
                        switchOutCurve: Curves.easeOut,
                        child: GridView.builder(
                          key: ValueKey('grid_${filteredDocs.length}_$searchQuery'),
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 0.68,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                          ),
                          itemCount: filteredDocs.length,
                          itemBuilder: (context, index) {
                            final doc = filteredDocs[index];
                            final book = Book.fromFirestore(doc);
                            final String? rawCoverUrl = book.coverUrl;
                            final bool hasValidUrl = _isValidHttpUrl(rawCoverUrl);

                            return Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () {
                                  FocusScope.of(context).unfocus();
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => BookDetailScreen(book: book),
                                    ),
                                  );
                                },
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFF9BB5),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color(0xFFFF9BB5),
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      Expanded(
                                        child: ClipRRect(
                                          borderRadius: const BorderRadius.vertical(
                                            top: Radius.circular(12),
                                          ),
                                          child: SizedBox(
                                            width: double.infinity,
                                            height: double.infinity,
                                            child: hasValidUrl
                                                ? Image.network(
                                                    rawCoverUrl!.trim(),
                                                    fit: BoxFit.cover,
                                                    errorBuilder: (context, error, stackTrace) {
                                                      return Container(
                                                        color: const Color(0xFFF5F5F5),
                                                        child: const Center(
                                                          child: Icon(
                                                            Icons.menu_book_rounded,
                                                            color: Colors.grey,
                                                            size: 32,
                                                          ),
                                                        ),
                                                      );
                                                    },
                                                  )
                                                : Container(
                                                    color: const Color(0xFFF5F5F5),
                                                    child: const Center(
                                                      child: Icon(
                                                        Icons.menu_book_rounded,
                                                        color: Colors.grey,
                                                        size: 32,
                                                      ),
                                                    ),
                                                  ),
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(8),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              book.title,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 13,
                                                color: Color(0xFF1E272E),
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            Text(
                                              book.author.isNotEmpty
                                                  ? book.author
                                                  : 'Tim Penulis',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: const Color.fromARGB(255, 63, 63, 63),
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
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
                    },
                  ),
                  
                  const SizedBox(height: 20),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}