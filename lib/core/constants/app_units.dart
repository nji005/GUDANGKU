/// Konstanta pengali satuan grosir & eceran tekstil.
class AppUnits {
  AppUnits._();

  static const int pcsMultiplier = 1;
  static const int lusinMultiplier = 12;
  static const int kodiMultiplier = 20;

  static const String pcsCode = 'PCS';
  static const String lusinCode = 'LUSIN';
  static const String kodiCode = 'KODI';
}

/// Satuan transaksi input stok yang didukung oleh Gudangku.
/// Semua saldo akhir di SQLite tetap disimpan dalam satuan dasar Pcs.
enum StockUnit {
  pcs(
    code: AppUnits.pcsCode,
    label: 'Pcs',
    multiplier: AppUnits.pcsMultiplier,
  ),
  lusin(
    code: AppUnits.lusinCode,
    label: 'Lusin',
    multiplier: AppUnits.lusinMultiplier,
  ),
  kodi(
    code: AppUnits.kodiCode,
    label: 'Kodi',
    multiplier: AppUnits.kodiMultiplier,
  );

  const StockUnit({
    required this.code,
    required this.label,
    required this.multiplier,
  });

  final String code;
  final String label;
  final int multiplier;

  /// Konversi kode string dari database (`PCS`, `LUSIN`, `KODI`) ke [StockUnit].
  static StockUnit fromCode(String code) {
    final normalized = code.trim().toUpperCase();
    for (final unit in StockUnit.values) {
      if (unit.code == normalized) {
        return unit;
      }
    }
    return StockUnit.pcs;
  }
}
