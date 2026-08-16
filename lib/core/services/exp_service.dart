import 'package:cloud_firestore/cloud_firestore.dart';

/// Sumber penambahan exp — dipakai untuk field `source` di xpLog,
/// supaya nanti gampang dibedakan di riwayat/statistik.
class ExpSource {
  static const readingCompleted = 'reading_completed';
  static const quizPassed = 'quiz_passed';
  static const duelWon = 'duel_won';
  static const duelLost = 'duel_lost';
  static const duelDraw = 'duel_draw';
  static const system = 'system';
  // tambahkan sesuai kebutuhan, misal: dailyLogin, minigame, dst.
}

class ExpService {
  ExpService._();

  static final _db = FirebaseFirestore.instance;

  /// Menambahkan exp ke user DAN menulis log ke users/{uid}/xpLog
  /// dalam satu batch write (atomik — kalau satu gagal, dua-duanya gagal).
  ///
  /// Wajib dipanggil setiap kali user mendapat exp dari mana pun
  /// (baca buku, kuis, dll) — JANGAN update field `exp` secara langsung
  /// di tempat lain, supaya xpLog selalu konsisten dengan total exp.
  static Future<void> addExp({
    required String uid,
    required int amount,
    required String source,
    String? description,
  }) async {
    if (amount == 0) return;

    final userRef = _db.collection('users').doc(uid);
    final xpLogRef = userRef.collection('xpLog').doc();

    final batch = _db.batch();

    batch.update(userRef, {
      'exp': FieldValue.increment(amount),
    });

    batch.set(xpLogRef, {
      'amount': amount,
      'createdAt': FieldValue.serverTimestamp(),
      'source': source,
      'description': description ?? '',
    });

    await batch.commit();
  }
}