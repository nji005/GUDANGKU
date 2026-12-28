import 'package:get/get.dart';

import '../../../data/repositories/stock_repository.dart';
import '../controllers/history_controller.dart';

/// Binding untuk rute Riwayat / Kartu Stok standalone.
class HistoryBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<StockRepository>()) {
      Get.lazyPut<StockRepository>(() => StockRepository(), fenix: true);
    }
    Get.lazyPut<HistoryController>(() => HistoryController());
  }
}
