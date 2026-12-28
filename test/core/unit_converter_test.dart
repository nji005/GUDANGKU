import 'package:flutter_test/flutter_test.dart';
import 'package:gudangku/core/constants/app_units.dart';
import 'package:gudangku/core/utils/unit_converter.dart';

void main() {
  group('UnitConverter', () {
    test('konversi PCS, LUSIN, dan KODI ke Pcs sesuai aturan bisnis', () {
      expect(UnitConverter.toPcs(1, StockUnit.pcs), 1);
      expect(UnitConverter.toPcs(7, StockUnit.pcs), 7);
      expect(UnitConverter.toPcs(1, StockUnit.lusin), 12);
      expect(UnitConverter.toPcs(3, StockUnit.lusin), 36);
      expect(UnitConverter.toPcs(1, StockUnit.kodi), 20);
      expect(UnitConverter.toPcs(2, StockUnit.kodi), 40);
      expect(UnitConverter.toPcs(0, StockUnit.kodi), 0);
    });

    test('toPcsFromCode mendukung input case-insensitive dan fallback PCS', () {
      expect(UnitConverter.toPcsFromCode(2, 'kodi'), 40);
      expect(UnitConverter.toPcsFromCode(2, 'LUSIN'), 24);
      expect(UnitConverter.toPcsFromCode(5, 'pcs'), 5);
      expect(UnitConverter.toPcsFromCode(5, 'UNKNOWN'), 5);
    });

    test('fromPcs dan breakdownFromPcs memecah satuan grosir dengan akurat', () {
      expect(UnitConverter.fromPcs(24, StockUnit.lusin), 2.0);
      expect(UnitConverter.fromPcs(30, StockUnit.kodi), 1.5);

      final kodiBreakdown = UnitConverter.breakdownFromPcs(45, StockUnit.kodi);
      expect(kodiBreakdown.fullUnits, 2);
      expect(kodiBreakdown.remainderPcs, 5);
      expect(kodiBreakdown.totalPcs, 45);

      final lusinBreakdown =
          UnitConverter.breakdownFromPcs(25, StockUnit.lusin);
      expect(lusinBreakdown.fullUnits, 2);
      expect(lusinBreakdown.remainderPcs, 1);
      expect(lusinBreakdown.totalPcs, 25);
    });

    test('formatConversionPreview dan formatDualUnit menghasilkan teks rapi', () {
      expect(UnitConverter.formatConversionPreview(5, StockUnit.pcs), '5 pcs');
      expect(
        UnitConverter.formatConversionPreview(2, StockUnit.kodi),
        '2 Kodi = 40 pcs',
      );
      expect(
        UnitConverter.formatConversionPreview(3, StockUnit.lusin),
        '3 Lusin = 36 pcs',
      );

      expect(UnitConverter.formatDualUnit(15), '15 pcs');
      expect(UnitConverter.formatDualUnit(40), '40 pcs (2 Kodi)');
      expect(UnitConverter.formatDualUnit(45), '45 pcs (2 Kodi 5 pcs)');
      expect(
        UnitConverter.formatDualUnit(26, preferredUnit: StockUnit.lusin),
        '26 pcs (2 Lusin 2 pcs)',
      );
    });
  });
}
