import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/app_units.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/unit_converter.dart';
import '../local/database_helper.dart';
import '../models/stock_movement_model.dart';
import '../models/variant_model.dart';

/// Exception saat mutasi stok akan membuat saldo stok menjadi negatif.
class InsufficientStockException implements Exception {
  const InsufficientStockException({
    required this.variantId,
    required this.sku,
    required this.colorName,
    required this.availableStock,
    required this.requestedQtyPcs,
    this.isDefectStock = false,
  });

  final String variantId;
  final String sku;
  final String colorName;
  final int availableStock;
  final int requestedQtyPcs;
  final bool isDefectStock;

  @override
  String toString() {
    final stockLabel = isDefectStock ? 'stok cacat (BS)' : 'stok layak jual';
    return 'Stok tidak cukup untuk $colorName ($sku): '
        '$stockLabel tersedia $availableStock pcs, diminta $requestedQtyPcs pcs.';
  }
}

/// Exception saat varian yang diminta tidak ditemukan di database.
class VariantNotFoundException implements Exception {
  const VariantNotFoundException(this.variantId);

  final String variantId;

  @override
  String toString() => 'Varian dengan ID $variantId tidak ditemukan.';
}

/// Exception saat parameter mutasi stok tidak valid.
class InvalidStockMovementException implements Exception {
  const InvalidStockMovementException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Item input untuk `recordBatchMovement`.
class BatchStockMovementItem {
  const BatchStockMovementItem({
    required this.variantId,
    required this.unitInput,
    required this.unitQty,
    this.note,
    this.isAbsoluteTarget = false,
  });

  /// Factory khusus Stock Opname (`ADJUST`) berbasis jumlah fisik hasil hitung di rak.
  const BatchStockMovementItem.opnameAdjustment({
    required String variantId,
    required int actualPhysicalStockPcs,
    String? note,
  }) : this(
          variantId: variantId,
          unitInput: StockUnit.pcs,
          unitQty: actualPhysicalStockPcs,
          note: note,
          isAbsoluteTarget: true,
        );

  final String variantId;
  final StockUnit unitInput;

  /// Untuk `IN`, `OUT`, `TO_DEFECT`, `DEFECT_OUT`: harus > 0 (dalam [unitInput]).
  /// Untuk `ADJUST`:
  /// - Jika [isAbsoluteTarget] = `true`, berisi angka stok fisik akhir (Pcs, >= 0).
  /// - Jika [isAbsoluteTarget] = `false`, berisi delta bertanda (+ / -) dalam [unitInput].
  final int unitQty;
  final String? note;
  final bool isAbsoluteTarget;
}

/// Baris riwayat kartu stok yang sudah di-join dengan informasi varian & produk induk.
class StockMovementDetail {
  const StockMovementDetail({
    required this.movement,
    required this.productId,
    required this.productName,
    required this.productCategory,
    required this.sku,
    required this.colorName,
    this.colorHex,
    required this.size,
    this.rackLocation,
  });

  final StockMovementModel movement;
  final String productId;
  final String productName;
  final String productCategory;
  final String sku;
  final String colorName;
  final String? colorHex;
  final String size;
  final String? rackLocation;
}

/// Agregasi warna paling laris berdasarkan mutasi keluar (`OUT`).
class TopColorRecap {
  const TopColorRecap({
    required this.colorName,
    this.colorHex,
    required this.totalOutPcs,
    required this.transactionCount,
  });

  final String colorName;
  final String? colorHex;
  final int totalOutPcs;
  final int transactionCount;
}

/// Agregasi produk paling laris berdasarkan mutasi keluar (`OUT`).
class TopProductRecap {
  const TopProductRecap({
    required this.productId,
    required this.productName,
    required this.category,
    required this.totalOutPcs,
  });

  final String productId;
  final String productName;
  final String category;
  final int totalOutPcs;
}

/// Rekap mutasi stok bulanan untuk layar Laporan & Stock Opname.
class MonthlyStockRecap {
  const MonthlyStockRecap({
    required this.year,
    required this.month,
    required this.totalInPcs,
    required this.totalOutPcs,
    required this.totalAdjustNetPcs,
    required this.totalToDefectPcs,
    required this.totalDefectOutPcs,
    required this.movementCount,
    required this.topSellingColors,
    required this.topSellingProducts,
  });

