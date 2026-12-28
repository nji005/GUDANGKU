import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../products/controllers/products_controller.dart';

/// Controller shell navigasi utama (4 tab: Beranda, Produk, Riwayat, Laporan).
/// Aplikasi langsung terbuka tanpa layar login.
class MainNavigationController extends GetxController {
  MainNavigationController({int initialIndex = 0})
      : currentIndex = initialIndex.obs;

  final RxInt currentIndex;

  void switchTab(int index) {
    if (index < 0 || index > 3) return;
    currentIndex.value = index;

    if (index == 1 && Get.isRegistered<ProductsController>()) {
      Get.find<ProductsController>().loadProducts();
    }
  }

  Future<void> openQuickRecord() async {
    await Get.toNamed<dynamic>(AppRoutes.quickRecord);
    if (Get.isRegistered<ProductsController>()) {
      await Get.find<ProductsController>().loadProducts();
    }
  }
}
