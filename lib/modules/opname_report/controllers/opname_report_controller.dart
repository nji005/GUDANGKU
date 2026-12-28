import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../data/repositories/stock_repository.dart';
import '../../../data/services/image_storage_service.dart';
import '../../../data/services/report_export_service.dart';

/// Hasil aksi sinkronisasi / ekspor untuk ditampilkan sebagai pesan UI.
class ReportActionResult {
  const ReportActionResult({
    required this.success,
    required this.message,
  });

  final bool success;
  final String message;
}

/// Controller untuk layar Laporan & Stock Opname (`OpnameReportView`).
class OpnameReportController extends GetxController {
  OpnameReportController({
    StockRepository? stockRepository,
    ImageStorageService? imageStorageService,
    ReportExportService? reportExportService,
    DateTime? initialDate,
  })  : _stockRepository = stockRepository ?? Get.find<StockRepository>(),
        _imageStorageService =
            imageStorageService ?? Get.find<ImageStorageService>(),
        _reportExportService =
            reportExportService ?? Get.find<ReportExportService>() {
    final base = DateFormatter.toWib(initialDate ?? DateTime.now());
    selectedYear.value = base.year;
    selectedMonth.value = base.month;
    monthlyRecap.value = MonthlyStockRecap(
      year: base.year,
      month: base.month,
      totalInPcs: 0,
      totalOutPcs: 0,
      totalAdjustNetPcs: 0,
      totalToDefectPcs: 0,
      totalDefectOutPcs: 0,
      movementCount: 0,
      topSellingColors: const [],
      topSellingProducts: const [],
    );
  }

  final StockRepository _stockRepository;
  final ImageStorageService _imageStorageService;
  final ReportExportService _reportExportService;

  final RxInt selectedYear = 2026.obs;
  final RxInt selectedMonth = 1.obs;

  final Rx<MonthlyStockRecap> monthlyRecap = const MonthlyStockRecap(
    year: 2026,
    month: 1,
    totalInPcs: 0,
    totalOutPcs: 0,
    totalAdjustNetPcs: 0,
    totalToDefectPcs: 0,
    totalDefectOutPcs: 0,
    movementCount: 0,
    topSellingColors: [],
    topSellingProducts: [],
  ).obs;

  final RxInt pendingImageCount = 0.obs;
  final RxBool isCloudinaryConfigured = false.obs;
  final RxBool isSyncingImages = false.obs;
  final Rxn<DateTime> lastSyncAt = Rxn<DateTime>();

  final RxBool isExportingPdf = false.obs;
  final RxBool isExportingCsv = false.obs;
  final RxBool isLoading = false.obs;

  int _loadRequestId = 0;

  @override
  void onInit() {
    super.onInit();
    loadReport();
  }

  String get selectedMonthLabel {
    return DateFormatter.formatMonthYear(
      DateTime.utc(selectedYear.value, selectedMonth.value, 15),
    );
  }

  String get syncStatusTitle {
    if (!isCloudinaryConfigured.value) {
      return 'Backup Cloud Belum Aktif';
    }
    if (pendingImageCount.value > 0) {
      return '${pendingImageCount.value} Foto Menunggu Backup';
    }
    return 'Backup Data & Foto Aman';
  }

  String get syncStatusSubtitle {
    final pending = pendingImageCount.value;
    if (!isCloudinaryConfigured.value) {
      return 'Foto tersimpan aman di HP • $pending foto lokal belum di-backup';
    }
    final last = lastSyncAt.value;
    if (last == null) {
      return 'Belum disinkronkan • $pending foto tertunda';
    }
    final group = DateFormatter.formatGroupHeader(last);
    final time = DateFormatter.formatTimeWib(last);
    return 'Terakhir sinkron: $group, $time • $pending foto tertunda';
  }

  /// Memuat ulang rekap bulanan, top warna laris, dan status foto pending.
  Future<void> loadReport() async {
    final requestId = ++_loadRequestId;
    isLoading.value = true;
    try {
      isCloudinaryConfigured.value =
          _imageStorageService.isCloudinaryConfigured;
      final results = await Future.wait<dynamic>([
        _stockRepository.getMonthlyRecap(
          year: selectedYear.value,
          month: selectedMonth.value,
          topLimit: 5,
        ),
        _imageStorageService.countPendingImages(),
      ]);
      if (requestId != _loadRequestId) return;

      monthlyRecap.value = results[0] as MonthlyStockRecap;
      pendingImageCount.value = results[1] as int;
    } finally {
      if (requestId == _loadRequestId) {
        isLoading.value = false;
      }
    }
  }