  final int year;
  final int month;
  final int totalInPcs;
  final int totalOutPcs;
  final int totalAdjustNetPcs;
  final int totalToDefectPcs;
  final int totalDefectOutPcs;
  final int movementCount;
  final List<TopColorRecap> topSellingColors;
  final List<TopProductRecap> topSellingProducts;
}

/// Ringkasan pergerakan hari ini (WIB) untuk KPI Beranda.
class TodayMovementSummary {
  const TodayMovementSummary({
    required this.totalInPcs,
    required this.totalOutPcs,
    required this.movementCount,
  });

  final int totalInPcs;
  final int totalOutPcs;
  final int movementCount;
}

/// Repository untuk mutasi stok atomik, kartu stok permanen, dan rekap laporan.
class StockRepository {
  StockRepository({
    DatabaseHelper? databaseHelper,
    Uuid? uuid,
  })  : _dbHelper = databaseHelper ?? DatabaseHelper.instance,
        _uuid = uuid ?? const Uuid();

  final DatabaseHelper _dbHelper;
  final Uuid _uuid;

  Future<Database> get _db => _dbHelper.database;

  /// Mencatat mutasi stok untuk banyak varian sekaligus dalam SATU `db.transaction` atomik.
  ///
  /// - Membaca `current_stock` dan `defect_stock` terbaru di dalam transaksi.
  /// - Mencegah stok layak jual (`current_stock`) atau stok cacat (`defect_stock`) menjadi minus.
  /// - Jika satu varian saja gagal validasi (mis. stok kurang), seluruh transaksi
  ///   otomatis di-rollback oleh SQLite sehingga tidak ada perubahan parsial.
  Future<List<StockMovementModel>> recordBatchMovement({
    required MovementType type,
    required List<BatchStockMovementItem> items,
    String? batchNote,
    DateTime? timestamp,
  }) async {
    if (items.isEmpty) {
      throw const InvalidStockMovementException(
        'Minimal satu varian harus diisi untuk mencatat mutasi stok.',
      );
    }

    final db = await _db;
    final now = (timestamp ?? DateTime.now()).toUtc();
    final nowIso = DateFormatter.toIsoString(now);
    final recordedMovements = <StockMovementModel>[];

    await db.transaction((txn) async {
      for (final item in items) {
        final rows = await txn.query(
          DatabaseHelper.tableProductVariants,
          where: 'id = ?',
          whereArgs: [item.variantId],
          limit: 1,
        );

        if (rows.isEmpty) {
          throw VariantNotFoundException(item.variantId);
        }

        final variant = VariantModel.fromMap(rows.first);
        final currentStock = variant.currentStock;
        final defectStock = variant.defectStock;

        late int newCurrentStock;
        late int newDefectStock;
        late int stockBefore;
        late int stockAfter;
        late int qtyChange;
        late StockUnit recordedUnit;
        late int recordedUnitQty;

        switch (type) {
          case MovementType.stockIn:
            if (item.unitQty <= 0) {
              throw const InvalidStockMovementException(
                'Jumlah barang masuk harus lebih dari 0.',
              );
            }
            final deltaPcs = UnitConverter.toPcs(item.unitQty, item.unitInput);
            newCurrentStock = currentStock + deltaPcs;
            newDefectStock = defectStock;
            stockBefore = currentStock;
            stockAfter = newCurrentStock;
            qtyChange = deltaPcs;
            recordedUnit = item.unitInput;
            recordedUnitQty = item.unitQty;

          case MovementType.stockOut:
            if (item.unitQty <= 0) {
              throw const InvalidStockMovementException(
                'Jumlah barang keluar harus lebih dari 0.',
              );
            }
            final requestedPcs =
                UnitConverter.toPcs(item.unitQty, item.unitInput);
            if (currentStock - requestedPcs < 0) {
              throw InsufficientStockException(
                variantId: variant.id,
                sku: variant.sku,
                colorName: variant.colorName,
                availableStock: currentStock,
                requestedQtyPcs: requestedPcs,
              );
            }
            newCurrentStock = currentStock - requestedPcs;
            newDefectStock = defectStock;
            stockBefore = currentStock;
            stockAfter = newCurrentStock;
            qtyChange = -requestedPcs;
            recordedUnit = item.unitInput;
            recordedUnitQty = item.unitQty;

          case MovementType.toDefect:
            if (item.unitQty <= 0) {
              throw const InvalidStockMovementException(
                'Jumlah barang cacat (BS) harus lebih dari 0.',
              );
            }
            final defectPcs =
                UnitConverter.toPcs(item.unitQty, item.unitInput);
            if (currentStock - defectPcs < 0) {
              throw InsufficientStockException(
                variantId: variant.id,
                sku: variant.sku,
                colorName: variant.colorName,
                availableStock: currentStock,
                requestedQtyPcs: defectPcs,
              );
            }
            newCurrentStock = currentStock - defectPcs;
            newDefectStock = defectStock + defectPcs;
            stockBefore = currentStock;
            stockAfter = newCurrentStock;
            qtyChange = -defectPcs;
            recordedUnit = item.unitInput;
            recordedUnitQty = item.unitQty;

          case MovementType.defectOut:
            if (item.unitQty <= 0) {
              throw const InvalidStockMovementException(
                'Jumlah barang cacat (BS) keluar harus lebih dari 0.',
              );
            }
            final outPcs = UnitConverter.toPcs(item.unitQty, item.unitInput);
            if (defectStock - outPcs < 0) {
              throw InsufficientStockException(
                variantId: variant.id,
                sku: variant.sku,
                colorName: variant.colorName,
                availableStock: defectStock,
                requestedQtyPcs: outPcs,
                isDefectStock: true,
              );
            }
            newCurrentStock = currentStock;
            newDefectStock = defectStock - outPcs;
            stockBefore = defectStock;
            stockAfter = newDefectStock;
            qtyChange = -outPcs;
            recordedUnit = item.unitInput;
            recordedUnitQty = item.unitQty;

          case MovementType.adjust:
            if (item.isAbsoluteTarget) {
              final targetPcs =
                  UnitConverter.toPcs(item.unitQty, item.unitInput);
              if (targetPcs < 0) {
                throw const InvalidStockMovementException(
                  'Hasil hitung stok opname tidak boleh negatif.',
                );
              }
              final deltaPcs = targetPcs - currentStock;
              if (deltaPcs == 0) {
                // Tidak ada selisih fisik; lewati pencatatan mutasi kosong.
                continue;
              }
              newCurrentStock = targetPcs;
              newDefectStock = defectStock;
              stockBefore = currentStock;
              stockAfter = targetPcs;
              qtyChange = deltaPcs;
              recordedUnit = StockUnit.pcs;
              recordedUnitQty = deltaPcs.abs();
            } else {
              if (item.unitQty == 0) {
                continue;
              }
              final deltaPcs =
                  UnitConverter.toPcs(item.unitQty, item.unitInput);
              if (currentStock + deltaPcs < 0) {
                throw InsufficientStockException(
                  variantId: variant.id,
                  sku: variant.sku,
                  colorName: variant.colorName,
                  availableStock: currentStock,
                  requestedQtyPcs: deltaPcs.abs(),
                );
              }
              newCurrentStock = currentStock + deltaPcs;
              newDefectStock = defectStock;
              stockBefore = currentStock;
              stockAfter = newCurrentStock;
              qtyChange = deltaPcs;
              recordedUnit = item.unitInput;
              recordedUnitQty = item.unitQty.abs();
            }
        }

        await txn.update(
          DatabaseHelper.tableProductVariants,
          {
            'current_stock': newCurrentStock,
            'defect_stock': newDefectStock,
            'updated_at': nowIso,
          },
          where: 'id = ?',
          whereArgs: [variant.id],
        );

        final resolvedNote = _cleanOptional(item.note) ??
            _cleanOptional(batchNote);

        final movement = StockMovementModel(
          id: _uuid.v4(),
          variantId: variant.id,
          type: type,
          unitInput: recordedUnit,
          unitQty: recordedUnitQty,
          qtyChange: qtyChange,
          stockBefore: stockBefore,
          stockAfter: stockAfter,
          note: resolvedNote,
          createdAt: now,
        );

        await txn.insert(
          DatabaseHelper.tableStockMovements,
          movement.toMap(),
          conflictAlgorithm: ConflictAlgorithm.abort,
        );

        recordedMovements.add(movement);
      }
    });

    return recordedMovements;
  }

