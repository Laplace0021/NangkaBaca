import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../models/book_model.dart';

class RewardScreen extends StatefulWidget {
  final Book book;
  final int gainedExp;

  const RewardScreen({
    super.key,
    required this.book,
    required this.gainedExp,
  });

  @override
  State<RewardScreen> createState() => _RewardScreenState();
}

class _RewardScreenState extends State<RewardScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final User? _currentUser = FirebaseAuth.instance.currentUser;

  // Standar kalkulasi level: 200 EXP per level
  static const int _expPerLevel = 200;

  int _totalExp = 0;
  int _currentLevel = 1;
  int _expInCurrentLevel = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchUpdatedUserData();
  }

  Future<void> _fetchUpdatedUserData() async {
    if (_currentUser == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final doc = await _firestore
          .collection('users')
          .doc(_currentUser.uid)
          .get(const GetOptions(source: Source.serverAndCache));

      if (doc.exists && doc.data() != null) {
        _totalExp = (doc.data()!['exp'] as num?)?.toInt() ?? widget.gainedExp;
      } else {
        _totalExp = widget.gainedExp;
      }
    } catch (_) {
      _totalExp += widget.gainedExp;
    } finally {
      // Hitung Level dan Sisa EXP untuk Level Saat Ini
      _currentLevel = (_totalExp ~/ _expPerLevel) + 1;
      _expInCurrentLevel = _totalExp % _expPerLevel;

      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final double progress = _expInCurrentLevel / _expPerLevel;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator(color: Color(0xFF44ACFF)))
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                  child: Column(
                    children: [
                      const Spacer(flex: 2),

                      // 🏆 Ikon Trofi Emas
                      Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF3D6),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFFF9F43).withOpacity(0.2),
                              blurRadius: 20,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.emoji_events_rounded,
                            size: 68,
                            color: Color(0xFFFF9F43),
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),

                      // 🌟 Judul "Hebat!"
                      const Text(
                        'Hebat!',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF1E272E),
                        ),
                      ),
                      const SizedBox(height: 8),

                      // ⚡ Rincian EXP yang Didapat
                      Text(
                        '+ ${widget.gainedExp} EXP Berhasil Didapat',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E272E),
                        ),
                      ),
                      const SizedBox(height: 36),

                      // 📊 Card Progress Level Pengguna
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Menuju Level ${_currentLevel + 1}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                                Text(
                                  '$_expInCurrentLevel / $_expPerLevel EXP',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1E272E),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: LinearProgressIndicator(
                                value: progress.clamp(0.0, 1.0),
                                minHeight: 8,
                                backgroundColor: const Color(0xFFFFF0F5),
                                valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFFF7A9A)),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const Spacer(flex: 3),

                      // 📘 Tombol Tunggal: Baca Buku Lain
                      SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              onPressed: () {
                                Navigator.popUntil(context, (route) => route.isFirst);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF9CD0EE),
                                foregroundColor: const Color(0xFF1E272E),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: const BorderSide(color: Color(0xFF64748B), width: 0.5),
                                ),
                              ),
                              child: const Text(
                                'Baca Buku Lain',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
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
      ),
    );
  }
}