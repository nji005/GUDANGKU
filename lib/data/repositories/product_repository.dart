import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/app_units.dart';
import '../../core/utils/date_formatter.dart';
import '../local/database_helper.dart';
import '../models/product_model.dart';
import '../models/stock_movement_model.dart';
import '../models/variant_model.dart';

/// Ringkasan produk induk beserta agregasi stok dari seluruh variannya.
class ProductWithSummary {
  const ProductWithSummary({
    required this.product,
    required this.variantCount,
    required this.totalCurrentStock,
    required this.totalDefectStock,
    required this.lowStockVariantCount,
    required this.outOfStockVariantCount,
    this.variants = const [],
  });

  final ProductModel product;
  final int variantCount;
  final int totalCurrentStock;
  final int totalDefectStock;
  final int lowStockVariantCount;
  final int outOfStockVariantCount;
  final List<VariantModel> variants;

  bool get hasLowStock => lowStockVariantCount > 0;
  bool get isAllOutOfStock => variantCount > 0 && totalCurrentStock <= 0;
}

/// Item varian yang masuk daftar peringatan stok menipis (`current_stock <= min_stock`).
class LowStockVariantItem {
  const LowStockVariantItem({
    required this.variant,
    required this.productName,
    required this.productCategory,
    this.productMaterial,
    this.productLocalImagePath,
    this.productRemoteImageUrl,
  });

  final VariantModel variant;
  final String productName;
  final String productCategory;
  final String? productMaterial;
  final String? productLocalImagePath;
  final String? productRemoteImageUrl;
}

/// Ringkasan inventaris global untuk KPI Beranda.
class InventoryOverview {
  const InventoryOverview({
    required this.totalProducts,
    required this.totalVariants,
    required this.totalCurrentStockPcs,
    required this.totalDefectStockPcs,
    required this.lowStockVariantCount,
    required this.outOfStockVariantCount,
  });

  final int totalProducts;
  final int totalVariants;
  final int totalCurrentStockPcs;
  final int totalDefectStockPcs;
  final int lowStockVariantCount;
  final int outOfStockVariantCount;
}

/// Repository untuk pengelolaan produk induk (`products`) dan varian (`product_variants`).
///
/// Aturan bisnis mutlak:
/// - Stok hanya dikelola di level `product_variants`.
/// - Form edit varian dilarang mengubah `current_stock` atau `defect_stock` secara langsung.
/// - Penghapusan produk bersifat soft delete (`is_archived = 1`).
class ProductRepository {
  ProductRepository({
    DatabaseHelper? databaseHelper,
    Uuid? uuid,
  })  : _dbHelper = databaseHelper ?? DatabaseHelper.instance,
        _uuid = uuid ?? const Uuid();

  final DatabaseHelper _dbHelper;
  final Uuid _uuid;

  Future<Database> get _db => _dbHelper.database;

