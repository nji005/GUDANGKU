import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/config/cloudinary_config.dart';
import '../../core/utils/date_formatter.dart';
import '../local/database_helper.dart';
import '../models/product_model.dart';

/// Hasil eksekusi sinkronisasi foto lokal (`PENDING`) ke Cloudinary.
class ImageSyncResult {
  const ImageSyncResult({
    required this.totalPending,
    required this.syncedCount,
    required this.failedCount,
    this.skippedOffline = false,
    this.skippedUnconfigured = false,
  });

  final int totalPending;
  final int syncedCount;
  final int failedCount;
  final bool skippedOffline;
  final bool skippedUnconfigured;

  int get remainingPending => totalPending - syncedCount;
}

/// Layanan penyimpanan foto hybrid (Offline-First lokal + Cloudinary Unsigned Preset).
///
/// Strategi sesuai `AGENTS.md`:
/// 1. Ambil & kompres foto (`maxWidth: 800`, `imageQuality: 70`).
/// 2. Simpan permanen ke `<appDocumentsDir>/product_images/<uuid>.jpg`.
/// 3. Hapus file lokal lama saat foto diganti agar memori HP tidak penuh.
/// 4. Upload ke Cloudinary saat online atau ketika tombol Sinkron ditekan.
class ImageStorageService {
  ImageStorageService({
    ImagePicker? imagePicker,
    http.Client? httpClient,
    Connectivity? connectivity,
    DatabaseHelper? databaseHelper,
    Uuid? uuid,
    Future<Directory> Function()? documentsDirProvider,
    String Function()? cloudNameProvider,
    String Function()? uploadPresetProvider,
  })  : _imagePicker = imagePicker ?? ImagePicker(),
        _httpClient = httpClient ?? http.Client(),
        _connectivity = connectivity ?? Connectivity(),
        _dbHelper = databaseHelper ?? DatabaseHelper.instance,
        _uuid = uuid ?? const Uuid(),
        _documentsDirProvider =
            documentsDirProvider ?? getApplicationDocumentsDirectory,
        _cloudNameProvider =
            cloudNameProvider ?? (() => CloudinaryConfig.cloudName),
        _uploadPresetProvider =
            uploadPresetProvider ?? (() => CloudinaryConfig.uploadPreset);

  static const double maxImageWidth = 800;
  static const int imageQuality = 70;
  static const String localFolderName = 'product_images';

  final ImagePicker _imagePicker;
  final http.Client _httpClient;
  final Connectivity _connectivity;
  final DatabaseHelper _dbHelper;
  final Uuid _uuid;
  final Future<Directory> Function() _documentsDirProvider;
  final String Function() _cloudNameProvider;
  final String Function() _uploadPresetProvider;

  bool get isCloudinaryConfigured =>
      _cloudNameProvider().trim().isNotEmpty &&
      _uploadPresetProvider().trim().isNotEmpty;

  /// Mengambil foto dari kamera/galeri dengan kompresi (`maxWidth: 800`, `quality: 70`),
  /// lalu menyimpannya secara permanen di `<appDocumentsDir>/product_images/<uuid>.jpg`.
  ///
  /// Jika [previousLocalPath] diisi, file lokal lama akan dibersihkan setelah
  /// file baru berhasil tersimpan.
  Future<String?> pickAndSaveLocalImage({
    required ImageSource source,
    String? previousLocalPath,
  }) async {
    final pickedFile = await _imagePicker.pickImage(
      source: source,
      maxWidth: maxImageWidth,
      imageQuality: imageQuality,
    );
    if (pickedFile == null) return null;

    return saveFileToLocalStorage(
      sourceFilePath: pickedFile.path,
      previousLocalPath: previousLocalPath,
    );
  }

  /// Menyalin file foto ke direktori permanen `<appDocumentsDir>/product_images/<uuid>.jpg`
  /// dan menghapus [previousLocalPath] jika ada.
  Future<String> saveFileToLocalStorage({
    required String sourceFilePath,
    String? previousLocalPath,
  }) async {
    final imagesDir = await _ensureImagesDirectory();
    final ext = _resolveExtension(sourceFilePath);
    final fileName = '${_uuid.v4()}$ext';
    final destinationPath = p.join(imagesDir.path, fileName);

    final sourceFile = File(sourceFilePath);
    await sourceFile.copy(destinationPath);

    if (previousLocalPath != null &&
        previousLocalPath.trim().isNotEmpty &&
        previousLocalPath != destinationPath) {
      await deleteLocalImage(previousLocalPath);
    }

    return destinationPath;
  }

  /// Menghapus file foto lokal di disk secara aman.
  Future<bool> deleteLocalImage(String? localPath) async {
    if (localPath == null || localPath.trim().isEmpty) return false;
    try {
      final file = File(localPath);
      if (await file.exists()) {
        await file.delete();
        return true;
      }
    } catch (_) {
      // Abaikan error I/O saat cleanup agar tidak menghambat alur pengguna.
    }
    return false;
  }

