import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gudangku/data/local/database_helper.dart';
import 'package:gudangku/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() async {
    Get.reset();
    await DatabaseHelper.instance.openAtPath(
      inMemoryDatabasePath,
      singleInstance: false,
    );
  });

  tearDown(() async {
    Get.reset();
    await DatabaseHelper.instance.close();
  });

  Future<void> flushDbAndPump(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets(
    'GudangkuApp langsung terbuka tanpa login dengan FloatingPillNavbar di lebar 390px',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const GudangkuApp());
      await flushDbAndPump(tester);

      // Langsung masuk ke Beranda tanpa layar login.
      expect(find.text('Beranda'), findsWidgets);
      expect(find.text('Produk'), findsOneWidget);
      expect(find.text('Riwayat'), findsOneWidget);
      expect(find.text('Laporan'), findsOneWidget);
      expect(find.text('Login'), findsNothing);

      // Pindah ke tab Produk dan pastikan katalog tampil tanpa overflow.
      await tester.tap(find.text('Produk'));
      await flushDbAndPump(tester);

      expect(find.text('Gudang Utama • Offline Siap'), findsWidgets);
      expect(find.text('Kelola Stok\nKerudung & Mukena'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
