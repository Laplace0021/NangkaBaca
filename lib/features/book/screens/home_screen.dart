import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../widgets/profile_header_widget.dart';
import '../widgets/continue_reading_widget.dart';
import '../widgets/leaderboard_widget.dart';
import '../widgets/explore_books_widget.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _selectedCategory = 'Semua';
  late final ScrollController _scrollController;

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = _auth.currentUser;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFBCE3F7),
        statusBarIconBrightness: Brightness.dark,
      ),
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Scaffold(
          backgroundColor: const Color(0xFFBCE3F7),
          body: SafeArea(
            top: false,
            bottom: false,
            child: Column(
              children: [
                Expanded(
                  child: Container(
                    width: double.infinity,
                    color: const Color(0xFFBCE3F7),
                    child: SingleChildScrollView(
                      controller: _scrollController,
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 1. HEADER PROFIL (Biru)
                          Container(
                            color: const Color(0xFFBCE3F7),
                            child: ProfileHeaderWidget(
                              uid: currentUser?.uid,
                              firestore: _firestore,
                            ),
                          ),

                          const SizedBox(height: 16),

                          // 2. KONTEN DI BAWAHNYA - Container Putih dengan Border Radius
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 0),
                            child: ClipRRect(
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(24),
                              ),
                              child: Container(
                                width: double.infinity,
                                color: const Color(0xFFFAF9F6),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 0),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      ContinueReadingWidget(
                                        uid: currentUser?.uid,
                                        firestore: _firestore,
                                      ),

                                      const SizedBox(height: 24),

                                      LeaderboardWidget(
                                        currentUid: currentUser?.uid,
                                        firestore: _firestore,
                                      ),

                                      const SizedBox(height: 24),

                                      ExploreBooksWidget(
                                        firestore: _firestore,
                                        selectedCategory: _selectedCategory,
                                        scrollController: _scrollController,
                                        onCategorySelected: (category) {
                                          setState(() {
                                            _selectedCategory = category;
                                          });
                                        },
                                      ),

                                      const SizedBox(height: 32),
                                    ],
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}