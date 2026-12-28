import 'package:intl/intl.dart';

import '../constants/app_units.dart';

/// Hasil pemecahan jumlah Pcs ke satuan grosir (misal 45 pcs -> 2 Kodi + 5 Pcs).
class UnitBreakdown {
  const UnitBreakdown({
    required this.unit,
    required this.fullUnits,
    required this.remainderPcs,
  });

  final StockUnit unit;
  final int fullUnits;
  final int remainderPcs;

  int get totalPcs => (fullUnits * unit.multiplier) + remainderPcs;
}

/// Utilitas konversi satuan Pcs, Lusin (x12), dan Kodi (x20).
class UnitConverter {
  UnitConverter._();

  static final NumberFormat _numberFormat = NumberFormat('#,##0', 'id_ID');

  /// Mengonversi jumlah dalam [unit] ke satuan dasar Pcs.
  static int toPcs(int qty, StockUnit unit) => qty * unit.multiplier;

  /// Mengonversi jumlah berdasarkan kode satuan string (`PCS`, `LUSIN`, `KODI`).
  static int toPcsFromCode(int qty, String unitCode) {
    return toPcs(qty, StockUnit.fromCode(unitCode));
  }

  /// Mengonversi jumlah Pcs ke nilai desimal pada [unit] target.
  static double fromPcs(int pcs, StockUnit unit) => pcs / unit.multiplier;

  /// Memecah total Pcs menjadi jumlah satuan penuh + sisa Pcs.
  static UnitBreakdown breakdownFromPcs(int totalPcs, StockUnit unit) {
    final fullUnits = totalPcs ~/ unit.multiplier;
    final remainderPcs = totalPcs.remainder(unit.multiplier);
    return UnitBreakdown(
      unit: unit,
      fullUnits: fullUnits,
      remainderPcs: remainderPcs,
    );
  }

  /// Memformat angka integer dengan pemisah ribuan titik khas Indonesia.
  static String formatNumber(int value) => _numberFormat.format(value);

  /// Memformat stok dalam satuan Pcs (contoh: `1.250 pcs`).
  static String formatPcs(int pcs) => '${formatNumber(pcs)} pcs';

  /// Memformat pratinjau konversi untuk layar Catat Cepat.
  /// Contoh: `2 Kodi = 40 pcs` atau `5 Pcs`.
  static String formatConversionPreview(int qty, StockUnit unit) {
    final pcs = toPcs(qty, unit);
    if (unit == StockUnit.pcs) {
      return '${formatNumber(pcs)} pcs';
    }
    return '${formatNumber(qty)} ${unit.label} = ${formatNumber(pcs)} pcs';
  }

  /// Memformat stok ganda agar pemilik mudah membaca dalam Pcs dan Kodi/Lusin.
  /// Contoh: `45 pcs (2 Kodi 5 pcs)` atau `40 pcs (2 Kodi)`.
  static String formatDualUnit(
    int totalPcs, {
    StockUnit preferredUnit = StockUnit.kodi,
  }) {
    final baseText = formatPcs(totalPcs);
    if (preferredUnit == StockUnit.pcs ||
        totalPcs.abs() < preferredUnit.multiplier) {
      return baseText;
    }

    final breakdown = breakdownFromPcs(totalPcs.abs(), preferredUnit);
    final sign = totalPcs < 0 ? '-' : '';
    if (breakdown.remainderPcs == 0) {
      return '$baseText ($sign${formatNumber(breakdown.fullUnits)} ${preferredUnit.label})';
    }
    return '$baseText ($sign${formatNumber(breakdown.fullUnits)} ${preferredUnit.label} ${formatNumber(breakdown.remainderPcs)} pcs)';
  }
}
