import 'dart:io';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/utils/date_formatter.dart';
import '../../core/utils/unit_converter.dart';
import '../repositories/product_repository.dart';
import '../repositories/stock_repository.dart';

/// Layanan ekspor laporan inventaris & kartu stok Gudangku ke PDF dan CSV (Excel).
class ReportExportService {
  ReportExportService({
    ProductRepository? productRepository,
    StockRepository? stockRepository,
    Future<Directory> Function()? exportDirProvider,
  })  : _productRepository = productRepository ?? ProductRepository(),
        _stockRepository = stockRepository ?? StockRepository(),
        _exportDirProvider = exportDirProvider ?? getTemporaryDirectory;

  final ProductRepository _productRepository;
  final StockRepository _stockRepository;
  final Future<Directory> Function() _exportDirProvider;

  /// Menghasilkan dokumen PDF (bytes) berisi ringkasan bulanan, tabel seluruh
  /// stok varian (layak + BS), dan ringkasan mutasi kartu stok bulan terpilih.
  Future<Uint8List> generateMonthlyStockPdfBytes({
    required int year,
    required int month,
  }) async {
    final products = await _productRepository.getProductsWithSummary(
      includeVariants: true,
    );
    final overview = await _productRepository.getInventoryOverview();
    final recap = await _stockRepository.getMonthlyRecap(
      year: year,
      month: month,
      topLimit: 5,
    );

    final startUtc =
        DateTime.utc(year, month, 1).subtract(const Duration(hours: 7));
    final endUtc = (month == 12
            ? DateTime.utc(year + 1, 1, 1)
            : DateTime.utc(year, month + 1, 1))
        .subtract(const Duration(hours: 7, milliseconds: 1));
    final movements = await _stockRepository.getStockMovements(
      startDate: startUtc,
      endDate: endUtc,
    );

    final periodLabel = DateFormatter.formatMonthYear(
      DateTime.utc(year, month, 15),
    );
    final printedAt = DateFormatter.formatDateTimeWib(DateTime.now());

    final doc = pw.Document(
      title: 'Laporan Stok Gudangku - $periodLabel',
      author: 'Gudangku',
    );

    final variantRows = <List<String>>[];
    var rowNum = 1;
    for (final item in products) {
      for (final v in item.variants) {
        final status = v.isOutOfStock
            ? 'Habis'
            : (v.isLowStock ? 'Menipis' : 'Aman');
        variantRows.add([
          '${rowNum++}',
          v.sku,
          item.product.name,
          '${v.colorName} (${v.size})',
          v.rackLocation ?? '-',
          UnitConverter.formatNumber(v.currentStock),
          UnitConverter.formatNumber(v.defectStock),
          '${v.minStock}',
          status,
        ]);
      }
    }

    final movementRows = <List<String>>[];
    for (final detail in movements) {
      final m = detail.movement;
      final sign = m.qtyChange >= 0 ? '+' : '-';
      movementRows.add([
        DateFormatter.formatDateTimeWib(m.createdAt),
        detail.sku,
        '${detail.productName} - ${detail.colorName}',
        m.type.value,
        '${m.unitQty} ${m.unitInput.label}',
        '$sign${m.qtyChange.abs()} pcs',
        '${m.stockBefore} -> ${m.stockAfter}',
        m.note ?? '-',
      ]);
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'GUDANGKU - Laporan Stok & Kartu Stok',
                      style: pw.TextStyle(
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      'Periode: $periodLabel',
                      style: const pw.TextStyle(
                        fontSize: 10,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
                pw.Text(
                  'Dicetak: $printedAt',
                  style: const pw.TextStyle(
                    fontSize: 9,
                    color: PdfColors.grey600,
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Divider(color: PdfColors.grey300, thickness: 0.8),
            pw.SizedBox(height: 8),
          ],
        ),
        footer: (context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Halaman ${context.pageNumber} dari ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
          ),
        ),
        build: (context) => [
          // Ringkasan KPI
          pw.Row(
            children: [
              _pdfMetricBox(
                'Total Model / Varian',
                '${overview.totalProducts} / ${overview.totalVariants}',
              ),
              pw.SizedBox(width: 8),
              _pdfMetricBox(
                'Stok Layak Aktif',
                UnitConverter.formatPcs(overview.totalCurrentStockPcs),
              ),
              pw.SizedBox(width: 8),
              _pdfMetricBox(
                'Stok Cacat (BS)',
                UnitConverter.formatPcs(overview.totalDefectStockPcs),
              ),
              pw.SizedBox(width: 8),
              _pdfMetricBox(
                'Masuk / Keluar',
                '+${recap.totalInPcs} / -${recap.totalOutPcs}',
              ),
            ],
          ),
          pw.SizedBox(height: 16),

          // Tabel 1: Stok Varian
          pw.Text(
            '1. Rekap Stok Seluruh Varian',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          if (variantRows.isEmpty)
            pw.Text(
              'Belum ada data varian produk aktif.',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
            )
          else
            pw.TableHelper.fromTextArray(
              headers: const [
                'No',
                'SKU',
                'Produk',
                'Warna & Ukuran',
                'Rak',
                'Layak',
                'BS',
                'Min',
                'Status',
              ],
              data: variantRows,
              headerStyle: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColor.fromInt(0xFF18181B),
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 5,
                vertical: 4,
              ),
              oddRowDecoration: const pw.BoxDecoration(
                color: PdfColor.fromInt(0xFFF3F4F6),
              ),
            ),

          pw.SizedBox(height: 18),

          // Tabel 2: Mutasi Bulanan
          pw.Text(
            '2. Riwayat Kartu Stok ($periodLabel)',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          if (movementRows.isEmpty)
            pw.Text(
              'Belum ada transaksi mutasi pada periode $periodLabel.',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
            )
          else
            pw.TableHelper.fromTextArray(
              headers: const [
                'Waktu WIB',
                'SKU',
                'Produk & Warna',
                'Tipe',
                'Input',
                'Delta',
                'Stok',
                'Catatan',
              ],
              data: movementRows,
              headerStyle: pw.TextStyle(
                fontSize: 8,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColor.fromInt(0xFF18181B),
              ),
              cellStyle: const pw.TextStyle(fontSize: 8),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 4,
                vertical: 4,
              ),
              oddRowDecoration: const pw.BoxDecoration(
                color: PdfColor.fromInt(0xFFF3F4F6),
              ),
            ),
        ],
      ),
    );

    return doc.save();
  }

