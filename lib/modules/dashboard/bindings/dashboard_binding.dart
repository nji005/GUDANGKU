import 'package:get/get.dart';

import '../../../data/repositories/product_repository.dart';
import '../../../data/repositories/stock_repository.dart';
import '../controllers/dashboard_controller.dart';

/// Binding untuk rute Beranda standalone.
class DashboardBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<ProductRepository>()) {
      Get.lazyPut<ProductRepository>(() => ProductRepository(), fenix: true);
    }
    if (!Get.isRegistered<StockRepository>()) {
      Get.lazyPut<StockRepository>(() => StockRepository(), fenix: true);
    }
    Get.lazyPut<DashboardController>(() => DashboardController());
  }
}