  /// Shortcut untuk mencatat satu mutasi stok tunggal secara atomik.
  Future<StockMovementModel?> recordMovement({
    required MovementType type,
    required BatchStockMovementItem item,
    DateTime? timestamp,
  }) async {
    final result = await recordBatchMovement(
      type: type,
      items: [item],
      timestamp: timestamp,
    );
    return result.isEmpty ? null : result.first;
  }

  // ---------------------------------------------------------------------------
  // Query Riwayat / Kartu Stok (Immutable Ledger)
  // ---------------------------------------------------------------------------

  /// Mengambil riwayat kartu stok lengkap dengan filter tipe, rentang tanggal,
  /// varian/produk tertentu, dan pencarian kata kunci.
  Future<List<StockMovementDetail>> getStockMovements({
    MovementType? type,
    String? variantId,
    String? productId,
    DateTime? startDate,
    DateTime? endDate,
    String? searchQuery,
    int? limit,
    int? offset,
  }) async {
    final db = await _db;
    final whereClauses = <String>[];
    final whereArgs = <Object?>[];

    if (type != null) {
      whereClauses.add('m.type = ?');
      whereArgs.add(type.value);
    }

    if (variantId != null && variantId.trim().isNotEmpty) {
      whereClauses.add('m.variant_id = ?');
      whereArgs.add(variantId.trim());
    }

    if (productId != null && productId.trim().isNotEmpty) {
      whereClauses.add('v.product_id = ?');
      whereArgs.add(productId.trim());
    }

    if (startDate != null) {
      whereClauses.add('m.created_at >= ?');
      whereArgs.add(DateFormatter.toIsoString(startDate));
    }

    if (endDate != null) {
      whereClauses.add('m.created_at <= ?');
      whereArgs.add(DateFormatter.toIsoString(endDate));
    }

    final cleanSearch = searchQuery?.trim();
    if (cleanSearch != null && cleanSearch.isNotEmpty) {
      final likePattern = '%${cleanSearch.toLowerCase()}%';
      whereClauses.add('''
        (
          LOWER(p.name) LIKE ?
          OR LOWER(v.color_name) LIKE ?
          OR LOWER(v.sku) LIKE ?
          OR LOWER(COALESCE(m.note, '')) LIKE ?
        )
      ''');
      whereArgs.addAll([likePattern, likePattern, likePattern, likePattern]);
    }

    final whereSql =
        whereClauses.isEmpty ? '' : 'WHERE ${whereClauses.join(' AND ')}';
    final limitSql = limit != null ? 'LIMIT $limit' : '';
    final offsetSql = offset != null ? 'OFFSET $offset' : '';

    final rows = await db.rawQuery('''
      SELECT
        m.*,
        v.product_id,
        v.sku,
        v.color_name,
        v.color_hex,
        v.size,
        v.rack_location,
        p.name AS product_name,
        p.category AS product_category
      FROM ${DatabaseHelper.tableStockMovements} m
      INNER JOIN ${DatabaseHelper.tableProductVariants} v
        ON v.id = m.variant_id
      INNER JOIN ${DatabaseHelper.tableProducts} p
        ON p.id = v.product_id
      $whereSql
      ORDER BY m.created_at DESC
      $limitSql $offsetSql
    ''', whereArgs);

    return rows.map((row) {
      return StockMovementDetail(
        movement: StockMovementModel.fromMap(row),
        productId: row['product_id'] as String,
        productName: row['product_name'] as String,
        productCategory: row['product_category'] as String,
        sku: row['sku'] as String,
        colorName: row['color_name'] as String,
        colorHex: row['color_hex'] as String?,
        size: (row['size'] as String?) ?? 'All Size',
        rackLocation: row['rack_location'] as String?,
      );
    }).toList();
  }

