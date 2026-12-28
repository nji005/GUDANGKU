import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gudangku/data/local/database_helper.dart';
import 'package:gudangku/main.dart';
import 'package:gudangku/modules/dashboard/controllers/dashboard_controller.dart';
import 'package:gudangku/modules/history/controllers/history_controller.dart';
import 'package:gudangku/modules/opname_report/controllers/opname_report_controller.dart';
import 'package:gudangku/modules/products/controllers/products_controller.dart';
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

  Future<void> settleAllTabQueries(WidgetTester tester) async {
    await tester.runAsync(() async {
      if (Get.isRegistered<DashboardController>()) {
        await Get.find<DashboardController>().loadDashboard();
      }
      if (Get.isRegistered<ProductsController>()) {
        await Get.find<ProductsController>().loadProducts();
      }
      if (Get.isRegistered<HistoryController>()) {
        await Get.find<HistoryController>().loadMovements();
      }
      if (Get.isRegistered<OpnameReportController>()) {
        await Get.find<OpnameReportController>().loadReport();
      }
      await Future<void>.delayed(const Duration(milliseconds: 80));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  testWidgets(
    'GudangkuApp langsung terbuka tanpa login dengan seluruh 4 tab di lebar 390px',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const GudangkuApp());
      await settleAllTabQueries(tester);

      // Langsung masuk ke Beranda tanpa layar login.
      expect(find.text('Beranda'), findsWidgets);
      expect(find.text('Produk'), findsOneWidget);
      expect(find.text('Riwayat'), findsOneWidget);
      expect(find.text('Laporan'), findsOneWidget);
      expect(find.text('Login'), findsNothing);
      expect(find.text('Ringkasan Gudang\nHari Ini'), findsOneWidget);

      // Pindah ke tab Produk
      await tester.tap(find.text('Produk'));
      await settleAllTabQueries(tester);
      expect(find.text('Kelola Stok\nKerudung & Mukena'), findsOneWidget);

      // Pindah ke tab Riwayat
      await tester.tap(find.text('Riwayat'));
      await settleAllTabQueries(tester);
      expect(find.text('Kartu Stok'), findsOneWidget);

      // Pindah ke tab Laporan
      await tester.tap(find.text('Laporan'));
      await settleAllTabQueries(tester);
      expect(find.text('Laporan & Opname'), findsOneWidget);

      expect(tester.takeException(), isNull);
    },
  );
}
