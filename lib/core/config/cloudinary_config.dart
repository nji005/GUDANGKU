import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Konfigurasi Cloudinary menggunakan Unsigned Upload Preset.
/// Nilai diambil dari file `.env` yang tidak di-commit ke Git.
class CloudinaryConfig {
  CloudinaryConfig._();

  static const String uploadFolder = 'gudangku_products';

  /// Memuat file `.env` secara aman agar aplikasi tetap berjalan
  /// secara offline-first meskipun `.env` belum dikonfigurasi.
  static Future<void> init() async {
    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {
      // Abaikan jika file .env belum tersedia; aplikasi tetap berjalan lokal.
    }
  }

  static String get cloudName {
    if (!dotenv.isInitialized) return '';
    return (dotenv.env['CLOUDINARY_CLOUD_NAME'] ?? '').trim();
  }

  static String get uploadPreset {
    if (!dotenv.isInitialized) return '';
    return (dotenv.env['CLOUDINARY_UPLOAD_PRESET'] ?? '').trim();
  }

  static bool get isConfigured =>
      cloudName.isNotEmpty && uploadPreset.isNotEmpty;

  static Uri get uploadEndpoint => Uri.parse(
        'https://api.cloudinary.com/v1_1/$cloudName/image/upload',
      );
}
