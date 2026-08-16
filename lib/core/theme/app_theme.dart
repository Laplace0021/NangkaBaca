import 'package:flutter/material.dart';

/// Warna & tema dasar — mengikuti pedoman UI/UX di spesifikasi:
/// ceria, modern, bersih. Biru Edukasi + Hijau Segar + Kuning/Emas
/// (aksen poin/XP).
class AppColors {
  static const educationBlue = Color(0xFF2E6BE6);
  static const freshGreen = Color(0xFF3DBE6C);
  static const xpGold = Color(0xFFF5B23A);
  static const background = Color(0xFFFAFAFA);
  static const textDark = Color(0xFF2B2B2B);
}

class AppTheme {
  static ThemeData get light {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: AppColors.background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.educationBlue,
        secondary: AppColors.freshGreen,
        tertiary: AppColors.xpGold,
      ),
      textTheme: const TextTheme(
        // Ukuran teks lebih besar dari default — target audiens anak-anak.
        bodyLarge: TextStyle(fontSize: 18, color: AppColors.textDark),
        bodyMedium: TextStyle(fontSize: 16, color: AppColors.textDark),
        titleLarge: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.educationBlue,
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.freshGreen,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}