  // ---------------------------------------------------------------------------
  // Rekap Bulanan, Top Warna Terlaris, & Ringkasan Harian WIB
  // ---------------------------------------------------------------------------

  /// Menghitung rekap stok bulanan (batas bulan mengikuti WIB / UTC+7)
  /// beserta top warna dan produk paling laris (`OUT`).
  Future<MonthlyStockRecap> getMonthlyRecap({
    required int year,
    required int month,
    int topLimit = 5,
  }) async {
    final startUtc = _wibMonthStartUtc(year, month);
    final endUtc = _wibMonthEndUtc(year, month);
    final startIso = DateFormatter.toIsoString(startUtc);
    final endIso = DateFormatter.toIsoString(endUtc);

    final db = await _db;
    final summaryRows = await db.rawQuery('''
      SELECT
        COUNT(*) AS movement_count,
        COALESCE(SUM(CASE WHEN type = 'IN' THEN qty_change ELSE 0 END), 0) AS total_in_pcs,
        COALESCE(SUM(CASE WHEN type = 'OUT' THEN ABS(qty_change) ELSE 0 END), 0) AS total_out_pcs,
        COALESCE(SUM(CASE WHEN type = 'ADJUST' THEN qty_change ELSE 0 END), 0) AS total_adjust_net_pcs,
        COALESCE(SUM(CASE WHEN type = 'TO_DEFECT' THEN ABS(qty_change) ELSE 0 END), 0) AS total_to_defect_pcs,
        COALESCE(SUM(CASE WHEN type = 'DEFECT_OUT' THEN ABS(qty_change) ELSE 0 END), 0) AS total_defect_out_pcs
      FROM ${DatabaseHelper.tableStockMovements}
      WHERE created_at >= ? AND created_at <= ?
    ''', [startIso, endIso]);

    final sRow = summaryRows.first;
    final topColors = await getTopSellingColors(
      startDate: startUtc,
      endDate: endUtc,
      limit: topLimit,
    );
    final topProducts = await getTopSellingProducts(
      startDate: startUtc,
      endDate: endUtc,
      limit: topLimit,
    );

    return MonthlyStockRecap(
      year: year,
      month: month,
      totalInPcs: _asInt(sRow['total_in_pcs']),
      totalOutPcs: _asInt(sRow['total_out_pcs']),
      totalAdjustNetPcs: _asInt(sRow['total_adjust_net_pcs']),
      totalToDefectPcs: _asInt(sRow['total_to_defect_pcs']),
      totalDefectOutPcs: _asInt(sRow['total_defect_out_pcs']),
      movementCount: _asInt(sRow['movement_count']),
      topSellingColors: topColors,
      topSellingProducts: topProducts,
    );
  }

