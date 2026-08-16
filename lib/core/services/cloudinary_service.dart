import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';

class CloudinaryService {
  // Ganti dengan data dari Dashboard Cloudinary kamu
  static const String cloudName = 'mlrv7r4f'; 
  static const String uploadPreset = 'nangkabaca_preset'; // Preset unsigned kamu

  /// Fungsi untuk mengunggah file (PDF/Gambar) ke Cloudinary
  static Future<String?> uploadFile(File file) async {
    try {
      // Endpoint '/auto/upload' otomatis mendeteksi apakah itu gambar atau PDF (raw)
      final Uri uri = Uri.parse('https://api.cloudinary.com/v1_1/$cloudName/auto/upload');
      
      final request = http.MultipartRequest('POST', uri);
      
      // Masukkan preset dan file
      request.fields['upload_preset'] = uploadPreset;
      request.files.add(await http.MultipartFile.fromPath('file', file.path));

      // Kirim ke server
      final response = await request.send();

      if (response.statusCode == 200) {
        final responseData = await response.stream.bytesToString();
        final jsonMap = jsonDecode(responseData);
        
        // Mengembalikan URL publik dari file yang berhasil diunggah
        return jsonMap['secure_url']; 
      } else {
        debugPrint('Cloudinary Upload Gagal: ${response.statusCode}');
        return null;
      }
    } catch (e) {
      debugPrint('Error upload ke Cloudinary: $e');
      return null;
    }
  }
}