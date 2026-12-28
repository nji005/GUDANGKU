import 'package:flutter_test/flutter_test.dart';
import 'package:gudangku/core/utils/sku_generator.dart';

void main() {
  group('SkuGenerator', () {
    test('menghasilkan SKU standar tekstil muslimah (contoh: MKN-SLK-SGE-JMB)',
        () {
      final sku = SkuGenerator.generate(
        category: 'Mukena',
        material: 'Armani Silk',
        colorName: 'Sage Green',
        size: 'Jumbo',
      );
      expect(sku, 'MKN-SLK-SGE-JMB');
    });

    test('menggunakan preset warna dan dimensi kerudung segiempat', () {
      final sku = SkuGenerator.generate(
        category: 'Segiempat',
        material: 'Voal',
        colorName: 'Dusty Pink',
        size: '115x115',
      );
      expect(sku, 'SGE-VOL-DPK-115');
    });

    test('fallback ke nama produk jika bahan kosong dan singkatan warna kustom',
        () {
      final sku = SkuGenerator.generate(
        category: 'Pashmina',
        productName: 'Malay Plisket',
        colorName: 'Burgundy',
        size: 'All Size',
      );
      expect(sku, 'PSH-PLS-BRG-ALL');
    });

    test('ensureUnique menambahkan akhiran angka saat SKU bentrok', () {
      final existing = {'MKN-SLK-HTM-JMB', 'MKN-SLK-HTM-JMB-02'};

      expect(
        SkuGenerator.ensureUnique('MKN-SLK-SGE-JMB', existing),
        'MKN-SLK-SGE-JMB',
      );
      expect(
        SkuGenerator.ensureUnique('mkn-slk-htm-jmb', existing),
        'MKN-SLK-HTM-JMB-03',
      );
    });
  });
}