  Future<void> previousMonth() async {
    if (selectedMonth.value == 1) {
      selectedMonth.value = 12;
      selectedYear.value = selectedYear.value - 1;
    } else {
      selectedMonth.value = selectedMonth.value - 1;
    }
    await loadReport();
  }

  Future<void> nextMonth() async {
    if (selectedMonth.value == 12) {
      selectedMonth.value = 1;
      selectedYear.value = selectedYear.value + 1;
    } else {
      selectedMonth.value = selectedMonth.value + 1;
    }
    await loadReport();
  }

  /// Menjalankan sinkronisasi foto lokal (`PENDING`) ke Cloudinary secara aman.
  Future<ReportActionResult> syncPendingImages() async {
    if (isSyncingImages.value) {
      return const ReportActionResult(
        success: false,
        message: 'Sinkronisasi sedang berjalan...',
      );
    }

    isSyncingImages.value = true;
    try {
      isCloudinaryConfigured.value =
          _imageStorageService.isCloudinaryConfigured;
      if (!isCloudinaryConfigured.value) {
        return const ReportActionResult(
          success: false,
          message:
              'Cloudinary belum dikonfigurasi. Isi CLOUDINARY_CLOUD_NAME dan CLOUDINARY_UPLOAD_PRESET di file .env terlebih dahulu.',
        );
      }

      final result = await _imageStorageService.syncPendingImages();
      pendingImageCount.value = await _imageStorageService.countPendingImages();

      if (result.skippedUnconfigured) {
        return const ReportActionResult(
          success: false,
          message:
              'Cloudinary belum dikonfigurasi. Periksa CLOUDINARY_CLOUD_NAME dan CLOUDINARY_UPLOAD_PRESET di file .env.',
        );
      }

      if (result.skippedOffline) {
        return const ReportActionResult(
          success: false,
          message:
              'Perangkat sedang offline. Foto tersimpan aman di HP dan dapat disinkronkan saat koneksi tersedia.',
        );
      }

      lastSyncAt.value = DateTime.now();

      if (result.totalPending == 0) {
        return const ReportActionResult(
          success: true,
          message: 'Semua foto produk sudah tersinkronisasi di Cloudinary.',
        );
      }

      if (result.failedCount > 0) {
        return ReportActionResult(
          success: result.syncedCount > 0,
          message:
              'Berhasil sinkron ${result.syncedCount} dari ${result.totalPending} foto (${result.failedCount} gagal, coba lagi saat sinyal stabil).',
        );
      }

      return ReportActionResult(
        success: true,
        message:
            'Berhasil menyinkronkan ${result.syncedCount} foto ke Cloudinary.',
      );
    } catch (error) {
      return ReportActionResult(
        success: false,
        message: 'Sinkronisasi foto gagal: $error',
      );
    } finally {
      isSyncingImages.value = false;
    }
  }

  /// Membuka layar Mode Stock Opname (Hitung Fisik).
  Future<void> openStockOpname() async {
    await Get.toNamed<dynamic>(AppRoutes.stockOpname);
    await loadReport();
  }

  /// Mengekspor & membagikan laporan bulanan dalam format PDF.
  Future<ReportActionResult> exportPdf() async {
    if (isExportingPdf.value) {
      return const ReportActionResult(
        success: false,
        message: 'Sedang menyiapkan file PDF...',
      );
    }

    isExportingPdf.value = true;
    try {
      final file = await _reportExportService.exportAndSharePdf(
        year: selectedYear.value,
        month: selectedMonth.value,
      );
      return ReportActionResult(
        success: true,
        message: 'Laporan PDF siap dibagikan (${file.uri.pathSegments.last}).',
      );
    } catch (error) {
      return ReportActionResult(
        success: false,
        message: 'Gagal mengekspor PDF: $error',
      );
    } finally {
      isExportingPdf.value = false;
    }
  }

  /// Mengekspor & membagikan rekap stok + kartu stok bulan berjalan dalam format CSV/Excel.
  Future<ReportActionResult> exportCsv() async {
    if (isExportingCsv.value) {
      return const ReportActionResult(
        success: false,
        message: 'Sedang menyiapkan file CSV...',
      );
    }

    isExportingCsv.value = true;
    try {
      final file = await _reportExportService.exportAndShareCsv(
        year: selectedYear.value,
        month: selectedMonth.value,
      );
      return ReportActionResult(
        success: true,
        message:
            'File CSV/Excel siap dibagikan (${file.uri.pathSegments.last}).',
      );
    } catch (error) {
      return ReportActionResult(
        success: false,
        message: 'Gagal mengekspor CSV: $error',
      );
    } finally {
      isExportingCsv.value = false;
    }
  }
}
