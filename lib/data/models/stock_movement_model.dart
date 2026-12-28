import '../../core/constants/app_units.dart';
import '../../core/utils/date_formatter.dart';

/// Jenis mutasi pada immutable stock ledger (`stock_movements`).
enum MovementType {
  stockIn('IN', 'Barang Masuk'),
  stockOut('OUT', 'Barang Keluar'),
  adjust('ADJUST', 'Penyesuaian Opname'),
  toDefect('TO_DEFECT', 'Pindah ke Cacat (BS)'),
  defectOut('DEFECT_OUT', 'Cacat (BS) Keluar');

  const MovementType(this.value, this.label);

  final String value;
  final String label;

  static MovementType fromValue(String raw) {
    final normalized = raw.trim().toUpperCase();
    for (final type in MovementType.values) {
      if (type.value == normalized) {
        return type;
      }
    }
    throw ArgumentError.value(raw, 'raw', 'Tipe mutasi stok tidak dikenal');
  }
}

/// Model baris riwayat mutasi stok (`stock_movements`).
/// Bersifat permanen (immutable ledger) untuk audit kartu stok.
class StockMovementModel {
  const StockMovementModel({
    required this.id,
    required this.variantId,
    required this.type,
    required this.unitInput,
    required this.unitQty,
    required this.qtyChange,
    required this.stockBefore,
    required this.stockAfter,
    this.note,
    required this.createdAt,
  });

  final String id;
  final String variantId;
  final MovementType type;
  final StockUnit unitInput;
  final int unitQty;
  final int qtyChange;
  final int stockBefore;
  final int stockAfter;
  final String? note;
  final DateTime createdAt;

  factory StockMovementModel.fromMap(Map<String, Object?> map) {
    return StockMovementModel(
      id: map['id'] as String,
      variantId: map['variant_id'] as String,
      type: MovementType.fromValue(map['type'] as String),
      unitInput: StockUnit.fromCode(map['unit_input'] as String),
      unitQty: map['unit_qty'] as int,
      qtyChange: map['qty_change'] as int,
      stockBefore: map['stock_before'] as int,
      stockAfter: map['stock_after'] as int,
      note: map['note'] as String?,
      createdAt: DateFormatter.parseIso(map['created_at'] as String),
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'variant_id': variantId,
      'type': type.value,
      'unit_input': unitInput.code,
      'unit_qty': unitQty,
      'qty_change': qtyChange,
      'stock_before': stockBefore,
      'stock_after': stockAfter,
      'note': note,
      'created_at': DateFormatter.toIsoString(createdAt),
    };
  }

  StockMovementModel copyWith({
    String? id,
    String? variantId,
    MovementType? type,
    StockUnit? unitInput,
    int? unitQty,
    int? qtyChange,
    int? stockBefore,
    int? stockAfter,
    String? note,
    bool clearNote = false,
    DateTime? createdAt,
  }) {
    return StockMovementModel(
      id: id ?? this.id,
      variantId: variantId ?? this.variantId,
      type: type ?? this.type,
      unitInput: unitInput ?? this.unitInput,
      unitQty: unitQty ?? this.unitQty,
      qtyChange: qtyChange ?? this.qtyChange,
      stockBefore: stockBefore ?? this.stockBefore,
      stockAfter: stockAfter ?? this.stockAfter,
      note: clearNote ? null : (note ?? this.note),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is StockMovementModel &&
        other.id == id &&
        other.variantId == variantId &&
        other.type == type &&
        other.unitInput == unitInput &&
        other.unitQty == unitQty &&
        other.qtyChange == qtyChange &&
        other.stockBefore == stockBefore &&
        other.stockAfter == stockAfter &&
        other.note == note &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        variantId,
        type,
        unitInput,
        unitQty,
        qtyChange,
        stockBefore,
        stockAfter,
        note,
        createdAt,
      );

  @override
  String toString() {
    return 'StockMovementModel(id: $id, variantId: $variantId, '
        'type: ${type.value}, qtyChange: $qtyChange, '
        '$stockBefore -> $stockAfter)';
  }
}