  /// Daftar warna kain paling laris berdasarkan total Pcs keluar (`type = 'OUT'`).
  Future<List<TopColorRecap>> getTopSellingColors({
    DateTime? startDate,
    DateTime? endDate,
    int limit = 5,
  }) async {
    final db = await _db;
    final whereClauses = <String>["m.type = 'OUT'"];
    final whereArgs = <Object?>[];

    if (startDate != null) {
      whereClauses.add('m.created_at >= ?');
      whereArgs.add(DateFormatter.toIsoString(startDate));
    }
    if (endDate != null) {
      whereClauses.add('m.created_at <= ?');
      whereArgs.add(DateFormatter.toIsoString(endDate));
    }

    final rows = await db.rawQuery('''
      SELECT
        v.color_name,
        MAX(v.color_hex) AS color_hex,
        COALESCE(SUM(ABS(m.qty_change)), 0) AS total_out_pcs,
        COUNT(m.id) AS transaction_count
      FROM ${DatabaseHelper.tableStockMovements} m
      INNER JOIN ${DatabaseHelper.tableProductVariants} v
        ON v.id = m.variant_id
      WHERE ${whereClauses.join(' AND ')}
      GROUP BY LOWER(v.color_name)
      ORDER BY total_out_pcs DESC, v.color_name ASC
      LIMIT ?
    ''', [...whereArgs, limit]);

    return rows.map((row) {
      return TopColorRecap(
        colorName: row['color_name'] as String,
        colorHex: row['color_hex'] as String?,
        totalOutPcs: _asInt(row['total_out_pcs']),
        transactionCount: _asInt(row['transaction_count']),
      );
    }).toList();
  }

