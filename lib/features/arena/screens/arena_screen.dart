import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../models/book_model.dart';
import 'duel_quiz_player1_screen.dart';
import 'duel_quiz_player2_screen.dart';
import 'duel_result_screen.dart';

class ArenaScreen extends StatefulWidget {
  const ArenaScreen({super.key});

  @override
  State<ArenaScreen> createState() => _ArenaScreenState();
}

class _ArenaScreenState extends State<ArenaScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final User? _currentUser = FirebaseAuth.instance.currentUser;

  Book? _selectedBook;
  String? _selectedOpponentUid;
  String? _selectedOpponentName;

  // Cache untuk menghindari loading ulang
  List<Map<String, dynamic>>? _cachedEligibleUsers;
  bool _isLoadingOpponents = false;

  Future<void> _pickBook() async {
    if (_currentUser == null) return;

    final result = await showModalBottomSheet<Book>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _buildBookPickerBottomSheet(ctx),
    );

    if (result != null) {
      setState(() {
        if (_selectedBook?.id != result.id) {
          _selectedOpponentUid = null;
          _selectedOpponentName = null;
          _cachedEligibleUsers = null;
        }
        _selectedBook = result;
      });
    }
  }

  Future<void> _pickOpponent() async {
    if (_currentUser == null) return;

    if (_selectedBook == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Pilih buku terlebih dahulu'),
          backgroundColor: const Color(0xFFFF6B6B),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    // Load data terlebih dahulu sebelum menampilkan bottom sheet
    if (_cachedEligibleUsers == null && !_isLoadingOpponents) {
      setState(() {
        _isLoadingOpponents = true;
      });
      _cachedEligibleUsers = await _fetchEligibleOpponents();
      setState(() {
        _isLoadingOpponents = false;
      });
    }

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _buildOpponentPickerBottomSheet(ctx),
    );

    if (result != null && mounted) {
      setState(() {
        _selectedOpponentUid = result['uid']?.toString();
        _selectedOpponentName = result['name']?.toString();
      });
    }
  }

  Future<List<Map<String, dynamic>>> _fetchEligibleOpponents() async {
    final currentUid = _currentUser!.uid;
    final bookId = _selectedBook!.id;
    List<Map<String, dynamic>> eligibleUsers = [];

    final usersSnapshot = await _firestore.collection('users').get();

    for (var userDoc in usersSnapshot.docs) {
      if (userDoc.id == currentUid) continue;

      bool hasFinished = false;

      final historyDoc = await _firestore
          .collection('users')
          .doc(userDoc.id)
          .collection('readingHistory')
          .doc(bookId)
          .get();

      if (historyDoc.exists && historyDoc.data()?['isFinished'] == true) {
        hasFinished = true;
      } else {
        final historyQuery = await _firestore
            .collection('users')
            .doc(userDoc.id)
            .collection('readingHistory')
            .where('bookId', isEqualTo: bookId)
            .where('isFinished', isEqualTo: true)
            .limit(1)
            .get();
        
        if (historyQuery.docs.isNotEmpty) {
          hasFinished = true;
        }
      }

      if (hasFinished) {
        final data = userDoc.data();
        data['uid'] = userDoc.id;
        eligibleUsers.add(data);
      }
    }

    return eligibleUsers;
  }

  void _startDuel() async {
    if (_selectedBook == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Pilih buku terlebih dahulu'),
          backgroundColor: const Color(0xFFFF6B6B),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }
    if (_selectedOpponentUid == null || _selectedOpponentName == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Pilih teman yang ingin ditantang'),
          backgroundColor: const Color(0xFFFF6B6B),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    // Navigasi ke duel dan tunggu hasilnya
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DuelQuizPlayer1Screen(
          book: _selectedBook!,
          opponentUid: _selectedOpponentUid!,
          opponentName: _selectedOpponentName!,
        ),
      ),
    );

    // Jika duel selesai (apapun hasilnya), reset state
    if (mounted) {
      setState(() {
        _selectedBook = null;
        _selectedOpponentUid = null;
        _selectedOpponentName = null;
        _cachedEligibleUsers = null;
      });
    }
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
    if (_currentUser == null) {
      return const Scaffold(
        body: Center(child: Text('Silakan login terlebih dahulu')),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFBCE3F7),
        statusBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFBCE3F7),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // Header
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                color: const Color(0xFFBCE3F7),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Arena Duel',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF1E272E),
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Uji pemahaman bacamu dengan teman',
                      style: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF475569),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

              // Content
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFAF9F6),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Card Pilihan Duel
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            children: [
                              _buildSelectionCard(
                                label: 'Pilih Buku',
                                value: _selectedBook?.title ?? 'Belum dipilih',
                                coverUrl: _selectedBook?.coverUrl,
                                onTap: _pickBook,
                                isSelected: _selectedBook != null,
                              ),
                              const SizedBox(height: 12),
                              _buildSelectionCard(
                                label: 'Pilih Lawan',
                                value: _selectedOpponentName ?? 'Belum dipilih',
                                onTap: _pickOpponent,
                                isSelected: _selectedOpponentName != null,
                                isDisabled: _selectedBook == null,
                                showLoading: _isLoadingOpponents,
                              ),
                              const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                height: 52,
                                child: ElevatedButton(
                                  onPressed: _startDuel,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFFF9BB5),
                                    foregroundColor: const Color(0xFF1E272E),
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      side: const BorderSide(color: Color(0xFFFF85A6), width: 1.5),
                                    ),
                                  ),
                                  child: const Text(
                                    'Mulai Duel',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 24),

                        const Text(
                          'Tantangan Masuk',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E272E),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildPendingChallenges(),

                        const SizedBox(height: 24),

                        const Text(
                          'Riwayat Duel',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E272E),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildHistory(),
                      ],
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

  Widget _buildSelectionCard({
    required String label,
    required String value,
    required VoidCallback onTap,
    required bool isSelected,
    bool isDisabled = false,
    String? coverUrl,
    bool showLoading = false,
  }) {
    return InkWell(
      onTap: isDisabled ? null : onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDisabled 
              ? const Color(0xFFF1F5F9) 
              : (isSelected ? const Color(0xFFFFF0F5) : const Color(0xFFF8FAFC)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDisabled 
                ? const Color(0xFFE2E8F0) 
                : (isSelected ? const Color(0xFFFF9BB5) : const Color(0xFFE2E8F0)),
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            // Cover thumbnail untuk Pilih Buku
            if (label == 'Pilih Buku' && coverUrl != null && _isValidHttpUrl(coverUrl))
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.network(
                  coverUrl,
                  width: 40,
                  height: 50,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: 40,
                    height: 50,
                    color: const Color(0xFFF1F5F9),
                    child: const Icon(Icons.menu_book, size: 24, color: Color(0xFF94A3B8)),
                  ),
                ),
              ),
            if (label == 'Pilih Buku' && (coverUrl == null || !_isValidHttpUrl(coverUrl)))
              Container(
                width: 40,
                height: 50,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(Icons.menu_book, size: 24, color: Color(0xFF94A3B8)),
              ),
            if (label == 'Pilih Buku')
              const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDisabled ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  if (showLoading)
                    const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF44ACFF),
                      ),
                    )
                  else
                    Text(
                      value,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: isDisabled ? const Color(0xFF94A3B8) : const Color(0xFF1E272E),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            Icon(
              isDisabled ? Icons.lock : Icons.chevron_right,
              color: isDisabled ? const Color(0xFF94A3B8) : const Color(0xFF44ACFF),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPendingChallenges() {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore
          .collection('duels')
          .where('player2Uid', isEqualTo: _currentUser!.uid)
          .where('status', isEqualTo: 'waiting_opponent')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(color: Color(0xFF44ACFF)),
            ),
          );
        }

        final pendingDocs = snapshot.data?.docs ?? [];

        if (pendingDocs.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Center(
              child: Text(
                'Belum ada tantangan masuk',
                style: TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
              ),
            ),
          );
        }

        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: pendingDocs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = pendingDocs[index].data() as Map<String, dynamic>;
            final duelId = pendingDocs[index].id;
            final p1Name = item['player1Name'] ?? 'Teman';
            final bookTitle = item['bookTitle'] ?? 'Buku Kuis';
            final bookId = item['bookId'] ?? '';
            final p1Score = (item['player1Score'] as num?)?.toInt() ?? 0;
            final p1Uid = item['player1Uid'] ?? '';

            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7C2),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFFFEE8C)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFFE8A0),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: Text(
                        '?',
                        style: TextStyle(
                          color: Color(0xFF1E272E),
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$p1Name menantangmu',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E272E),
                          ),
                        ),
                        Text(
                          bookTitle,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => DuelQuizPlayer2Screen(
                            duelId: duelId,
                            bookId: bookId,
                            bookTitle: bookTitle,
                            player1Uid: p1Uid,
                            player1Name: p1Name,
                            player1Score: p1Score,
                          ),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF44ACFF),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'Terima',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildHistory() {
    return StreamBuilder<QuerySnapshot>(
      stream: _firestore
          .collection('duels')
          .where(Filter.or(
            Filter('player1Uid', isEqualTo: _currentUser!.uid),
            Filter('player2Uid', isEqualTo: _currentUser!.uid),
          ))
          .where('status', isEqualTo: 'completed')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(color: Color(0xFF44ACFF)),
            ),
          );
        }

        final docs = snapshot.data?.docs.toList() ?? [];

        if (docs.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Center(
              child: Text(
                'Belum ada riwayat duel',
                style: TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
              ),
            ),
          );
        }

        docs.sort((a, b) {
          final aTime = (a.data() as Map<String, dynamic>)['completedAt'] as Timestamp?;
          final bTime = (b.data() as Map<String, dynamic>)['completedAt'] as Timestamp?;
          if (aTime == null || bTime == null) return 0;
          return bTime.compareTo(aTime);
        });

        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: docs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final item = docs[index].data() as Map<String, dynamic>;
            final duelId = docs[index].id;
            
            final bool isP1 = item['player1Uid'] == _currentUser!.uid;
            final String opponentName = isP1 ? item['player2Name'] : item['player1Name'];
            final String bookTitle = item['bookTitle'] ?? 'Buku Kuis';
            
            final int myScore = (isP1 ? item['player1Score'] : item['player2Score']) as int? ?? 0;
            final int opponentScore = (isP1 ? item['player2Score'] : item['player1Score']) as int? ?? 0;
            
            final String? winnerUid = item['winnerUid'];
            final bool isDraw = winnerUid == null;
            final bool isWin = winnerUid == _currentUser!.uid;

            String resultText = isWin ? 'Menang' : (isDraw ? 'Seri' : 'Kalah');
            Color resultColor = isWin ? const Color(0xFF10B981) : (isDraw ? const Color(0xFFF59E0B) : const Color(0xFFEF4444));

            return InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => DuelResultScreen(duelId: duelId)),
                );
              },
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: resultColor.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          isWin ? 'W' : (isDraw ? 'D' : 'L'),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                            color: resultColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'vs $opponentName',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: Color(0xFF1E272E),
                            ),
                          ),
                          Text(
                            bookTitle,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '$myScore - $opponentScore',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                            color: resultColor,
                          ),
                        ),
                        Text(
                          resultText,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: resultColor,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // BottomSheets
  Widget _buildBookPickerBottomSheet(BuildContext sheetContext) {
    return Container(
      padding: const EdgeInsets.all(20),
      height: 420,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40, height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const Text(
            'Pilih Buku yang Sudah Kamu Tamat',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E272E),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _firestore
                  .collection('users')
                  .doc(_currentUser!.uid)
                  .collection('readingHistory')
                  .where('isFinished', isEqualTo: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: Color(0xFF44ACFF)),
                  );
                }

                final docs = snapshot.data?.docs ?? [];
                if (docs.isEmpty) {
                  return const Center(
                    child: Text(
                      'Belum ada buku yang tamat dibaca',
                      style: TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                    ),
                  );
                }

                return ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final data = docs[index].data() as Map<String, dynamic>;
                    
                    final String rawBookId = (data['bookId']?.toString() ?? '').trim();
                    final String validBookId = rawBookId.isNotEmpty ? rawBookId : docs[index].id;

                    final book = Book(
                      id: validBookId,
                      title: data['title'] ?? 'Tanpa Judul',
                      author: data['author'] ?? '',
                      ageGroup: data['ageGroup'] ?? 'Umum',
                      genre: data['genre'] ?? 'Umum',
                      coverUrl: data['coverUrl'],
                      fileUrl: data['fileUrl'],
                      totalPages: (data['totalPage'] ?? data['totalPages'] ?? 1) as int,
                    );

                    final bool hasValidCover = _isValidHttpUrl(book.coverUrl);

                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: hasValidCover
                            ? Image.network(
                                book.coverUrl!.trim(),
                                width: 40,
                                height: 50,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  width: 40,
                                  height: 50,
                                  color: const Color(0xFFF1F5F9),
                                  child: const Icon(Icons.menu_book, color: Color(0xFF94A3B8)),
                                ),
                              )
                            : Container(
                                width: 40,
                                height: 50,
                                color: const Color(0xFFF1F5F9),
                                child: const Icon(Icons.menu_book, color: Color(0xFF94A3B8)),
                              ),
                      ),
                      title: Text(
                        book.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Color(0xFF1E272E),
                        ),
                      ),
                      subtitle: Text(
                        book.author,
                        style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                      ),
                      onTap: () => Navigator.of(sheetContext).pop(book),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOpponentPickerBottomSheet(BuildContext sheetContext) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      height: 450,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40, height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const Text(
            'Pilih Teman untuk Ditantang',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E272E),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Teman yang sudah tamat membaca buku ini',
            style: TextStyle(
              fontSize: 13,
              color: Color(0xFF94A3B8),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _cachedEligibleUsers == null
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF44ACFF)),
                  )
                : _cachedEligibleUsers!.isEmpty
                    ? const Center(
                        child: Text(
                          'Belum ada teman yang tamat buku ini',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
                        ),
                      )
                    : ListView.separated(
                        physics: const BouncingScrollPhysics(),
                        itemCount: _cachedEligibleUsers!.length,
                        separatorBuilder: (_, __) => const Divider(
                          height: 1,
                          color: Color(0xFFF1F5F9),
                        ),
                        itemBuilder: (context, index) {
                          final data = _cachedEligibleUsers![index];
                          final String opponentUid = data['uid'];
                          final String opponentName = (data['name'] ?? data['username'] ?? 'Pembaca').toString();
                          final int exp = (data['exp'] as num?)?.toInt() ?? 0;
                          final int level = (exp ~/ 200) + 1;

                          return Material(
                            color: Colors.transparent,
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(vertical: 4),
                              leading: CircleAvatar(
                                backgroundColor: const Color(0xFFBCE3F7),
                                child: Text(
                                  opponentName.isNotEmpty ? opponentName[0].toUpperCase() : '?',
                                  style: const TextStyle(
                                    color: Color(0xFF1E272E),
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              title: Text(
                                opponentName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: Color(0xFF1E272E),
                                ),
                              ),
                              subtitle: Text(
                                'Level $level  $exp EXP',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              trailing: const Icon(
                                Icons.chevron_right,
                                color: Color(0xFF94A3B8),
                              ),
                              onTap: () {
                                Navigator.of(sheetContext).pop({
                                  'uid': opponentUid,
                                  'name': opponentName,
                                });
                              },
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}