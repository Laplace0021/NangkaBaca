import 'dart:convert';
import 'package:google_generative_ai/google_generative_ai.dart';
import '../../models/quiz_model.dart';
class AIService {
  final String apiKey;

  AIService({required this.apiKey});

  /// Menggenerasi daftar pertanyaan kuis berbasis sinopsis buku
  Future<List<QuestionModel>> generateQuizFromSynopsis({
    required String bookTitle,
    required String synopsis,
    required String targetAgeGroup,
  }) async {
    // Memaksa Gemini mengembalikan format JSON murni
    final model = GenerativeModel(
      model: 'gemini-3.5-flash',
      apiKey: apiKey,
      generationConfig: GenerationConfig(
        responseMimeType: 'application/json',
      ),
    );

    final prompt = '''
    Buatkan 5 soal kuis pilihan ganda edukatif untuk anak-anak berdasarkan buku berikut:
    Judul: "$bookTitle"
    Target Usia: "$targetAgeGroup"
    Sinopsis/Konten: "$synopsis"

    Gunakan bahasa Indonesia yang ramah anak.
    
    Kembalikan HANYA JSON Array dengan struktur persis seperti ini:
    [
      {
        "question": "Pertanyaan kuis?",
        "options": ["Opsi A", "Opsi B", "Opsi C", "Opsi D"],
        "correctAnswerIndex": 0
      }
    ]
    ''';

    try {
      final response = await model.generateContent([Content.text(prompt)]);
      final rawText = response.text;

      if (rawText == null || rawText.isEmpty) {
        throw Exception('Respons AI kosong.');
      }

      final List<dynamic> parsedList = jsonDecode(rawText);
      return parsedList
          .map((item) => QuestionModel.fromMap(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw Exception('Gagal memproses respons kuis AI: $e');
    }
  }
}