import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudangku/core/constants/app_units.dart';
import 'package:gudangku/data/local/database_helper.dart';
import 'package:gudangku/data/models/product_model.dart';
import 'package:gudangku/data/models/stock_movement_model.dart';
import 'package:gudangku/data/repositories/product_repository.dart';
import 'package:gudangku/data/repositories/stock_repository.dart';
import 'package:gudangku/data/services/image_storage_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeConnectivity implements Connectivity {
  _FakeConnectivity(this.results);

  List<ConnectivityResult> results;

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => results;

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream.empty();
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late DatabaseHelper dbHelper;
  late ProductRepository productRepo;
  late StockRepository stockRepo;

  setUp(() async {
    dbHelper = DatabaseHelper.instance;
    await dbHelper.openAtPath(inMemoryDatabasePath, singleInstance: false);
    productRepo = ProductRepository(databaseHelper: dbHelper);
    stockRepo = StockRepository(databaseHelper: dbHelper);
  });

  tearDown(() async {
    await dbHelper.close();
  });

  group('ProductRepository', () {
    test(
      'CRUD produk & varian, pencarian nama/bahan/warna/SKU, filter kategori, soft delete, dan alert stok menipis',
      () async {
        final mukena = await productRepo.createProduct(
          name: 'Mukena Silk Premium',
          category: 'Mukena',
          material: 'Armani Silk',
        );
        final pashmina = await productRepo.createProduct(
          name: 'Pashmina Ceruty',
          category: 'Pashmina',
          material: 'Ceruty Babydoll',
        );

        final vHitam = await productRepo.createVariant(
          productId: mukena.id,
          sku: 'MKN-SLK-HTM-JMB',
          colorName: 'Hitam',
          colorHex: '#18181B',
          size: 'Jumbo',
          initialStock: 20,
          minStock: 5,
          rackLocation: 'Rak A1',
        );
        final vSage = await productRepo.createVariant(
          productId: mukena.id,
          sku: 'MKN-SLK-SGE-JMB',
          colorName: 'Sage Green',
          colorHex: '#9CAF88',
          size: 'Jumbo',
          initialStock: 3,
          minStock: 5,
          rackLocation: 'Rak A2',
        );
        final vMocca = await productRepo.createVariant(
          productId: pashmina.id,
          sku: 'PSH-CRT-MCA-ALL',
          colorName: 'Mocca',
          colorHex: '#967969',
          initialStock: 0,
          minStock: 5,
        );

        // Pastikan updateVariantMetadata tidak bisa mengubah current_stock secara langsung.
        final editedHitam = await productRepo.updateVariantMetadata(
          vHitam.copyWith(
            rackLocation: 'Rak B1',
            currentStock: 999,
            defectStock: 888,
          ),
        );
        expect(editedHitam.rackLocation, 'Rak B1');
        expect(editedHitam.currentStock, 20);
        expect(editedHitam.defectStock, 0);

        // Pencarian berdasarkan bahan, warna, dan SKU.
        final byMaterial =
            await productRepo.getProductsWithSummary(searchQuery: 'armani');
        expect(byMaterial.length, 1);
        expect(byMaterial.first.product.id, mukena.id);
        expect(byMaterial.first.totalCurrentStock, 23);
        expect(byMaterial.first.variantCount, 2);
        expect(byMaterial.first.lowStockVariantCount, 1);

        final byColor =
            await productRepo.getProductsWithSummary(searchQuery: 'mocca');
        expect(byColor.length, 1);
        expect(byColor.first.product.id, pashmina.id);

        final bySku = await productRepo.getProductsWithSummary(
          searchQuery: 'MKN-SLK-SGE',
        );
        expect(bySku.length, 1);
        expect(bySku.first.product.id, mukena.id);

        // Filter kategori.
        final onlyPashmina =
            await productRepo.getProductsWithSummary(category: 'Pashmina');
        expect(onlyPashmina.length, 1);
        expect(onlyPashmina.first.product.id, pashmina.id);

        // Daftar stok menipis (current_stock <= min_stock), urut dari stok terkecil.
        final lowStock = await productRepo.getLowStockVariants();
        expect(lowStock.length, 2);
        expect(lowStock.first.variant.id, vMocca.id);
        expect(lowStock.last.variant.id, vSage.id);

        // Soft delete (is_archived = 1) menyembunyikan produk dari katalog aktif
        // tetapi riwayat kartu stok awalnya tetap utuh.
        await productRepo.archiveProduct(mukena.id);
        final activeProducts = await productRepo.getProductsWithSummary();
        expect(activeProducts.length, 1);
        expect(activeProducts.first.product.id, pashmina.id);

        final movementsAfterArchive =
            await stockRepo.getStockMovements(productId: mukena.id);
        expect(movementsAfterArchive.length, 2);
      },
    );
  });

  group('StockRepository - Transaksi Atomik & Rollback', () {
    test(
      'recordBatchMovement IN (Kodi & Lusin) dan OUT mencatat ledger dengan konversi akurat',
      () async {
        final product = await productRepo.createProduct(
          name: 'Segiempat Voal',
          category: 'Segiempat',
          material: 'Voal',
        );
        final vHitam = await productRepo.createVariant(
          productId: product.id,
          sku: 'SGE-VOL-HTM-115',
          colorName: 'Hitam',
          colorHex: '#18181B',
          size: '115x115',
        );
        final vDusty = await productRepo.createVariant(
          productId: product.id,
          sku: 'SGE-VOL-DPK-115',
          colorName: 'Dusty Pink',
          colorHex: '#D8A7B1',
          size: '115x115',
        );

        // Batch IN: 2 Kodi Hitam (+40 pcs) & 1 Lusin Dusty Pink (+12 pcs)
        final inMovements = await stockRepo.recordBatchMovement(
          type: MovementType.stockIn,
          batchNote: 'Restok konveksi Bandung',
          items: [
            BatchStockMovementItem(
              variantId: vHitam.id,
              unitInput: StockUnit.kodi,
              unitQty: 2,
            ),
            BatchStockMovementItem(
              variantId: vDusty.id,
              unitInput: StockUnit.lusin,
              unitQty: 1,
            ),
          ],
        );

        expect(inMovements.length, 2);
        expect(inMovements[0].qtyChange, 40);
        expect(inMovements[0].stockBefore, 0);
        expect(inMovements[0].stockAfter, 40);
        expect(inMovements[0].unitInput, StockUnit.kodi);
        expect(inMovements[0].unitQty, 2);

        expect(inMovements[1].qtyChange, 12);
        expect(inMovements[1].stockBefore, 0);
        expect(inMovements[1].stockAfter, 12);

        // Batch OUT: 1 Lusin Hitam (-12 pcs) & 5 Pcs Dusty Pink (-5 pcs)
        await stockRepo.recordBatchMovement(
          type: MovementType.stockOut,
          batchNote: 'Order reseller Shopee',
          items: [
            BatchStockMovementItem(
              variantId: vHitam.id,
              unitInput: StockUnit.lusin,
              unitQty: 1,
            ),
            BatchStockMovementItem(
              variantId: vDusty.id,
              unitInput: StockUnit.pcs,
              unitQty: 5,
            ),
          ],
        );

        final updatedHitam = await productRepo.getVariantById(vHitam.id);
        final updatedDusty = await productRepo.getVariantById(vDusty.id);
        expect(updatedHitam?.currentStock, 28);
        expect(updatedDusty?.currentStock, 7);
      },
    );

    test(
      'ROLLBACK ATOMIK: seluruh batch dibatalkan jika salah satu varian stoknya kurang',
      () async {
        final product = await productRepo.createProduct(
          name: 'Mukena Travel',
          category: 'Mukena',
        );
        final vCukup = await productRepo.createVariant(
          productId: product.id,
          sku: 'MKN-TRV-NVY-STD',
          colorName: 'Navy',
          initialStock: 20,
        );
        final vKurang = await productRepo.createVariant(
          productId: product.id,
          sku: 'MKN-TRV-MLO-STD',
          colorName: 'Milo',
          initialStock: 5,
        );

        final movementsBefore = await stockRepo.getStockMovements();
        final countBefore = movementsBefore.length;

        // Varian 1 valid (ambil 10 dari 20), Varian 2 gagal (minta 1 Lusin = 12 dari 5).
        await expectLater(
          stockRepo.recordBatchMovement(
            type: MovementType.stockOut,
            items: [
              BatchStockMovementItem(
                variantId: vCukup.id,
                unitInput: StockUnit.pcs,
                unitQty: 10,
              ),
              BatchStockMovementItem(
                variantId: vKurang.id,
                unitInput: StockUnit.lusin,
                unitQty: 1,
              ),
            ],
          ),
          throwsA(isA<InsufficientStockException>()),
        );

        // Pastikan varian 1 TIDAK ikut terpotong dan tidak ada baris ledger baru.
        final afterCukup = await productRepo.getVariantById(vCukup.id);
        final afterKurang = await productRepo.getVariantById(vKurang.id);
        final movementsAfter = await stockRepo.getStockMovements();

        expect(afterCukup?.currentStock, 20);
        expect(afterKurang?.currentStock, 5);
        expect(movementsAfter.length, countBefore);
      },
    );

    test('TO_DEFECT, DEFECT_OUT, dan ADJUST (Stock Opname) berjalan atomik',
        () async {
      final product = await productRepo.createProduct(
        name: 'Ciput Arab',
        category: 'Ciput',
      );
      final variant = await productRepo.createVariant(
        productId: product.id,
        sku: 'CPT-ARB-BWT-ALL',
        colorName: 'Broken White',
        initialStock: 15,
      );

      // Pindahkan 3 pcs ke Cacat (BS) -> current 12, defect 3
      await stockRepo.recordMovement(
        type: MovementType.toDefect,
        item: BatchStockMovementItem(
          variantId: variant.id,
          unitInput: StockUnit.pcs,
          unitQty: 3,
          note: 'Jahitan lepas',
        ),
      );
      var latest = await productRepo.getVariantById(variant.id);
      expect(latest?.currentStock, 12);
      expect(latest?.defectStock, 3);

      // Keluarkan 2 pcs dari Cacat (BS) -> current tetap 12, defect 1
      await stockRepo.recordMovement(
        type: MovementType.defectOut,
        item: BatchStockMovementItem(
          variantId: variant.id,
          unitInput: StockUnit.pcs,
          unitQty: 2,
          note: 'Dijual obral BS',
        ),
      );
      latest = await productRepo.getVariantById(variant.id);
      expect(latest?.currentStock, 12);
      expect(latest?.defectStock, 1);

      // Gagal jika DEFECT_OUT melebihi defect_stock
      await expectLater(
        stockRepo.recordMovement(
          type: MovementType.defectOut,
          item: BatchStockMovementItem(
            variantId: variant.id,
            unitInput: StockUnit.pcs,
            unitQty: 5,
          ),
        ),
        throwsA(isA<InsufficientStockException>()),
      );

      // Stock Opname (ADJUST): hitung fisik di rak = 10 pcs (selisih -2 pcs)
      final adjustMovement = await stockRepo.recordMovement(
        type: MovementType.adjust,
        item: BatchStockMovementItem.opnameAdjustment(
          variantId: variant.id,
          actualPhysicalStockPcs: 10,
          note: 'Opname bulanan Rak C',
        ),
      );
      expect(adjustMovement?.qtyChange, -2);
      expect(adjustMovement?.stockBefore, 12);
      expect(adjustMovement?.stockAfter, 10);

      latest = await productRepo.getVariantById(variant.id);
      expect(latest?.currentStock, 10);
      expect(latest?.defectStock, 1);
    });

    test('Query riwayat kartu stok & rekap bulanan + top warna paling laris',
        () async {
      final product = await productRepo.createProduct(
        name: 'Pashmina Silk',
        category: 'Pashmina',
      );
      final vHitam = await productRepo.createVariant(
        productId: product.id,
        sku: 'PSH-SLK-HTM-ALL',
        colorName: 'Hitam',
        colorHex: '#18181B',
      );
      final vSage = await productRepo.createVariant(
        productId: product.id,
        sku: 'PSH-SLK-SGE-ALL',
        colorName: 'Sage Green',
        colorHex: '#9CAF88',
      );

      final decDate = DateTime.utc(2026, 12, 15, 5, 0); // 12:00 WIB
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
        batchNote: 'Reseller Jakarta',
        items: [
          BatchStockMovementItem(
            variantId: vHitam.id,
            unitInput: StockUnit.lusin,
            unitQty: 2, // 24 pcs
          ),
          BatchStockMovementItem(
            variantId: vSage.id,
            unitInput: StockUnit.kodi,
            unitQty: 1, // 20 pcs
          ),
        ],
      );

      final outOnly = await stockRepo.getStockMovements(
        type: MovementType.stockOut,
        searchQuery: 'Jakarta',
      );
      expect(outOnly.length, 2);

      final recap = await stockRepo.getMonthlyRecap(year: 2026, month: 12);
      expect(recap.totalInPcs, 100);
      expect(recap.totalOutPcs, 44);
      expect(recap.topSellingColors.length, 2);
      expect(recap.topSellingColors.first.colorName, 'Hitam');
      expect(recap.topSellingColors.first.totalOutPcs, 24);
      expect(recap.topSellingColors.last.colorName, 'Sage Green');
      expect(recap.topSellingColors.last.totalOutPcs, 20);
    });
  });

  group('ImageStorageService - Penyimpanan Lokal & Sync Cloudinary', () {
    test(
      'menyimpan foto lokal, menghapus foto lama, dan syncPendingImages memperbarui status ke SYNCED',
      () async {
        final tempRoot =
            await Directory.systemTemp.createTemp('gudangku_img_test_');
        addTearDown(() async {
          if (await tempRoot.exists()) {
            await tempRoot.delete(recursive: true);
          }
        });

        final sourceImg1 = File(p.join(tempRoot.path, 'pick_1.jpg'));
        await sourceImg1.writeAsBytes([1, 2, 3, 4]);
        final sourceImg2 = File(p.join(tempRoot.path, 'pick_2.jpg'));
        await sourceImg2.writeAsBytes([5, 6, 7, 8]);

        final fakeConnectivity = _FakeConnectivity([ConnectivityResult.wifi]);
        final mockClient = MockClient((request) async {
          expect(
            request.url.toString(),
            'https://api.cloudinary.com/v1_1/demo_cloud/image/upload',
          );
          return http.Response(
            jsonEncode({
              'secure_url':
                  'https://res.cloudinary.com/demo_cloud/image/upload/v1/gudangku_products/sample.jpg',
            }),
            200,
          );
        });

        final service = ImageStorageService(
          httpClient: mockClient,
          connectivity: fakeConnectivity,
          databaseHelper: dbHelper,
          documentsDirProvider: () async => tempRoot,
          cloudNameProvider: () => 'demo_cloud',
          uploadPresetProvider: () => 'gudangku_unsigned',
        );

        // Simpan foto pertama lalu ganti dengan foto kedua -> foto pertama harus terhapus.
        final savedFirst = await service.saveFileToLocalStorage(
          sourceFilePath: sourceImg1.path,
        );
        expect(await File(savedFirst).exists(), isTrue);

        final savedSecond = await service.saveFileToLocalStorage(
          sourceFilePath: sourceImg2.path,
          previousLocalPath: savedFirst,
        );
        expect(await File(savedFirst).exists(), isFalse);
        expect(await File(savedSecond).exists(), isTrue);

        // Simpan produk dengan status foto PENDING.
        final product = await productRepo.createProduct(
          name: 'Mukena Rayon',
          category: 'Mukena',
          localImagePath: savedSecond,
          imageSyncStatus: ImageSyncStatus.pending,
        );
        expect(await service.countPendingImages(), 1);

        // Saat offline, sinkronisasi dilewati dengan aman.
        fakeConnectivity.results = [ConnectivityResult.none];
        final offlineResult = await service.syncPendingImages();
        expect(offlineResult.skippedOffline, isTrue);
        expect(offlineResult.syncedCount, 0);

        // Saat online, foto PENDING diunggah ke Cloudinary dan status menjadi SYNCED.
        fakeConnectivity.results = [ConnectivityResult.wifi];
        final onlineResult = await service.syncPendingImages();
        expect(onlineResult.syncedCount, 1);
        expect(onlineResult.failedCount, 0);
        expect(await service.countPendingImages(), 0);

        final updatedProduct = await productRepo.getProductById(product.id);
        expect(updatedProduct?.imageSyncStatus, ImageSyncStatus.synced);
        expect(
          updatedProduct?.remoteImageUrl,
          'https://res.cloudinary.com/demo_cloud/image/upload/v1/gudangku_products/sample.jpg',
        );
      },
    );
  });
}