  /// Membuat produk induk baru.
  Future<ProductModel> createProduct({
    String? id,
    required String name,
    required String category,
    String? material,
    String? localImagePath,
    String? remoteImageUrl,
    ImageSyncStatus? imageSyncStatus,
  }) async {
    final db = await _db;
    final now = DateTime.now().toUtc();
    final resolvedSyncStatus = imageSyncStatus ??
        ((localImagePath != null && localImagePath.isNotEmpty)
            ? ImageSyncStatus.pending
            : ImageSyncStatus.none);

    final product = ProductModel(
      id: id ?? _uuid.v4(),
      name: name.trim(),
      category: category.trim(),
      material: _cleanOptional(material),
      localImagePath: _cleanOptional(localImagePath),
      remoteImageUrl: _cleanOptional(remoteImageUrl),
      imageSyncStatus: resolvedSyncStatus,
      isArchived: false,
      createdAt: now,
      updatedAt: now,
    );

    await db.insert(
      DatabaseHelper.tableProducts,
      product.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
    return product;
  }

  /// Membuat produk induk beserta daftar varian awalnya dalam satu transaksi atomik.
  /// Jika varian memiliki `currentStock > 0`, sistem otomatis mencatat mutasi `IN`
  /// stok awal agar buku besar (`stock_movements`) selalu sinkron.
  Future<ProductWithSummary> createProductWithVariants({
    required ProductModel product,
    required List<VariantModel> variants,
    String initialStockNote = 'Stok awal produk',
  }) async {
    final db = await _db;
    final now = DateTime.now().toUtc();

    final createdVariants = <VariantModel>[];

    await db.transaction((txn) async {
      await txn.insert(
        DatabaseHelper.tableProducts,
        product.toMap(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

      for (final rawVariant in variants) {
        if (rawVariant.currentStock < 0 || rawVariant.defectStock < 0) {
          throw ArgumentError('Stok awal varian tidak boleh negatif.');
        }

        final variant = rawVariant.copyWith(
          productId: product.id,
          updatedAt: now,
        );

        await txn.insert(
          DatabaseHelper.tableProductVariants,
          variant.toMap(),
          conflictAlgorithm: ConflictAlgorithm.abort,
        );

        if (variant.currentStock > 0) {
          final movement = StockMovementModel(
            id: _uuid.v4(),
            variantId: variant.id,
            type: MovementType.stockIn,
            unitInput: StockUnit.pcs,
            unitQty: variant.currentStock,
            qtyChange: variant.currentStock,
            stockBefore: 0,
            stockAfter: variant.currentStock,
            note: initialStockNote,
            createdAt: now,
          );
          await txn.insert(
            DatabaseHelper.tableStockMovements,
            movement.toMap(),
            conflictAlgorithm: ConflictAlgorithm.abort,
          );
        }

        createdVariants.add(variant);
      }
    });

    final totalCurrent =
        createdVariants.fold<int>(0, (sum, v) => sum + v.currentStock);
    final totalDefect =
        createdVariants.fold<int>(0, (sum, v) => sum + v.defectStock);
    final lowCount = createdVariants
        .where((v) => v.currentStock <= v.minStock)
        .length;
    final outCount = createdVariants.where((v) => v.currentStock <= 0).length;

    return ProductWithSummary(
      product: product,
      variantCount: createdVariants.length,
      totalCurrentStock: totalCurrent,
      totalDefectStock: totalDefect,
      lowStockVariantCount: lowCount,
      outOfStockVariantCount: outCount,
      variants: createdVariants,
    );
  }

  /// Memperbarui metadata produk induk (`name`, `category`, `material`, foto).
  Future<ProductModel> updateProduct(ProductModel product) async {
    final db = await _db;
    final updated = product.copyWith(
      name: product.name.trim(),
      category: product.category.trim(),
      material: _cleanOptional(product.material),
      clearMaterial: _cleanOptional(product.material) == null,
      updatedAt: DateTime.now().toUtc(),
    );

    await db.update(
      DatabaseHelper.tableProducts,
      {
        'name': updated.name,
        'category': updated.category,
        'material': updated.material,
        'local_image_path': updated.localImagePath,
        'remote_image_url': updated.remoteImageUrl,
        'image_sync_status': updated.imageSyncStatus.value,
        'updated_at': DateFormatter.toIsoString(updated.updatedAt),
      },
      where: 'id = ?',
      whereArgs: [updated.id],
    );
    return updated;
  }

  /// Soft delete produk (`is_archived = 1`) agar riwayat kartu stok tetap utuh.
  Future<void> archiveProduct(String productId) async {
    final db = await _db;
    await db.update(
      DatabaseHelper.tableProducts,
      {
        'is_archived': 1,
        'updated_at': DateFormatter.toIsoString(DateTime.now().toUtc()),
      },
      where: 'id = ?',
      whereArgs: [productId],
    );
  }

  /// Mengembalikan produk yang sebelumnya diarsipkan (`is_archived = 0`).
  Future<void> restoreProduct(String productId) async {
    final db = await _db;
    await db.update(
      DatabaseHelper.tableProducts,
      {
        'is_archived': 0,
        'updated_at': DateFormatter.toIsoString(DateTime.now().toUtc()),
      },
      where: 'id = ?',
      whereArgs: [productId],
    );
  }

  /// Mengambil satu produk berdasarkan [productId].
  Future<ProductModel?> getProductById(String productId) async {
    final db = await _db;
    final rows = await db.query(
      DatabaseHelper.tableProducts,
      where: 'id = ?',
      whereArgs: [productId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return ProductModel.fromMap(rows.first);
  }

  /// Mengambil detail produk lengkap beserta semua variannya.
  Future<ProductWithSummary?> getProductDetail(String productId) async {
    final product = await getProductById(productId);
    if (product == null) return null;

    final variants = await getVariantsByProductId(productId);
    final totalCurrent =
        variants.fold<int>(0, (sum, v) => sum + v.currentStock);
    final totalDefect = variants.fold<int>(0, (sum, v) => sum + v.defectStock);
    final lowCount =
        variants.where((v) => v.currentStock <= v.minStock).length;
    final outCount = variants.where((v) => v.currentStock <= 0).length;

    return ProductWithSummary(
      product: product,
      variantCount: variants.length,
      totalCurrentStock: totalCurrent,
      totalDefectStock: totalDefect,
      lowStockVariantCount: lowCount,
      outOfStockVariantCount: outCount,
      variants: variants,
    );
  }

  /// Mengambil daftar produk beserta agregasi stok per produk.
  /// Mendukung filter kategori dan pencarian berdasarkan nama, bahan, warna, atau SKU.
  Future<List<ProductWithSummary>> getProductsWithSummary({
    String? searchQuery,
    String? category,
    bool includeArchived = false,
    bool includeVariants = false,
  }) async {
    final db = await _db;
    final whereClauses = <String>[];
    final whereArgs = <Object?>[];

    if (!includeArchived) {
      whereClauses.add('p.is_archived = 0');
    }

    final cleanCategory = category?.trim();
    if (cleanCategory != null &&
        cleanCategory.isNotEmpty &&
        cleanCategory.toLowerCase() != 'semua') {
      whereClauses.add('LOWER(p.category) = LOWER(?)');
      whereArgs.add(cleanCategory);
    }

    final cleanSearch = searchQuery?.trim();
    if (cleanSearch != null && cleanSearch.isNotEmpty) {
      final likePattern = '%${cleanSearch.toLowerCase()}%';
      whereClauses.add('''
        (
          LOWER(p.name) LIKE ?
          OR LOWER(COALESCE(p.material, '')) LIKE ?
          OR EXISTS (
            SELECT 1 FROM ${DatabaseHelper.tableProductVariants} sv
            WHERE sv.product_id = p.id
              AND (
                LOWER(sv.color_name) LIKE ?
                OR LOWER(sv.sku) LIKE ?
                OR LOWER(COALESCE(sv.rack_location, '')) LIKE ?
              )
          )
        )
      ''');
      whereArgs.addAll([
        likePattern,
        likePattern,
        likePattern,
        likePattern,
        likePattern,
      ]);
    }

    final whereSql =
        whereClauses.isEmpty ? '' : 'WHERE ${whereClauses.join(' AND ')}';

    final rows = await db.rawQuery('''
      SELECT
        p.*,
        COUNT(v.id) AS variant_count,
        COALESCE(SUM(v.current_stock), 0) AS total_current_stock,
        COALESCE(SUM(v.defect_stock), 0) AS total_defect_stock,
        COALESCE(SUM(CASE WHEN v.id IS NOT NULL AND v.current_stock <= v.min_stock THEN 1 ELSE 0 END), 0) AS low_stock_count,
        COALESCE(SUM(CASE WHEN v.id IS NOT NULL AND v.current_stock <= 0 THEN 1 ELSE 0 END), 0) AS out_of_stock_count
      FROM ${DatabaseHelper.tableProducts} p
      LEFT JOIN ${DatabaseHelper.tableProductVariants} v
        ON v.product_id = p.id
      $whereSql
      GROUP BY p.id
      ORDER BY p.updated_at DESC, p.name ASC
    ''', whereArgs);

    final results = <ProductWithSummary>[];
    for (final row in rows) {
      final product = ProductModel.fromMap(row);
      final variants = includeVariants
          ? await getVariantsByProductId(product.id)
          : const <VariantModel>[];

      results.add(
        ProductWithSummary(
          product: product,
          variantCount: _asInt(row['variant_count']),
          totalCurrentStock: _asInt(row['total_current_stock']),
          totalDefectStock: _asInt(row['total_defect_stock']),
          lowStockVariantCount: _asInt(row['low_stock_count']),
          outOfStockVariantCount: _asInt(row['out_of_stock_count']),
          variants: variants,
        ),
      );
    }
    return results;
  }

  /// Mengambil daftar kategori unik dari produk yang aktif.
  Future<List<String>> getCategories({bool includeArchived = false}) async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT DISTINCT category
      FROM ${DatabaseHelper.tableProducts}
      ${includeArchived ? '' : 'WHERE is_archived = 0'}
      ORDER BY category ASC
    ''');
    return rows.map((row) => row['category'] as String).toList();
  }

  // ---------------------------------------------------------------------------
  // CRUD Varian (`product_variants`)
  // ---------------------------------------------------------------------------

  /// Menambahkan varian baru pada produk induk.
  /// Jika [initialStock] > 0, mutasi `IN` stok awal ikut dicatat dalam satu transaksi.
  Future<VariantModel> createVariant({
    String? id,
    required String productId,
    required String sku,
    required String colorName,
    String? colorHex,
    String size = 'All Size',
    int initialStock = 0,
    int minStock = 5,
    String? rackLocation,
    String? localImagePath,
    String? remoteImageUrl,
    ImageSyncStatus? imageSyncStatus,
    String initialStockNote = 'Stok awal varian',
  }) async {
    if (initialStock < 0) {
      throw ArgumentError('Stok awal varian tidak boleh negatif.');
    }
    if (minStock < 0) {
      throw ArgumentError('Batas stok minimum tidak boleh negatif.');
    }

    final db = await _db;
    final now = DateTime.now().toUtc();
    final resolvedSyncStatus = imageSyncStatus ??
        ((localImagePath != null && localImagePath.isNotEmpty)
            ? ImageSyncStatus.pending
            : ImageSyncStatus.none);

    final variant = VariantModel(
      id: id ?? _uuid.v4(),
      productId: productId,
      sku: sku.trim().toUpperCase(),
      colorName: colorName.trim(),
      colorHex: _cleanOptional(colorHex),
      size: size.trim().isEmpty ? 'All Size' : size.trim(),
      currentStock: initialStock,
      defectStock: 0,
      minStock: minStock,
      rackLocation: _cleanOptional(rackLocation),
      localImagePath: _cleanOptional(localImagePath),
      remoteImageUrl: _cleanOptional(remoteImageUrl),
      imageSyncStatus: resolvedSyncStatus,
      updatedAt: now,
    );

    await db.transaction((txn) async {
      await txn.insert(
        DatabaseHelper.tableProductVariants,
        variant.toMap(),
        conflictAlgorithm: ConflictAlgorithm.abort,
      );

      if (initialStock > 0) {
        final movement = StockMovementModel(
          id: _uuid.v4(),
          variantId: variant.id,
          type: MovementType.stockIn,
          unitInput: StockUnit.pcs,
          unitQty: initialStock,
          qtyChange: initialStock,
          stockBefore: 0,
          stockAfter: initialStock,
          note: initialStockNote,
          createdAt: now,
        );
        await txn.insert(
          DatabaseHelper.tableStockMovements,
          movement.toMap(),
          conflictAlgorithm: ConflictAlgorithm.abort,
        );
      }

      await txn.update(
        DatabaseHelper.tableProducts,
        {'updated_at': DateFormatter.toIsoString(now)},
        where: 'id = ?',
        whereArgs: [productId],
      );
    });

    return variant;
  }

  /// Memperbarui metadata varian (SKU, warna, ukuran, min_stock, rak, foto).
  /// Sengaja TIDAK menyentuh `current_stock` dan `defect_stock` sesuai aturan
  /// immutable stock ledger.
  Future<VariantModel> updateVariantMetadata(VariantModel variant) async {
    if (variant.minStock < 0) {
      throw ArgumentError('Batas stok minimum tidak boleh negatif.');
    }

    final db = await _db;
    final now = DateTime.now().toUtc();

    await db.transaction((txn) async {
      await txn.update(
        DatabaseHelper.tableProductVariants,
        {
          'sku': variant.sku.trim().toUpperCase(),
          'color_name': variant.colorName.trim(),
          'color_hex': _cleanOptional(variant.colorHex),
          'size': variant.size.trim().isEmpty ? 'All Size' : variant.size.trim(),
          'min_stock': variant.minStock,
          'rack_location': _cleanOptional(variant.rackLocation),
          'local_image_path': _cleanOptional(variant.localImagePath),
          'remote_image_url': _cleanOptional(variant.remoteImageUrl),
          'image_sync_status': variant.imageSyncStatus.value,
          'updated_at': DateFormatter.toIsoString(now),
        },
        where: 'id = ?',
        whereArgs: [variant.id],
      );

      await txn.update(
        DatabaseHelper.tableProducts,
        {'updated_at': DateFormatter.toIsoString(now)},
        where: 'id = ?',
        whereArgs: [variant.productId],
      );
    });

    final refreshed = await getVariantById(variant.id);
    return refreshed ?? variant.copyWith(updatedAt: now);
  }

  /// Menghapus varian berdasarkan [variantId].
  /// Catatan: Gunakan hanya jika varian belum memiliki riwayat mutasi yang perlu dijaga,
  /// atau arsipkan produk induknya.
  Future<void> deleteVariant(String variantId) async {
    final db = await _db;
    await db.delete(
      DatabaseHelper.tableProductVariants,
      where: 'id = ?',
      whereArgs: [variantId],
    );
  }

  /// Mengambil satu varian berdasarkan [variantId].
  Future<VariantModel?> getVariantById(String variantId) async {
    final db = await _db;
    final rows = await db.query(
      DatabaseHelper.tableProductVariants,
      where: 'id = ?',
      whereArgs: [variantId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return VariantModel.fromMap(rows.first);
  }

  /// Mengambil seluruh varian milik suatu produk induk.
  Future<List<VariantModel>> getVariantsByProductId(String productId) async {
    final db = await _db;
    final rows = await db.query(
      DatabaseHelper.tableProductVariants,
      where: 'product_id = ?',
      whereArgs: [productId],
      orderBy: 'color_name ASC, size ASC',
    );
    return rows.map(VariantModel.fromMap).toList();
  }

  /// Mengambil seluruh SKU yang ada di database (untuk memastikan SKU baru unik).
  Future<Set<String>> getAllSkus() async {
    final db = await _db;
    final rows = await db.query(
      DatabaseHelper.tableProductVariants,
      columns: ['sku'],
    );
    return rows.map((row) => (row['sku'] as String).toUpperCase()).toSet();
  }

  /// Memperbarui status & URL foto produk induk (dipakai saat upload/ganti foto).
  Future<void> updateProductImage({
    required String productId,
    String? localImagePath,
    String? remoteImageUrl,
    required ImageSyncStatus syncStatus,
  }) async {
    final db = await _db;
    await db.update(
      DatabaseHelper.tableProducts,
      {
        'local_image_path': _cleanOptional(localImagePath),
        'remote_image_url': _cleanOptional(remoteImageUrl),
        'image_sync_status': syncStatus.value,
        'updated_at': DateFormatter.toIsoString(DateTime.now().toUtc()),
      },
      where: 'id = ?',
      whereArgs: [productId],
    );
  }

  /// Memperbarui status & URL foto varian.
  Future<void> updateVariantImage({
    required String variantId,
    String? localImagePath,
    String? remoteImageUrl,
    required ImageSyncStatus syncStatus,
  }) async {
    final db = await _db;
    await db.update(
      DatabaseHelper.tableProductVariants,
      {
        'local_image_path': _cleanOptional(localImagePath),
        'remote_image_url': _cleanOptional(remoteImageUrl),
        'image_sync_status': syncStatus.value,
        'updated_at': DateFormatter.toIsoString(DateTime.now().toUtc()),
      },
      where: 'id = ?',
      whereArgs: [variantId],
    );
  }

  // ---------------------------------------------------------------------------
  // Agregasi & Alert Stok Menipis
  // ---------------------------------------------------------------------------

  /// Daftar varian dari produk aktif yang stoknya menipis (`current_stock <= min_stock`),
  /// diurutkan dari stok paling sedikit (habis duluan).
  Future<List<LowStockVariantItem>> getLowStockVariants({int? limit}) async {
    final db = await _db;
    final limitSql = limit != null ? 'LIMIT $limit' : '';
    final rows = await db.rawQuery('''
      SELECT
        v.*,
        p.name AS product_name,
        p.category AS product_category,
        p.material AS product_material,
        p.local_image_path AS product_local_image_path,
        p.remote_image_url AS product_remote_image_url
      FROM ${DatabaseHelper.tableProductVariants} v
      INNER JOIN ${DatabaseHelper.tableProducts} p
        ON p.id = v.product_id
      WHERE p.is_archived = 0
        AND v.current_stock <= v.min_stock
      ORDER BY v.current_stock ASC, (v.min_stock - v.current_stock) DESC, p.name ASC
      $limitSql
    ''');

    return rows.map((row) {
      return LowStockVariantItem(
        variant: VariantModel.fromMap(row),
        productName: row['product_name'] as String,
        productCategory: row['product_category'] as String,
        productMaterial: row['product_material'] as String?,
        productLocalImagePath: row['product_local_image_path'] as String?,
        productRemoteImageUrl: row['product_remote_image_url'] as String?,
      );
    }).toList();
  }

  /// Ringkasan KPI inventaris untuk Beranda & Laporan.
  Future<InventoryOverview> getInventoryOverview() async {
    final db = await _db;
    final productRows = await db.rawQuery('''
      SELECT COUNT(*) AS total_products
      FROM ${DatabaseHelper.tableProducts}
      WHERE is_archived = 0
    ''');

    final variantRows = await db.rawQuery('''
      SELECT
        COUNT(v.id) AS total_variants,
        COALESCE(SUM(v.current_stock), 0) AS total_current_stock,
        COALESCE(SUM(v.defect_stock), 0) AS total_defect_stock,
        COALESCE(SUM(CASE WHEN v.current_stock <= v.min_stock THEN 1 ELSE 0 END), 0) AS low_stock_count,
        COALESCE(SUM(CASE WHEN v.current_stock <= 0 THEN 1 ELSE 0 END), 0) AS out_of_stock_count
      FROM ${DatabaseHelper.tableProductVariants} v
      INNER JOIN ${DatabaseHelper.tableProducts} p
        ON p.id = v.product_id
      WHERE p.is_archived = 0
    ''');

    final pRow = productRows.first;
    final vRow = variantRows.first;

    return InventoryOverview(
      totalProducts: _asInt(pRow['total_products']),
      totalVariants: _asInt(vRow['total_variants']),
      totalCurrentStockPcs: _asInt(vRow['total_current_stock']),
      totalDefectStockPcs: _asInt(vRow['total_defect_stock']),
      lowStockVariantCount: _asInt(vRow['low_stock_count']),
      outOfStockVariantCount: _asInt(vRow['out_of_stock_count']),
    );
  }

  String? _cleanOptional(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  int _asInt(Object? value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString()) ?? 0;
  }
}
