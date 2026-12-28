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
import 'package:gudangku/modules/dashboard/controllers/dashboard_controller.dart';
import 'package:gudangku/modules/dashboard/views/dashboard_view.dart';
import 'package:gudangku/modules/history/controllers/history_controller.dart';
import 'package:gudangku/modules/history/views/history_view.dart';
import 'package:gudangku/modules/products/controllers/products_controller.dart';
import 'package:gudangku/modules/quick_record/controllers/quick_record_controller.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  late ProductRepository productRepo;
  late StockRepository stockRepo;

  setUp(() async {
    Get.reset();
    await DatabaseHelper.instance.openAtPath(
      inMemoryDatabasePath,
      singleInstance: false,
    );
    productRepo = ProductRepository();
    stockRepo = StockRepository();
    Get.put<ProductRepository>(productRepo);
    Get.put<StockRepository>(stockRepo);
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

  testWidgets(
    'DashboardView menampilkan KPI real-time, aksi cepat, dan daftar stok menipis di 390px',
    (WidgetTester tester) async {
      setMobile390Viewport(tester);

      await tester.runAsync(() async {
        final p1 = await productRepo.createProduct(
          name: 'Paris Voal',
          category: 'Segiempat',
          material: 'Voal Ultrafine',
        );
        final vHitam = await productRepo.createVariant(
          productId: p1.id,
          sku: 'SGE-VOL-HTM-115',
          colorName: 'Hitam',
          colorHex: '#18181B',
          size: 'All Size',
          initialStock: 20,
          minStock: 10,
          rackLocation: 'Rak A-03',
        );

        // Keluar 12 pcs (1 Lusin) -> sisa 8, lalu pindah 4 pcs ke BS -> sisa layak 4 (menipis!), BS 4
        await stockRepo.recordMovement(
          type: MovementType.stockOut,
          item: BatchStockMovementItem(
            variantId: vHitam.id,
            unitInput: StockUnit.lusin,
            unitQty: 1,
            note: 'Order reseller',
          ),
        );
        await stockRepo.recordMovement(
          type: MovementType.toDefect,
          item: BatchStockMovementItem(
            variantId: vHitam.id,
            unitInput: StockUnit.pcs,
            unitQty: 4,
            note: 'Noda kain',
          ),
        );
      });

      final controller = Get.put<DashboardController>(DashboardController());

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const DashboardView(),
          getPages: AppPages.routes,
        ),
      );
      await tester.runAsync(controller.loadDashboard);
      await tester.pump();

      expect(find.text('Gudang Utama • Offline Siap'), findsOneWidget);
      expect(find.text('Ringkasan Gudang\nHari Ini'), findsOneWidget);
      expect(find.text('Barang Masuk'), findsOneWidget);
      expect(find.text('Barang Keluar'), findsOneWidget);

      // KPI values
      expect(find.text('Total Stok Aktif'), findsOneWidget);
      expect(find.text('1 Model'), findsOneWidget);
      expect(find.text('+20 pcs'), findsOneWidget);
      expect(find.text('-12 pcs'), findsOneWidget);
      expect(find.text('Stok Cacat (BS)'), findsOneWidget);

      // Low-stock alert
      expect(find.text('Stok Menipis • 1 Varian'), findsOneWidget);
      expect(find.text('Paris Voal — Hitam'), findsOneWidget);
      expect(find.text('Rak A-03 • Min 10'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'HistoryView mengelompokkan riwayat per tanggal, mendukung filter/cari, dan bersifat immutable di 390px',
    (WidgetTester tester) async {
      setMobile390Viewport(tester);

      final now = DateTime.now().toUtc();
      final yesterday = now.subtract(const Duration(days: 1));

      await tester.runAsync(() async {
        final product = await productRepo.createProduct(
          name: 'Pashmina Ceruty',
          category: 'Pashmina',
        );
        final variant = await productRepo.createVariant(
          productId: product.id,
          sku: 'PSH-CRT-HTM-ALL',
          colorName: 'Hitam',
          colorHex: '#18181B',
          initialStock: 0,
        );

        // Kemarin: Masuk 1 Kodi (+20 pcs: 0 -> 20)
        await stockRepo.recordMovement(
          type: MovementType.stockIn,
          timestamp: yesterday,
          item: BatchStockMovementItem(
            variantId: variant.id,
            unitInput: StockUnit.kodi,
            unitQty: 1,
            note: 'Konveksi Pak Budi',
          ),
        );

        // Hari ini: Keluar 1 Lusin (-12 pcs: 20 -> 8)
        await stockRepo.recordMovement(
          type: MovementType.stockOut,
          timestamp: now.subtract(const Duration(minutes: 20)),
          item: BatchStockMovementItem(
            variantId: variant.id,
            unitInput: StockUnit.lusin,
            unitQty: 1,
            note: 'Order Shopee',
          ),
        );

        // Hari ini: Pindah ke BS (-2 pcs: 8 -> 6)
        await stockRepo.recordMovement(
          type: MovementType.toDefect,
          timestamp: now.subtract(const Duration(minutes: 10)),
          item: BatchStockMovementItem(
            variantId: variant.id,
            unitInput: StockUnit.pcs,
            unitQty: 2,
            note: 'Jahitan lepas',
          ),
        );

        // Hari ini: Opname (-1 pcs: 6 -> 5)
        await stockRepo.recordMovement(
          type: MovementType.adjust,
          timestamp: now,
          item: BatchStockMovementItem.opnameAdjustment(
            variantId: variant.id,
            actualPhysicalStockPcs: 5,
            note: 'Opname Rak A-01',
          ),
        );
      });

      final controller = Get.put<HistoryController>(HistoryController());

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const HistoryView(),
        ),
      );
      await tester.runAsync(controller.loadMovements);
      await tester.pump();

      expect(find.text('Kartu Stok'), findsOneWidget);
      expect(find.textContaining('HARI INI •'), findsOneWidget);
      expect(find.textContaining('KEMARIN •'), findsOneWidget);
      expect(find.text('-12 pcs'), findsOneWidget);
      expect(find.text('-1 Lusin'), findsOneWidget);
      expect(find.text('20 → 8'), findsOneWidget);
      expect(find.text('Opname'), findsWidgets);

      // Pastikan TIDAK ADA tombol edit/hapus pada kartu stok (immutable ledger).
      expect(find.byIcon(Icons.edit_outlined), findsNothing);
      expect(find.byIcon(Icons.delete_outline_rounded), findsNothing);
      expect(find.text('Hapus'), findsNothing);
      expect(tester.takeException(), isNull);

      // Filter Cacat (BS)
      await tester.runAsync(() => controller.selectFilter(HistoryFilter.defect));
      await tester.pump();

      expect(find.text('Jahitan lepas'), findsOneWidget);
      expect(find.text('Order Shopee'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Transaksi Catat Cepat memperbarui Beranda, Katalog, dan Riwayat secara reaktif',
    (WidgetTester tester) async {
      late String productId;
      late String variantId;

      await tester.runAsync(() async {
        final product = await productRepo.createProduct(
          name: 'Mukena Silk Premium',
          category: 'Mukena',
        );
        productId = product.id;
        final variant = await productRepo.createVariant(
          productId: product.id,
          sku: 'MKN-SLK-SGE-JMB',
          colorName: 'Sage Green',
          colorHex: '#9CAF88',
          size: 'Jumbo',
          initialStock: 10,
        );
        variantId = variant.id;
      });

      final dashboardCtrl = Get.put<DashboardController>(DashboardController());
      final productsCtrl = Get.put<ProductsController>(ProductsController());
      final historyCtrl = Get.put<HistoryController>(HistoryController());

      await tester.runAsync(() async {
        await dashboardCtrl.loadDashboard();
        await productsCtrl.loadProducts();
        await historyCtrl.loadMovements();
      });

      expect(dashboardCtrl.overview.value.totalCurrentStockPcs, 10);
      expect(productsCtrl.products.first.totalCurrentStock, 10);
      expect(historyCtrl.movements.length, 1);

      // Catat barang masuk 2 Kodi (+40 pcs) via QuickRecordController
      final quickCtrl = Get.put<QuickRecordController>(
        QuickRecordController(initialProductId: productId),
      );
      await tester.runAsync(quickCtrl.loadProducts);
      quickCtrl.setMovementType(MovementType.stockIn);
      quickCtrl.setUnit(StockUnit.kodi);
      quickCtrl.setQuantity(variantId, 2);
      quickCtrl.noteController.text = 'Restok konveksi';

      final result = await tester.runAsync(quickCtrl.submitTransaction);
      expect(result?.success, isTrue);

      // Verifikasi seluruh tab langsung ter-update!
      expect(dashboardCtrl.overview.value.totalCurrentStockPcs, 50);
      expect(dashboardCtrl.todaySummary.value.totalInPcs, 50);
      expect(productsCtrl.products.first.totalCurrentStock, 50);
      expect(historyCtrl.movements.length, 2);
      expect(historyCtrl.movements.first.movement.qtyChange, 40);
      expect(historyCtrl.movements.first.movement.unitInput, StockUnit.kodi);
      expect(historyCtrl.movements.first.movement.unitQty, 2);
    },
  );
}
