import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Helper untuk mengubah Username menjadi format email dummy internal
  String _usernameToEmail(String username) {
    final cleaned = username
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'\s+'), '.')
        .replaceAll(RegExp(r'[^a-z0-9.]'), '');
    return '$cleaned@nangkabaca.firebaseapp.com';
  }

  /// 1. METHOD SIGN IN (Masuk)
  Future<User?> signIn({
    required String username,
    required String pin,
  }) async {
    try {
      final email = _usernameToEmail(username);
      debugPrint('Attempting signIn for email: $email');

      final credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: pin,
      );

      return credential.user;
    } catch (e) {
      debugPrint('ERROR IN SIGN IN: $e');
      rethrow;
    }
  }

  /// 2. METHOD REGISTER (Daftar)
  Future<User?> register({
    required String username,
    required String pin,
  }) async {
    UserCredential? credential;

    try {
      final email = _usernameToEmail(username);
      debugPrint('Attempting register for email: $email');

      // Step 1: Buat user di Firebase Auth
      credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: pin,
      );

      final user = credential.user;

      if (user != null) {
        final userDocRef = _firestore.collection('users').doc(user.uid);

        // Step 2: Tulis dokumen utama user di Firestore
        await userDocRef.set({
          'avatarUrl': '',
          'createdAt': FieldValue.serverTimestamp(),
          'email': email,
          'exp': 0,
          'level': 1,
          'name': username,
          'role': 'user',
        });

        // Step 3: Inisialisasi Subkoleksi
        await userDocRef.collection('xpLog').doc('init').set({
          'amount': 0,
          'source': 'system',
          'description': 'Akun berhasil dibuat',
          'createdAt': FieldValue.serverTimestamp(),
        });

        await userDocRef.collection('readingProgress').doc('_placeholder').set({
          'initialized': true,
          'createdAt': FieldValue.serverTimestamp(),
        });

        await userDocRef.collection('readingHistory').doc('_placeholder').set({
          'initialized': true,
          'createdAt': FieldValue.serverTimestamp(),
        });

        await userDocRef.collection('quizAttempts').doc('_placeholder').set({
          'initialized': true,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      return user;
    } catch (e) {
      debugPrint('ERROR IN REGISTER: $e');

      // Jika Auth berhasil tapi penulisan Firestore gagal, hapus akun Auth agar tidak tersangkut
      if (credential?.user != null) {
        debugPrint('Rollback: Menghapus akun Auth yang menggantung...');
        await credential!.user!.delete();
      }

      rethrow;
    }
  }

  /// 3. METHOD SIGN OUT (Keluar)
  Future<void> signOut() async {
    await _auth.signOut();
  }

  /// Getter Current User
  User? get currentUser => _auth.currentUser;
}