  /// Daftar produk paling laris berdasarkan total Pcs keluar (`type = 'OUT'`).
  Future<List<TopProductRecap>> getTopSellingProducts({
    DateTime? startDate,
    DateTime? endDate,
    int limit = 5,
  }) async {
    final db = await _db;
    final whereClauses = <String>["m.type = 'OUT'"];
    final whereArgs = <Object?>[];

    if (startDate != null) {
      whereClauses.add('m.created_at >= ?');
      whereArgs.add(DateFormatter.toIsoString(startDate));
    }
    if (endDate != null) {
      whereClauses.add('m.created_at <= ?');
      whereArgs.add(DateFormatter.toIsoString(endDate));
    }

    final rows = await db.rawQuery('''
      SELECT
        p.id AS product_id,
        p.name AS product_name,
        p.category AS category,
        COALESCE(SUM(ABS(m.qty_change)), 0) AS total_out_pcs
      FROM ${DatabaseHelper.tableStockMovements} m
      INNER JOIN ${DatabaseHelper.tableProductVariants} v
        ON v.id = m.variant_id
      INNER JOIN ${DatabaseHelper.tableProducts} p
        ON p.id = v.product_id
      WHERE ${whereClauses.join(' AND ')}
      GROUP BY p.id
      ORDER BY total_out_pcs DESC, p.name ASC
      LIMIT ?
    ''', [...whereArgs, limit]);

    return rows.map((row) {
      return TopProductRecap(
        productId: row['product_id'] as String,
        productName: row['product_name'] as String,
        category: row['category'] as String,
        totalOutPcs: _asInt(row['total_out_pcs']),
      );
    }).toList();
  }

  /// Ringkasan barang masuk & keluar hari ini dalam zona waktu WIB (UTC+7).
  Future<TodayMovementSummary> getTodaySummary({DateTime? now}) async {
    final wibNow = DateFormatter.toWib(now ?? DateTime.now());
    final dayStartUtc =
        DateTime.utc(wibNow.year, wibNow.month, wibNow.day)
            .subtract(const Duration(hours: 7));
    final dayEndUtc = dayStartUtc
        .add(const Duration(days: 1))
        .subtract(const Duration(milliseconds: 1));

    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT
        COUNT(*) AS movement_count,
        COALESCE(SUM(CASE WHEN type = 'IN' THEN qty_change ELSE 0 END), 0) AS total_in_pcs,
        COALESCE(SUM(CASE WHEN type = 'OUT' THEN ABS(qty_change) ELSE 0 END), 0) AS total_out_pcs
      FROM ${DatabaseHelper.tableStockMovements}
      WHERE created_at >= ? AND created_at <= ?
    ''', [
      DateFormatter.toIsoString(dayStartUtc),
      DateFormatter.toIsoString(dayEndUtc),
    ]);

    final row = rows.first;
    return TodayMovementSummary(
      totalInPcs: _asInt(row['total_in_pcs']),
      totalOutPcs: _asInt(row['total_out_pcs']),
      movementCount: _asInt(row['movement_count']),
    );
  }

  DateTime _wibMonthStartUtc(int year, int month) {
    return DateTime.utc(year, month, 1).subtract(const Duration(hours: 7));
  }

  DateTime _wibMonthEndUtc(int year, int month) {
    final nextMonthStartUtc = (month == 12
            ? DateTime.utc(year + 1, 1, 1)
            : DateTime.utc(year, month + 1, 1))
        .subtract(const Duration(hours: 7));
    return nextMonthStartUtc.subtract(const Duration(milliseconds: 1));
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
