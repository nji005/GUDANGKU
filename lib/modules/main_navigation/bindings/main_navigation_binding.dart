import 'package:get/get.dart';

import '../../../data/repositories/product_repository.dart';
import '../../../data/repositories/stock_repository.dart';
import '../../../data/services/image_storage_service.dart';
import '../../../data/services/report_export_service.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../history/controllers/history_controller.dart';
import '../../opname_report/controllers/opname_report_controller.dart';
import '../../products/controllers/products_controller.dart';
import '../controllers/main_navigation_controller.dart';

/// Binding utama saat aplikasi dibuka — mendaftarkan repository, service,
/// controller shell navigasi, serta seluruh 4 controller tab utama.
class MainNavigationBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<ProductRepository>()) {
      Get.put<ProductRepository>(ProductRepository(), permanent: true);
    }
    if (!Get.isRegistered<StockRepository>()) {
      Get.put<StockRepository>(StockRepository(), permanent: true);
    }
    if (!Get.isRegistered<ImageStorageService>()) {
      Get.put<ImageStorageService>(ImageStorageService(), permanent: true);
    }
    if (!Get.isRegistered<ReportExportService>()) {
      Get.put<ReportExportService>(
        ReportExportService(
          productRepository: Get.find<ProductRepository>(),
          stockRepository: Get.find<StockRepository>(),
        ),
        permanent: true,
      );
    }
    Get.put<DashboardController>(DashboardController());
    Get.put<ProductsController>(ProductsController());
    Get.put<HistoryController>(HistoryController());
    Get.put<OpnameReportController>(OpnameReportController());
    Get.put<MainNavigationController>(MainNavigationController());
  }
}
