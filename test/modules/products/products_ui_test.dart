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
import 'package:gudangku/data/models/product_model.dart';
import 'package:gudangku/data/models/stock_movement_model.dart';
import 'package:gudangku/data/models/variant_model.dart';
import 'package:gudangku/data/repositories/product_repository.dart';
import 'package:gudangku/data/repositories/stock_repository.dart';
import 'package:gudangku/data/services/image_storage_service.dart';
import 'package:gudangku/modules/products/controllers/product_detail_controller.dart';
import 'package:gudangku/modules/products/controllers/products_controller.dart';
import 'package:gudangku/modules/products/views/product_catalog_view.dart';
import 'package:gudangku/modules/products/views/product_detail_view.dart';
import 'package:gudangku/modules/products/views/product_form_view.dart';
import 'package:gudangku/modules/products/views/variant_form_view.dart';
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
    Get.put<ImageStorageService>(ImageStorageService());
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
    'ProductCatalogView tampil rapi di lebar 390px tanpa overflow & mendukung filter',
    (WidgetTester tester) async {
      setMobile390Viewport(tester);

      await tester.runAsync(() async {
        final pashmina = await productRepo.createProduct(
          name: 'Pashmina Ceruty Babydoll',
          category: 'Pashmina',
          material: 'Ceruty Babydoll',
        );
        await productRepo.createVariant(
          productId: pashmina.id,
          sku: 'PSH-CRT-HTM-ALL',
          colorName: 'Hitam',
          colorHex: '#18181B',
          initialStock: 42,
          minStock: 5,
          rackLocation: 'Rak A-01',
        );
        await productRepo.createVariant(
          productId: pashmina.id,
          sku: 'PSH-CRT-SGE-ALL',
          colorName: 'Sage Green',
          colorHex: '#9CAF88',
          initialStock: 28,
          minStock: 5,
          rackLocation: 'Rak A-01',
        );

        final paris = await productRepo.createProduct(
          name: 'Paris Voal Premium',
          category: 'Segiempat',
          material: 'Voal Ultrafine',
        );
        await productRepo.createVariant(
          productId: paris.id,
          sku: 'SGE-VOL-MCA-115',
          colorName: 'Mocca',
          colorHex: '#967969',
          size: '115x115',
          initialStock: 3,
          minStock: 5,
          rackLocation: 'Rak A-03',
        );
      });

      final controller = Get.put<ProductsController>(ProductsController());

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const ProductCatalogView(),
          getPages: AppPages.routes,
        ),
      );
      await tester.runAsync(controller.loadProducts);
      await tester.pump();

      expect(find.text('Gudang Utama • Offline Siap'), findsOneWidget);
      expect(find.text('Daftar Produk (2 Model)'), findsOneWidget);
      expect(find.text('Stok Menipis (1)'), findsOneWidget);
      expect(find.text('Pashmina Ceruty Babydoll'), findsOneWidget);
      expect(find.text('Paris Voal Premium'), findsOneWidget);
      expect(find.text('70 pcs'), findsOneWidget);
      expect(find.text('2 Warna'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Uji filter Stok Menipis
      await tester.runAsync(controller.toggleLowStockOnly);
      await tester.pump();

      expect(find.text('Paris Voal Premium'), findsOneWidget);
      expect(find.text('Pashmina Ceruty Babydoll'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ProductDetailView menampilkan hero, stats strip, dan daftar varian lengkap di 390px',
    (WidgetTester tester) async {
      setMobile390Viewport(tester);

      late String productId;
      await tester.runAsync(() async {
        final product = await productRepo.createProduct(
          name: 'Pashmina Ceruty Babydoll',
          category: 'Pashmina',
          material: 'Ceruty Babydoll',
        );
        productId = product.id;
        final vDusty = await productRepo.createVariant(
          productId: product.id,
          sku: 'PSH-CRT-DPK-ALL',
          colorName: 'Dusty Pink',
          colorHex: '#D8A7B1',
          initialStock: 21,
          minStock: 5,
          rackLocation: 'Rak A-01',
        );
        await productRepo.createVariant(
          productId: product.id,
          sku: 'PSH-CRT-MCA-ALL',
          colorName: 'Mocca',
          colorHex: '#967969',
          initialStock: 4,
          minStock: 5,
          rackLocation: 'Rak A-01',
        );

        // Pindahkan 2 pcs ke Cacat (BS) -> layak 19, BS 2
        await stockRepo.recordMovement(
          type: MovementType.toDefect,
          item: BatchStockMovementItem(
            variantId: vDusty.id,
            unitInput: StockUnit.pcs,
            unitQty: 2,
          ),
        );
      });

      final controller = Get.put<ProductDetailController>(
        ProductDetailController(productId: productId),
      );

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const ProductDetailView(),
          getPages: AppPages.routes,
        ),
      );
      await tester.runAsync(controller.loadDetail);
      await tester.pump();

      expect(find.text('Pashmina Ceruty Babydoll'), findsOneWidget);
      expect(find.text('Total Layak: 23 pcs'), findsOneWidget);
      expect(find.text('Stok BS: 2 pcs'), findsOneWidget);
      expect(find.text('Rak: Rak A-01'), findsOneWidget);
      expect(find.text('Catat Masuk / Keluar'), findsOneWidget);
      expect(find.text('+ Varian'), findsOneWidget);
      expect(find.text('Dusty Pink — All Size'), findsOneWidget);
      expect(find.text('BS: 2'), findsOneWidget);
      expect(find.text('Mocca — All Size'), findsOneWidget);
      expect(find.text('Menipis'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ProductFormView menyimpan produk + varian awal dan mencatat mutasi IN otomatis',
    (WidgetTester tester) async {
      setMobile390Viewport(tester);

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: const ProductFormView(),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 40)),
      );
      await tester.pump();

      // Isi nama produk
      await tester.enterText(
        find.byKey(const Key('product_name_field')),
        'Mukena Silk Mewah',
      );
      await tester.pump();

      // Pilih kategori Mukena
      await tester.tap(find.text('Mukena'));
      await tester.pump();

      // Scroll ke stok awal dan isi 12 pcs
      final listScrollable = find.byType(Scrollable).first;
      final initialStockField = find.byKey(const Key('initial_stock_field'));
      await tester.scrollUntilVisible(
        initialStockField,
        250,
        scrollable: listScrollable,
      );
      await tester.enterText(initialStockField, '12');

      final saveButton = find.byKey(const Key('save_product_button'));
      await tester.scrollUntilVisible(
        saveButton,
        250,
        scrollable: listScrollable,
      );
      await tester.tap(saveButton);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();

      await tester.runAsync(() async {
        final savedProducts =
            await productRepo.getProductsWithSummary(includeVariants: true);
        expect(savedProducts.length, 1);
        expect(savedProducts.first.product.name, 'Mukena Silk Mewah');
        expect(savedProducts.first.totalCurrentStock, 12);

        // Pastikan stok awal 12 pcs otomatis masuk ke stock_movements sebagai IN.
        final movements = await stockRepo.getStockMovements();
        expect(movements.length, 1);
        expect(movements.first.movement.type, MovementType.stockIn);
        expect(movements.first.movement.qtyChange, 12);
      });
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'VariantFormView mode edit mengunci angka stok dan hanya memperbarui metadata',
    (WidgetTester tester) async {
      setMobile390Viewport(tester);

      late final ProductModel product;
      late final VariantModel variant;
      await tester.runAsync(() async {
        product = await productRepo.createProduct(
          name: 'Segiempat Voal',
          category: 'Segiempat',
          material: 'Voal',
        );
        variant = await productRepo.createVariant(
          productId: product.id,
          sku: 'SGE-VOL-SGE-115',
          colorName: 'Sage Green',
          colorHex: '#9CAF88',
          size: '115x115',
          initialStock: 30,
          minStock: 5,
          rackLocation: 'Rak B-01',
        );
      });

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          home: VariantFormView(
            product: product,
            editingVariant: variant,
          ),
        ),
      );
      await tester.pump();

      // Verifikasi panel kunci stok tampil & tidak ada input "Stok Awal (Pcs)".
      expect(find.text('Saldo Stok Saat Ini (Terkunci)'), findsOneWidget);
      expect(find.text('Layak Jual: 30 pcs'), findsOneWidget);
      expect(find.text('Stok Awal (Pcs)'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
