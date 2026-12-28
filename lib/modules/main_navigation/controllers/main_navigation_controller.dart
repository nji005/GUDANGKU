import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../history/controllers/history_controller.dart';
import '../../opname_report/controllers/opname_report_controller.dart';
import '../../products/controllers/products_controller.dart';

/// Controller shell navigasi utama (4 tab: Beranda, Produk, Riwayat, Laporan).
/// Aplikasi langsung terbuka ke Beranda tanpa layar login.
class MainNavigationController extends GetxController {
  MainNavigationController({int initialIndex = 0})
      : currentIndex = initialIndex.obs;

  final RxInt currentIndex;

  void switchTab(int index) {
    if (index < 0 || index > 3) return;
    currentIndex.value = index;

    if (index == 0 && Get.isRegistered<DashboardController>()) {
      Get.find<DashboardController>().loadDashboard();
    } else if (index == 1 && Get.isRegistered<ProductsController>()) {
      Get.find<ProductsController>().loadProducts();
    } else if (index == 2 && Get.isRegistered<HistoryController>()) {
      Get.find<HistoryController>().loadMovements();
    } else if (index == 3 && Get.isRegistered<OpnameReportController>()) {
      Get.find<OpnameReportController>().loadReport();
    }
  }

  Future<void> openQuickRecord() async {
    await Get.toNamed<dynamic>(AppRoutes.quickRecord);
    await refreshAllTabs();
  }

  Future<void> refreshAllTabs() async {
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
  }
}
