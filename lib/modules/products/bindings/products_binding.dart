import 'package:get/get.dart';

import '../../../data/repositories/product_repository.dart';
import '../../../data/repositories/stock_repository.dart';
import '../../../data/services/image_storage_service.dart';
import '../controllers/product_detail_controller.dart';
import '../controllers/products_controller.dart';

/// Binding untuk rute katalog produk standalone.
class ProductsBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<ProductRepository>()) {
      Get.lazyPut<ProductRepository>(() => ProductRepository(), fenix: true);
    }
    if (!Get.isRegistered<StockRepository>()) {
      Get.lazyPut<StockRepository>(() => StockRepository(), fenix: true);
    }
    if (!Get.isRegistered<ImageStorageService>()) {
      Get.lazyPut<ImageStorageService>(
        () => ImageStorageService(),
        fenix: true,
      );
    }
    Get.lazyPut<ProductsController>(() => ProductsController());
  }
}

/// Binding untuk layar Detail Produk & Varian.
class ProductDetailBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<ProductRepository>()) {
      Get.lazyPut<ProductRepository>(() => ProductRepository(), fenix: true);
    }
    final productId = (Get.arguments is String) ? Get.arguments as String : '';
    Get.lazyPut<ProductDetailController>(
      () => ProductDetailController(productId: productId),
    );
  }
}
