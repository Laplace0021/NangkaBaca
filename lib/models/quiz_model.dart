import 'package:cloud_firestore/cloud_firestore.dart';

class QuestionModel {
  final String? id;
  final String question;
  final List<String> options;
  final int correctAnswerIndex;

  QuestionModel({
    this.id,
    required this.question,
    required this.options,
    required this.correctAnswerIndex,
  });

  /// 📤 Konversi ke Map untuk disimpan ke Firestore (batch.set / add)
  Map<String, dynamic> toMap() {
    return {
      'question': question,
      'options': options,
      'correctAnswerIndex': correctAnswerIndex,
    };
  }

  /// 📥 Parsing dari Map mentah (misal dari respon AI / JSON)
  factory QuestionModel.fromMap(Map<String, dynamic> map, [String? docId]) {
    return QuestionModel(
      id: docId,
      question: map['question']?.toString() ?? '',
      options: (map['options'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      correctAnswerIndex: (map['correctAnswerIndex'] is num)
          ? (map['correctAnswerIndex'] as num).toInt()
          : 0,
    );
  }

  /// 📥 Parsing langsung dari DocumentSnapshot Firestore
  factory QuestionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return QuestionModel.fromMap(data, doc.id);
  }

  /// 🔄 Salin objek dengan perubahan tertentu (membantu mutasi state di ReviewQuizScreen)
  QuestionModel copyWith({
    String? id,
    String? question,
    List<String>? options,
    int? correctAnswerIndex,
  }) {
    return QuestionModel(
      id: id ?? this.id,
      question: question ?? this.question,
      options: options ?? this.options,
      correctAnswerIndex: correctAnswerIndex ?? this.correctAnswerIndex,
    );
  }
}