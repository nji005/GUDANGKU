import 'package:get/get.dart';

import '../../../data/models/stock_movement_model.dart';
import '../../../data/repositories/product_repository.dart';
import '../../../data/repositories/stock_repository.dart';
import '../controllers/quick_record_controller.dart';

/// Binding untuk layar Catat Stok Cepat (`QuickRecordView`).
class QuickRecordBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<ProductRepository>()) {
      Get.lazyPut<ProductRepository>(() => ProductRepository(), fenix: true);
    }
    if (!Get.isRegistered<StockRepository>()) {
      Get.lazyPut<StockRepository>(() => StockRepository(), fenix: true);
    }

    String? initialProductId;
    var initialType = MovementType.stockIn;

    final args = Get.arguments;
    if (args is String) {
      initialProductId = args;
    } else if (args is Map) {
      if (args['productId'] is String) {
        initialProductId = args['productId'] as String;
      }
      if (args['initialType'] is MovementType) {
        initialType = args['initialType'] as MovementType;
      }
    }

    Get.lazyPut<QuickRecordController>(
      () => QuickRecordController(
        initialProductId: initialProductId,
        initialType: initialType,
      ),
    );
  }
}
