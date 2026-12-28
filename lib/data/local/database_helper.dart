import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Pengelola database SQLite lokal (`gudangku.db`) sebagai Primary Source of Truth.
/// Mengaktifkan `PRAGMA foreign_keys = ON`, memakai UUID TEXT sebagai primary key,
/// serta menyediakan tabel `products`, `product_variants`, dan `stock_movements`.
class DatabaseHelper {
  DatabaseHelper._internal();

  static final DatabaseHelper instance = DatabaseHelper._internal();

  static const String databaseName = 'gudangku.db';
  static const int databaseVersion = 1;

  static const String tableProducts = 'products';
  static const String tableProductVariants = 'product_variants';
  static const String tableStockMovements = 'stock_movements';

  Database? _database;

  /// Mengembalikan instance database yang sudah terbuka atau membukanya jika belum.
  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    _database = await _openDefaultDatabase();
    return _database!;
  }

  /// Membuka database pada lokasi kustom (berguna untuk isolasi unit test / in-memory DB).
  Future<Database> openAtPath(
    String path, {
    bool singleInstance = false,
  }) async {
    await close();
    _database = await openDatabase(
      path,
      version: databaseVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      singleInstance: singleInstance,
    );
    return _database!;
  }

  Future<Database> _openDefaultDatabase() async {
    final dbDir = await getDatabasesPath();
    final dbPath = p.join(dbDir, databaseName);
    return openDatabase(
      dbPath,
      version: databaseVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();

    batch.execute('''
      CREATE TABLE $tableProducts (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        material TEXT,
        local_image_path TEXT,
        remote_image_url TEXT,
        image_sync_status TEXT DEFAULT 'NONE',
        is_archived INTEGER DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    batch.execute('''
      CREATE TABLE $tableProductVariants (
        id TEXT PRIMARY KEY,
        product_id TEXT NOT NULL,
        sku TEXT UNIQUE NOT NULL,
        color_name TEXT NOT NULL,
        color_hex TEXT,
        size TEXT DEFAULT 'All Size',
        current_stock INTEGER NOT NULL DEFAULT 0,
        defect_stock INTEGER NOT NULL DEFAULT 0,
        min_stock INTEGER NOT NULL DEFAULT 5,
        rack_location TEXT,
        local_image_path TEXT,
        remote_image_url TEXT,
        image_sync_status TEXT DEFAULT 'NONE',
        updated_at TEXT NOT NULL,
        FOREIGN KEY (product_id) REFERENCES $tableProducts (id) ON DELETE CASCADE
      )
    ''');

    batch.execute('''
      CREATE TABLE $tableStockMovements (
        id TEXT PRIMARY KEY,
        variant_id TEXT NOT NULL,
        type TEXT NOT NULL,
        unit_input TEXT NOT NULL,
        unit_qty INTEGER NOT NULL,
        qty_change INTEGER NOT NULL,
        stock_before INTEGER NOT NULL,
        stock_after INTEGER NOT NULL,
        note TEXT,
        created_at TEXT NOT NULL,
        FOREIGN KEY (variant_id) REFERENCES $tableProductVariants (id) ON DELETE CASCADE
      )
    ''');

    batch.execute(
      'CREATE INDEX idx_variants_product_id '
      'ON $tableProductVariants(product_id)',
    );
    batch.execute(
      'CREATE INDEX idx_movements_variant_id '
      'ON $tableStockMovements(variant_id)',
    );
    batch.execute(
      'CREATE INDEX idx_movements_created_at '
      'ON $tableStockMovements(created_at DESC)',
    );

    await batch.commit(noResult: true);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Disiapkan untuk migrasi skema versi mendatang tanpa kehilangan data.
  }

  /// Menutup koneksi database aktif.
  Future<void> close() async {
    if (_database != null && _database!.isOpen) {
      await _database!.close();
    }
    _database = null;
  }
}
