import 'package:get/get.dart';

import '../../../data/repositories/product_repository.dart';
import '../../../data/repositories/stock_repository.dart';
import '../../../data/services/image_storage_service.dart';
import '../../../data/services/report_export_service.dart';
import '../controllers/opname_report_controller.dart';
import '../controllers/stock_opname_controller.dart';

/// Binding untuk rute Laporan & Opname standalone.
class OpnameReportBinding extends Bindings {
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
    if (!Get.isRegistered<ReportExportService>()) {
      Get.lazyPut<ReportExportService>(
        () => ReportExportService(
          productRepository: Get.find<ProductRepository>(),
          stockRepository: Get.find<StockRepository>(),
        ),
        fenix: true,
      );
    }
    Get.lazyPut<OpnameReportController>(() => OpnameReportController());
  }
}

/// Binding untuk layar Mode Stock Opname (Hitung Fisik).
class StockOpnameBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<ProductRepository>()) {
      Get.lazyPut<ProductRepository>(() => ProductRepository(), fenix: true);
    }
    if (!Get.isRegistered<StockRepository>()) {
      Get.lazyPut<StockRepository>(() => StockRepository(), fenix: true);
    }
    Get.lazyPut<StockOpnameController>(() => StockOpnameController());
  }
}