  /// Mengunggah satu file lokal ke Cloudinary via Unsigned Upload Preset.
  /// Mengembalikan `secure_url` jika berhasil, atau `null` jika gagal / belum dikonfigurasi.
  Future<String?> uploadToCloudinary(String localFilePath) async {
    final cloudName = _cloudNameProvider().trim();
    final uploadPreset = _uploadPresetProvider().trim();
    if (cloudName.isEmpty || uploadPreset.isEmpty) {
      return null;
    }

    final file = File(localFilePath);
    if (!await file.exists()) {
      return null;
    }

    final endpoint = Uri.parse(
      'https://api.cloudinary.com/v1_1/$cloudName/image/upload',
    );

    try {
      final request = http.MultipartRequest('POST', endpoint)
        ..fields['upload_preset'] = uploadPreset
        ..fields['folder'] = CloudinaryConfig.uploadFolder
        ..files.add(await http.MultipartFile.fromPath('file', file.path));

      final streamedResponse = await _httpClient.send(request);
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          final secureUrl = decoded['secure_url'] as String?;
          if (secureUrl != null && secureUrl.isNotEmpty) {
            return secureUrl;
          }
        }
      }
    } catch (_) {
      // Biarkan status tetap PENDING untuk dicoba ulang saat jaringan stabil.
    }
    return null;
  }

  /// Mengecek apakah perangkat terhubung ke jaringan internet.
  Future<bool> isOnline() async {
    try {
      final results = await _connectivity.checkConnectivity();
      return results.any((result) => result != ConnectivityResult.none);
    } catch (_) {
      return false;
    }
  }

  /// Menghitung jumlah foto produk & varian yang masih berstatus `PENDING`.
  Future<int> countPendingImages() async {
    final db = await _dbHelper.database;

    final productRows = await db.rawQuery('''
      SELECT COUNT(*) AS cnt
      FROM ${DatabaseHelper.tableProducts}
      WHERE image_sync_status = ?
        AND local_image_path IS NOT NULL
        AND local_image_path != ''
    ''', [ImageSyncStatus.pending.value]);

    final variantRows = await db.rawQuery('''
      SELECT COUNT(*) AS cnt
      FROM ${DatabaseHelper.tableProductVariants}
      WHERE image_sync_status = ?
        AND local_image_path IS NOT NULL
        AND local_image_path != ''
    ''', [ImageSyncStatus.pending.value]);

    final pCount = (productRows.first['cnt'] as int?) ?? 0;
    final vCount = (variantRows.first['cnt'] as int?) ?? 0;
    return pCount + vCount;
  }

  /// Mengunggah seluruh baris foto berstatus `PENDING` di tabel `products`
  /// dan `product_variants` ke Cloudinary saat perangkat online.
  Future<ImageSyncResult> syncPendingImages() async {
    final db = await _dbHelper.database;

    final pendingProducts = await db.query(
      DatabaseHelper.tableProducts,
      columns: ['id', 'local_image_path'],
      where: "image_sync_status = ? AND local_image_path IS NOT NULL AND local_image_path != ''",
      whereArgs: [ImageSyncStatus.pending.value],
    );

    final pendingVariants = await db.query(
      DatabaseHelper.tableProductVariants,
      columns: ['id', 'local_image_path'],
      where: "image_sync_status = ? AND local_image_path IS NOT NULL AND local_image_path != ''",
      whereArgs: [ImageSyncStatus.pending.value],
    );

    final totalPending = pendingProducts.length + pendingVariants.length;
    if (totalPending == 0) {
      return const ImageSyncResult(
        totalPending: 0,
        syncedCount: 0,
        failedCount: 0,
      );
    }

    if (!isCloudinaryConfigured) {
      return ImageSyncResult(
        totalPending: totalPending,
        syncedCount: 0,
        failedCount: 0,
        skippedUnconfigured: true,
      );
    }

    if (!await isOnline()) {
      return ImageSyncResult(
        totalPending: totalPending,
        syncedCount: 0,
        failedCount: 0,
        skippedOffline: true,
      );
    }

    var syncedCount = 0;
    var failedCount = 0;

    for (final row in pendingProducts) {
      final id = row['id'] as String;
      final localPath = row['local_image_path'] as String;
      final secureUrl = await uploadToCloudinary(localPath);
      if (secureUrl != null) {
        await db.update(
          DatabaseHelper.tableProducts,
          {
            'remote_image_url': secureUrl,
            'image_sync_status': ImageSyncStatus.synced.value,
            'updated_at': DateFormatter.toIsoString(DateTime.now().toUtc()),
          },
          where: 'id = ?',
          whereArgs: [id],
        );
        syncedCount++;
      } else {
        failedCount++;
      }
    }

    for (final row in pendingVariants) {
      final id = row['id'] as String;
      final localPath = row['local_image_path'] as String;
      final secureUrl = await uploadToCloudinary(localPath);
      if (secureUrl != null) {
        await db.update(
          DatabaseHelper.tableProductVariants,
          {
            'remote_image_url': secureUrl,
            'image_sync_status': ImageSyncStatus.synced.value,
            'updated_at': DateFormatter.toIsoString(DateTime.now().toUtc()),
          },
          where: 'id = ?',
          whereArgs: [id],
        );
        syncedCount++;
      } else {
        failedCount++;
      }
    }

    return ImageSyncResult(
      totalPending: totalPending,
      syncedCount: syncedCount,
      failedCount: failedCount,
    );
  }

  Future<Directory> _ensureImagesDirectory() async {
    final docsDir = await _documentsDirProvider();
    final imagesDir = Directory(p.join(docsDir.path, localFolderName));
    if (!await imagesDir.exists()) {
      await imagesDir.create(recursive: true);
    }
    return imagesDir;
  }

  String _resolveExtension(String sourcePath) {
    final ext = p.extension(sourcePath).toLowerCase();
    if (ext == '.jpg' || ext == '.jpeg' || ext == '.png' || ext == '.webp') {
      return ext;
    }
    return '.jpg';
  }
}
