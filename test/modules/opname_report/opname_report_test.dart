import 'dart:io';

// GetX 4.x uses package:flutter/material.dart internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gudangku/core/constants/app_units.dart';
import 'package:gudangku/core/routes/app_pages.dart';
import 'package:gudangku/core/theme/app_theme.dart';
import 'package:gudangku/data/local/database_helper.dart';
import 'package:gudangku/data/models/stock_movement_model.dart';
import 'package:gudangku/data/repositories/product_repository.dart';
import 'package:gudangku/data/repositories/stock_repository.dart';
import 'package:gudangku/data/services/image_storage_service.dart';
import 'package:gudangku/data/services/report_export_service.dart';
import 'package:gudangku/modules/opname_report/controllers/opname_report_controller.dart';
import 'package:gudangku/modules/opname_report/controllers/stock_opname_controller.dart';
import 'package:gudangku/modules/opname_report/views/opname_report_view.dart';
import 'package:gudangku/modules/opname_report/views/stock_opname_view.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  late ProductRepository productRepo;
  late StockRepository stockRepo;
  late ReportExportService exportService;

  setUp(() async {
    Get.reset();
    await DatabaseHelper.instance.openAtPath(
      inMemoryDatabasePath,
      singleInstance: false,
    );
    productRepo = ProductRepository();
    stockRepo = StockRepository();
    exportService = ReportExportService(
      productRepository: productRepo,
      stockRepository: stockRepo,
      exportDirProvider: () async => Directory.systemTemp,
    );
    Get.put<ProductRepository>(productRepo);
    Get.put<StockRepository>(stockRepo);
    Get.put<ReportExportService>(exportService);
    Get.put<ImageStorageService>(
      ImageStorageService(
        cloudNameProvider: () => '',
        uploadPresetProvider: () => '',
      ),
    );
  });

  tearDown(() async {
    Get.reset();
    await DatabaseHelper.instance.close();
  });

  void setMobile390Viewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  test('ReportExportService menghasilkan PDF bytes dan CSV Excel valid',
      () async {
    final product = await productRepo.createProduct(
      name: 'Mukena Silk Premium',
      category: 'Mukena',
      material: 'Armani Silk',
    );
    final vHitam = await productRepo.createVariant(
      productId: product.id,
      sku: 'MKN-SLK-HTM-JMB',
      colorName: 'Hitam',
      colorHex: '#18181B',
      size: 'Jumbo',
      initialStock: 20,
      rackLocation: 'Rak B-02',
    );
    await stockRepo.recordMovement(
      type: MovementType.stockOut,
      timestamp: DateTime.utc(2026, 12, 10, 5),
      item: BatchStockMovementItem(
        variantId: vHitam.id,
        unitInput: StockUnit.lusin,
        unitQty: 1,
        note: 'Order Shopee',
      ),
    );

    final pdfBytes = await exportService.generateMonthlyStockPdfBytes(
      year: 2026,
      month: 12,
    );
    expect(pdfBytes.length, greaterThan(500));
    // PDF header magic bytes: %PDF
    expect(String.fromCharCodes(pdfBytes.take(4)), '%PDF');

    final csvContent = await exportService.generateStockAndLedgerCsv(
      year: 2026,
      month: 12,
    );
    expect(csvContent, contains('MKN-SLK-HTM-JMB'));
    expect(csvContent, contains('Mukena Silk Premium'));
    expect(csvContent, contains('Order Shopee'));
    expect(csvContent, contains('LUSIN'));
  });

  testWidgets(
    'OpnameReportView tampil rapi di lebar 390px, menampilkan top warna, dan menangani .env kosong dengan aman',
    (WidgetTester tester) async {
      setMobile390Viewport(tester);

      final decDate = DateTime.utc(2026, 12, 15, 5, 0);
      await tester.runAsync(() async {
        final product = await productRepo.createProduct(
          name: 'Pashmina Ceruty',
          category: 'Pashmina',
        );
        final vHitam = await productRepo.createVariant(
          productId: product.id,
          sku: 'PSH-CRT-HTM-ALL',
          colorName: 'Hitam',
          colorHex: '#18181B',
        );
        final vSage = await productRepo.createVariant(
          productId: product.id,
          sku: 'PSH-CRT-SGE-ALL',
          colorName: 'Sage Green',
          colorHex: '#9CAF88',
        );

        await stockRepo.recordBatchMovement(
          type: MovementType.stockIn,
          timestamp: decDate,
          items: [
            BatchStockMovementItem(
              variantId: vHitam.id,
              unitInput: StockUnit.kodi,
              unitQty: 3, // 60 pcs
            ),
            BatchStockMovementItem(
              variantId: vSage.id,
              unitInput: StockUnit.kodi,
              unitQty: 2, // 40 pcs
            ),
          ],
        );

        await stockRepo.recordBatchMovement(
          type: MovementType.stockOut,
          timestamp: decDate.add(const Duration(hours: 2)),
          items: [
            BatchStockMovementItem(
              variantId: vHitam.id,
              unitInput: StockUnit.kodi,
              unitQty: 1, // 20 pcs
            ),
            BatchStockMovementItem(
              variantId: vSage.id,
              unitInput: StockUnit.lusin,
              unitQty: 1, // 12 pcs
            ),
          ],
        );
      });

      final controller = Get.put<OpnameReportController>(
        OpnameReportController(initialDate: decDate),
      );

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const OpnameReportView(),
          getPages: AppPages.routes,
        ),
      );
      await tester.runAsync(controller.loadReport);
      await tester.pump();

      expect(find.text('Laporan & Opname'), findsOneWidget);
      expect(find.text('Backup Cloud Belum Aktif'), findsOneWidget);
      expect(find.text('Mulai Stock Opname'), findsOneWidget);
      expect(find.text('Hitung Fisik Sekarang'), findsOneWidget);
      expect(find.text('Rekap Bulan Desember 2026'), findsOneWidget);
      expect(find.text('+100 pcs'), findsOneWidget);
      expect(find.text('-32 pcs'), findsOneWidget);
      expect(find.text('Hitam'), findsOneWidget);
      expect(find.text('20 pcs keluar'), findsOneWidget);
      expect(find.text('Sage Green'), findsOneWidget);
      expect(find.text('12 pcs keluar'), findsOneWidget);
      expect(find.text('Ekspor PDF'), findsOneWidget);
      expect(find.text('Ekspor CSV/Excel'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Pastikan sync saat .env kosong tidak crash dan memberi pesan aman.
      final syncResult = await tester.runAsync(controller.syncPendingImages);
      expect(syncResult?.success, isFalse);
      expect(syncResult?.message, contains('.env'));
    },
  );

  testWidgets(
    'StockOpnameView menghitung selisih fisik real-time dan menyimpan mutasi ADJUST secara atomik di 390px',
    (WidgetTester tester) async {
      setMobile390Viewport(tester);

      late String vHitamId;
      late String vMoccaId;

      await tester.runAsync(() async {
        final product = await productRepo.createProduct(
          name: 'Bella Square',
          category: 'Segiempat',
        );
        final vHitam = await productRepo.createVariant(
          productId: product.id,
          sku: 'SGE-BLQ-HTM-110',
          colorName: 'Hitam',
          colorHex: '#18181B',
          initialStock: 20,
          rackLocation: 'Rak A-01',
        );
        final vMocca = await productRepo.createVariant(
          productId: product.id,
          sku: 'SGE-BLQ-MCA-110',
          colorName: 'Mocca',
          colorHex: '#967969',
          initialStock: 10,
          rackLocation: 'Rak A-02',
        );
        vHitamId = vHitam.id;
        vMoccaId = vMocca.id;
      });

      final controller =
          Get.put<StockOpnameController>(StockOpnameController());

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const StockOpnameView(),
        ),
      );
      await tester.runAsync(controller.loadInventory);
      await tester.pump();

      expect(find.text('Stock Opname'), findsOneWidget);
      expect(find.text('Semua Rak'), findsOneWidget);
      expect(find.text('Rak A-01'), findsOneWidget);
      expect(find.text('Rak A-02'), findsOneWidget);

      // Kurangi Hitam 2 pcs (20 -> 18, selisih -2 pcs) & tambah Mocca 1 pcs (10 -> 11, selisih +1 pcs)
      await tester.tap(find.byKey(Key('opname_dec_$vHitamId')));
      await tester.tap(find.byKey(Key('opname_dec_$vHitamId')));
      await tester.tap(find.byKey(Key('opname_inc_$vMoccaId')));
      await tester.pump();

      expect(find.text('-2 pcs'), findsOneWidget);
      expect(find.text('+1 pcs'), findsOneWidget);
      expect(find.text('Disesuaikan: 2 Varian'), findsOneWidget);
      expect(find.text('Selisih -1 pcs'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final saveResult = await tester.runAsync(controller.saveOpname);
      expect(saveResult?.success, isTrue);

      await tester.runAsync(() async {
        final afterHitam = await productRepo.getVariantById(vHitamId);
        final afterMocca = await productRepo.getVariantById(vMoccaId);
        expect(afterHitam?.currentStock, 18);
        expect(afterMocca?.currentStock, 11);

        final adjustMoves = await stockRepo.getStockMovements(
          type: MovementType.adjust,
        );
        expect(adjustMoves.length, 2);
      });
    },
  );
}
