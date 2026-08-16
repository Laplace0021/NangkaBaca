import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class SmartBookCacheManager {
  static const int maxCacheSizeInBytes = 500 * 1024 * 1024;

  // ============================================================
  // CACHE DIRECTORY
  // ============================================================

  static Future<Directory> _getCacheDirectory() async {
    final Directory appDir =
        await getApplicationDocumentsDirectory();

    final Directory cacheDir =
        Directory('${appDir.path}/book_cache');

    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }

    return cacheDir;
  }

  // ============================================================
  // GET CACHED PDF ONLY
  // Tidak melakukan download.
  // ============================================================

  static Future<File?> getCachedPdf(
    String bookId,
  ) async {
    try {
      final Directory cacheDir =
          await _getCacheDirectory();

      final File localFile =
          File('${cacheDir.path}/$bookId.pdf');

      if (await localFile.exists()) {
        // Update waktu terakhir dibaca
        await localFile.setLastAccessed(
          DateTime.now(),
        );

        return localFile;
      }

      return null;
    } catch (e) {
      print('Error getting cached book: $e');
      return null;
    }
  }
  static Future<bool> _hasInternet() async {
    try {
      final result = await InternetAddress.lookup(
        'google.com',
      ).timeout(
        const Duration(seconds: 3),
      );

      return result.isNotEmpty &&
          result.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }
  // ============================================================
  // DOWNLOAD BOOK FOR OFFLINE
  // Download + simpan ke cache.
  // Hanya dipanggil ketika user menekan Download Offline.
  // ============================================================

  static Future<File?> downloadBook(
  String bookId,
  String pdfUrl,
  Function(double) onProgress,
) async {
  try {
    // ==========================================================
    // 1. CHECK INTERNET SEBELUM DOWNLOAD
    // ==========================================================

    final hasInternet = await _hasInternet();

    if (!hasInternet) {
      print('📴 Tidak ada koneksi internet. Download dibatalkan.');
      return null;
    }

    // ==========================================================
    // 2. GET CACHE DIRECTORY
    // ==========================================================

    final Directory cacheDir =
        await _getCacheDirectory();

    final File localFile =
        File('${cacheDir.path}/$bookId.pdf');

    // ==========================================================
    // 3. JIKA SUDAH ADA DI CACHE
    // ==========================================================

    if (await localFile.exists()) {
      await localFile.setLastAccessed(
        DateTime.now(),
      );

      return localFile;
    }

    // ==========================================================
    // 4. DOWNLOAD PDF
    // ==========================================================

    final request = http.Request(
      'GET',
      Uri.parse(pdfUrl),
    );

    final client = http.Client();

    try {
      final response =
          await client.send(request);

      // ========================================================
      // 5. CHECK RESPONSE
      // ========================================================

      if (response.statusCode != 200) {
        throw HttpException(
          'Gagal mengunduh PDF. '
          'Status code: ${response.statusCode}',
        );
      }

      // ========================================================
      // 6. DOWNLOAD WITH PROGRESS
      // ========================================================

      final contentLength =
          response.contentLength ?? 0;

      int downloadedBytes = 0;

      final List<List<int>> chunks = [];

      await for (final chunk
          in response.stream) {
        chunks.add(chunk);

        downloadedBytes += chunk.length;

        if (contentLength > 0) {
          onProgress(
            downloadedBytes / contentLength,
          );
        }
      }

      // ========================================================
      // 7. COMBINE BYTES
      // ========================================================

      final bytes =
          chunks
              .expand((chunk) => chunk)
              .toList();

      // ========================================================
      // 8. ENFORCE CACHE LIMIT
      // ========================================================

      await _enforceCacheLimit(
        bytes.length,
      );

      // ========================================================
      // 9. SAVE TO LOCAL CACHE
      // ========================================================

      await localFile.writeAsBytes(
        bytes,
      );

      print(
        '📥 Buku berhasil disimpan: ${localFile.path}',
      );

      return localFile;
    } finally {
      client.close();
    }
  } catch (e) {
    print(
      '❌ Error downloading book: $e',
    );

    return null;
  }
}
  // ============================================================
  // CHECK CACHE
  // ============================================================

  static Future<bool> isBookCached(
    String bookId,
  ) async {
    final Directory cacheDir =
        await _getCacheDirectory();

    final File localFile =
        File('${cacheDir.path}/$bookId.pdf');

    return await localFile.exists();
  }

  // ============================================================
  // GET ALL CACHED BOOKS
  // ============================================================

  static Future<List<File>> getCachedBooks() async {
    final Directory cacheDir =
        await _getCacheDirectory();

    final files =
        cacheDir.listSync();

    return files
        .where(
          (entity) =>
              entity is File &&
              entity.path
                  .toLowerCase()
                  .endsWith('.pdf'),
        )
        .cast<File>()
        .toList();
  }

  // ============================================================
  // DELETE ONE BOOK
  // ============================================================

  static Future<void> deleteBook(
    String bookId,
  ) async {
    final Directory cacheDir =
        await _getCacheDirectory();

    final File localFile =
        File('${cacheDir.path}/$bookId.pdf');

    if (await localFile.exists()) {
      await localFile.delete();
    }
  }

  // ============================================================
  // CACHE SIZE
  // ============================================================

  static Future<int> getCacheSize() async {
    final Directory cacheDir =
        await _getCacheDirectory();

    final files =
        cacheDir.listSync();

    int totalSize = 0;

    for (final file in files) {
      if (file is File &&
          file.path
              .toLowerCase()
              .endsWith('.pdf')) {
        totalSize += await file.length();
      }
    }

    return totalSize;
  }

  // ============================================================
  // CLEAR ALL CACHE
  // ============================================================

  static Future<void> clearAllCache() async {
    final Directory cacheDir =
        await _getCacheDirectory();

    final files =
        cacheDir.listSync();

    for (final file in files) {
      if (file is File &&
          file.path
              .toLowerCase()
              .endsWith('.pdf')) {
        await file.delete();
      }
    }
  }

  // ============================================================
  // LRU CACHE LIMIT
  // ============================================================

  static Future<void> _enforceCacheLimit(
    int incomingFileSize,
  ) async {
    final Directory cacheDir =
        await _getCacheDirectory();

    List<FileSystemEntity> files =
        cacheDir.listSync();

    int totalSize = 0;

    for (final file in files) {
      if (file is File) {
        totalSize += await file.length();
      }
    }

    if (totalSize + incomingFileSize <=
        maxCacheSizeInBytes) {
      return;
    }

    files.sort((a, b) {
      final statA = a.statSync();
      final statB = b.statSync();

      return statA.accessed.compareTo(
        statB.accessed,
      );
    });

    for (final file in files) {
      if (totalSize + incomingFileSize <=
          maxCacheSizeInBytes) {
        break;
      }

      if (file is File) {
        final fileSize =
            await file.length();

        await file.delete();

        totalSize -= fileSize;

        print(
          '🗑️ Cache otomatis dihapus: '
          '${file.path}',
        );
      }
    }
  }
}