  /// Menghasilkan string CSV (format Excel UTF-8 BOM) berisi daftar stok varian
  /// lengkap dan kartu stok bulan berjalan.
  Future<String> generateStockAndLedgerCsv({
    required int year,
    required int month,
  }) async {
    final products = await _productRepository.getProductsWithSummary(
      includeVariants: true,
    );
    final startUtc =
        DateTime.utc(year, month, 1).subtract(const Duration(hours: 7));
    final endUtc = (month == 12
            ? DateTime.utc(year + 1, 1, 1)
            : DateTime.utc(year, month + 1, 1))
        .subtract(const Duration(hours: 7, milliseconds: 1));
    final movements = await _stockRepository.getStockMovements(
      startDate: startUtc,
      endDate: endUtc,
    );

    final periodLabel = DateFormatter.formatMonthYear(
      DateTime.utc(year, month, 15),
    );

    final rows = <List<dynamic>>[
      ['LAPORAN REKAP STOK GUDANGKU', periodLabel],
      [
        'SKU',
        'Nama Produk',
        'Kategori',
        'Bahan',
        'Warna',
        'Ukuran',
        'Lokasi Rak',
        'Stok Layak (Pcs)',
        'Stok BS (Pcs)',
        'Min Stok',
        'Status',
      ],
    ];

    for (final item in products) {
      for (final v in item.variants) {
        final status = v.isOutOfStock
            ? 'Habis'
            : (v.isLowStock ? 'Menipis' : 'Aman');
        rows.add([
          v.sku,
          item.product.name,
          item.product.category,
          item.product.material ?? '-',
          v.colorName,
          v.size,
          v.rackLocation ?? '-',
          v.currentStock,
          v.defectStock,
          v.minStock,
          status,
        ]);
      }
    }

    rows.add([]);
    rows.add(['KARTU STOK BULAN', periodLabel]);
    rows.add([
      'Waktu WIB',
      'Tipe',
      'SKU',
      'Nama Produk',
      'Warna',
      'Ukuran',
      'Satuan Input',
      'Qty Input',
      'Perubahan (Pcs)',
      'Stok Sebelum',
      'Stok Sesudah',
      'Catatan',
    ]);

    for (final detail in movements) {
      final m = detail.movement;
      rows.add([
        DateFormatter.formatDateTimeWib(m.createdAt),
        m.type.value,
        detail.sku,
        detail.productName,
        detail.colorName,
        detail.size,
        m.unitInput.code,
        m.unitQty,
        m.qtyChange,
        m.stockBefore,
        m.stockAfter,
        m.note ?? '',
      ]);
    }

    return excel.encode(rows);
  }

  /// Menyimpan file PDF ke direktori ekspor dan membukanya lewat share sheet.
  Future<File> exportAndSharePdf({
    required int year,
    required int month,
  }) async {
    final bytes = await generateMonthlyStockPdfBytes(year: year, month: month);
    final dir = await _exportDirProvider();
    final monthStr = month.toString().padLeft(2, '0');
    final fileName = 'gudangku_laporan_${year}_$monthStr.pdf';
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/pdf')],
        subject: 'Laporan Stok Gudangku ($monthStr/$year)',
        text: 'Terlampir laporan rekap stok dan kartu stok Gudangku.',
      ),
    );
    return file;
  }

  /// Membuka pratinjau cetak/simpan PDF langsung via paket `printing`.
  Future<void> printMonthlyPdf({
    required int year,
    required int month,
  }) async {
    final monthStr = month.toString().padLeft(2, '0');
    await Printing.layoutPdf(
      name: 'gudangku_laporan_${year}_$monthStr.pdf',
      onLayout: (_) => generateMonthlyStockPdfBytes(year: year, month: month),
    );
  }

  /// Menyimpan file CSV/Excel dan membagikannya via share sheet.
  Future<File> exportAndShareCsv({
    required int year,
    required int month,
  }) async {
    final csvContent = await generateStockAndLedgerCsv(
      year: year,
      month: month,
    );
    final dir = await _exportDirProvider();
    final monthStr = month.toString().padLeft(2, '0');
    final fileName = 'gudangku_stok_${year}_$monthStr.csv';
    final file = File(p.join(dir.path, fileName));
    await file.writeAsString(csvContent, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv')],
        subject: 'Data Stok & Kartu Stok Gudangku ($monthStr/$year)',
        text: 'Terlampir file CSV/Excel rekap stok dan kartu stok Gudangku.',
      ),
    );
    return file;
  }

  pw.Widget _pdfMetricBox(String label, String value) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(8),
        decoration: pw.BoxDecoration(
          color: const PdfColor.fromInt(0xFFF3F4F6),
          borderRadius: pw.BorderRadius.circular(6),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              label,
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
            ),
            pw.SizedBox(height: 3),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 10.5,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
