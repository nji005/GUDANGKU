// GetX 4.x uses package:flutter/material.dart internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gudangku/core/constants/app_units.dart';
import 'package:gudangku/core/theme/app_theme.dart';
import 'package:gudangku/data/local/database_helper.dart';
import 'package:gudangku/data/models/stock_movement_model.dart';
import 'package:gudangku/data/repositories/product_repository.dart';
import 'package:gudangku/data/repositories/stock_repository.dart';
import 'package:gudangku/modules/products/controllers/products_controller.dart';
import 'package:gudangku/modules/quick_record/controllers/quick_record_controller.dart';
import 'package:gudangku/modules/quick_record/views/quick_record_view.dart';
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
    'QuickRecordView batch IN dengan Kodi menampilkan live preview, menyimpan atomik, dan refresh katalog di 390px',
    (WidgetTester tester) async {
      setMobile390Viewport(tester);

      late String productId;
      late String vHitamId;
      late String vSageId;

      await tester.runAsync(() async {
        final product = await productRepo.createProduct(
          name: 'Pashmina Ceruty Babydoll',
          category: 'Pashmina',
          material: 'Ceruty Babydoll',
        );
        productId = product.id;

        final vHitam = await productRepo.createVariant(
          productId: product.id,
          sku: 'PSH-CRT-HTM-ALL',
          colorName: 'Hitam',
          colorHex: '#18181B',
          initialStock: 10,
          rackLocation: 'Rak A-01',
        );
        final vSage = await productRepo.createVariant(
          productId: product.id,
          sku: 'PSH-CRT-SGE-ALL',
          colorName: 'Sage Green',
          colorHex: '#9CAF88',
          initialStock: 5,
          rackLocation: 'Rak A-01',
        );
        vHitamId = vHitam.id;
        vSageId = vSage.id;
      });

      final productsCtrl = Get.put<ProductsController>(ProductsController());
      await tester.runAsync(productsCtrl.loadProducts);

      final controller = Get.put<QuickRecordController>(
        QuickRecordController(initialProductId: productId),
      );

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const QuickRecordView(),
        ),
      );
      await tester.runAsync(controller.loadProducts);
      await tester.pump();

      expect(find.text('Catat Stok Cepat'), findsOneWidget);
      expect(find.text('Pashmina Ceruty Babydoll'), findsOneWidget);
      expect(find.text('Pcs (1)'), findsOneWidget);
      expect(find.text('Lusin (12)'), findsOneWidget);
      expect(find.text('Kodi (20)'), findsOneWidget);

      // Pilih satuan Kodi (20)
      await tester.tap(find.text('Kodi (20)'));
      await tester.pump();

      // Hitam +2 Kodi (+40 pcs), Sage Green +1 Kodi (+20 pcs)
      await tester.tap(find.byKey(Key('stepper_inc_$vHitamId')));
      await tester.tap(find.byKey(Key('stepper_inc_$vHitamId')));
      await tester.tap(find.byKey(Key('stepper_inc_$vSageId')));
      await tester.pump();

      expect(find.text('+40 pcs'), findsOneWidget);
      expect(find.text('+20 pcs'), findsOneWidget);
      expect(find.text('Total Tambahan: 2 Warna'), findsOneWidget);
      expect(find.text('+60 pcs (3 Kodi)'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Simpan transaksi secara atomik
      final result = await tester.runAsync(controller.submitTransaction);
      expect(result?.success, isTrue);

      await tester.runAsync(() async {
        final updatedHitam = await productRepo.getVariantById(vHitamId);
        final updatedSage = await productRepo.getVariantById(vSageId);
        expect(updatedHitam?.currentStock, 50);
        expect(updatedSage?.currentStock, 25);

        final movements = await stockRepo.getStockMovements(
          type: MovementType.stockIn,
        );
        // 2 stok awal + 2 batch baru
        expect(movements.length, 4);
        final kodiMoves =
            movements.where((m) => m.movement.unitInput == StockUnit.kodi);
        expect(kodiMoves.length, 2);
      });

      // Pastikan ProductsController ikut ter-refresh secara reaktif (50 + 25 = 75)
      expect(productsCtrl.products.first.totalCurrentStock, 75);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'QuickRecordView batch OUT menolak & rollback jika salah satu warna stoknya kurang',
    (WidgetTester tester) async {
      setMobile390Viewport(tester);

      late String productId;
      late String vCukupId;
      late String vKurangId;

      await tester.runAsync(() async {
        final product = await productRepo.createProduct(
          name: 'Segiempat Voal',
          category: 'Segiempat',
        );
        productId = product.id;

        final vCukup = await productRepo.createVariant(
          productId: product.id,
          sku: 'SGE-VOL-HTM-115',
          colorName: 'Hitam',
          colorHex: '#18181B',
          initialStock: 20,
        );
        final vKurang = await productRepo.createVariant(
          productId: product.id,
          sku: 'SGE-VOL-MCA-115',
          colorName: 'Mocca',
          colorHex: '#967969',
          initialStock: 5,
        );
        vCukupId = vCukup.id;
        vKurangId = vKurang.id;
      });

      final controller = Get.put<QuickRecordController>(
        QuickRecordController(
          initialProductId: productId,
          initialType: MovementType.stockOut,
        ),
      );

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const QuickRecordView(),
        ),
      );
      await tester.runAsync(controller.loadProducts);
      await tester.pump();

      // Pilih Lusin (12): Hitam 1 lusin (valid), Mocca 1 lusin (kurang, stok hanya 5)
      await tester.tap(find.text('Lusin (12)'));
      await tester.pump();
      await tester.tap(find.byKey(Key('stepper_inc_$vCukupId')));
      await tester.tap(find.byKey(Key('stepper_inc_$vKurangId')));
      await tester.pump();

      expect(find.text('-12 pcs (Stok kurang!)'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final result = await tester.runAsync(controller.submitTransaction);
      expect(result?.success, isFalse);
      expect(result?.message, contains('Stok tidak cukup'));

      // Pastikan ROLLBACK: Hitam tetap 20 pcs dan Mocca tetap 5 pcs.
      await tester.runAsync(() async {
        final afterCukup = await productRepo.getVariantById(vCukupId);
        final afterKurang = await productRepo.getVariantById(vKurangId);
        expect(afterCukup?.currentStock, 20);
        expect(afterKurang?.currentStock, 5);
      });
    },
  );

  testWidgets(
    'QuickRecordView mendukung mode Pindah ke Stok BS (TO_DEFECT) dan input angka manual',
    (WidgetTester tester) async {
      setMobile390Viewport(tester);

      late String productId;
      late String vDustyId;

      await tester.runAsync(() async {
        final product = await productRepo.createProduct(
          name: 'Mukena Silk',
          category: 'Mukena',
        );
        productId = product.id;

        final vDusty = await productRepo.createVariant(
          productId: product.id,
          sku: 'MKN-SLK-DPK-JMB',
          colorName: 'Dusty Pink',
          colorHex: '#D8A7B1',
          size: 'Jumbo',
          initialStock: 15,
        );
        vDustyId = vDusty.id;
      });

      final controller = Get.put<QuickRecordController>(
        QuickRecordController(initialProductId: productId),
      );

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const QuickRecordView(),
        ),
      );
      await tester.runAsync(controller.loadProducts);
      await tester.pump();

      // Pindah ke mode Stok BS (TO_DEFECT)
      await tester.tap(find.text('Pindah ke Stok BS (Cacat)'));
      await tester.pump();

      // Ketuk angka stepper untuk input manual 3 pcs
      await tester.tap(find.byKey(Key('stepper_val_$vDustyId')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('manual_qty_input')), '3');
      await tester.tap(find.text('Terapkan'));
      await tester.pumpAndSettle();

      expect(find.text('-3 pcs → BS'), findsOneWidget);
      expect(find.text('Total Pindah BS: 1 Warna'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final result = await tester.runAsync(controller.submitTransaction);
      expect(result?.success, isTrue);

      await tester.runAsync(() async {
        final updated = await productRepo.getVariantById(vDustyId);
        expect(updated?.currentStock, 12);
        expect(updated?.defectStock, 3);
      });
    },
  );
}
