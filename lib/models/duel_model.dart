import 'package:cloud_firestore/cloud_firestore.dart';

class DuelModel {
  final String id;
  final String bookId;
  final String bookTitle;
  final String? bookCoverUrl;
  final String player1Uid;
  final String player1Name;
  final int player1Score;
  final String player2Uid;
  final String player2Name;
  final int player2Score;
  final String status; // 'waiting_opponent' | 'completed'
  final String? winnerUid;
  final DateTime? createdAt;
  final DateTime? completedAt;

  DuelModel({
    required this.id,
    required this.bookId,
    required this.bookTitle,
    this.bookCoverUrl,
    required this.player1Uid,
    required this.player1Name,
    required this.player1Score,
    required this.player2Uid,
    required this.player2Name,
    required this.player2Score,
    required this.status,
    this.winnerUid,
    this.createdAt,
    this.completedAt,
  });

  factory DuelModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return DuelModel(
      id: doc.id,
      bookId: data['bookId'] ?? '',
      bookTitle: data['bookTitle'] ?? 'Buku Tantangan',
      bookCoverUrl: data['bookCoverUrl'],
      player1Uid: data['player1Uid'] ?? '',
      player1Name: data['player1Name'] ?? 'Pemain 1',
      player1Score: (data['player1Score'] as num?)?.toInt() ?? 0,
      player2Uid: data['player2Uid'] ?? '',
      player2Name: data['player2Name'] ?? 'Pemain 2',
      player2Score: (data['player2Score'] as num?)?.toInt() ?? 0,
      status: data['status'] ?? 'waiting_opponent',
      winnerUid: data['winnerUid'],
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      completedAt: (data['completedAt'] as Timestamp?)?.toDate(),
    );
  }
}