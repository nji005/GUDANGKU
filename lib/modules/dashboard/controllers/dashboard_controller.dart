import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../../data/models/stock_movement_model.dart';
import '../../../data/repositories/product_repository.dart';
import '../../../data/repositories/stock_repository.dart';
import '../../main_navigation/controllers/main_navigation_controller.dart';
import '../../products/controllers/products_controller.dart';

/// Controller untuk layar Beranda (`DashboardView`) berbasis data SQLite real-time.
class DashboardController extends GetxController {
  DashboardController({
    ProductRepository? productRepository,
    StockRepository? stockRepository,
  })  : _productRepository = productRepository ?? Get.find<ProductRepository>(),
        _stockRepository = stockRepository ?? Get.find<StockRepository>();

  final ProductRepository _productRepository;
  final StockRepository _stockRepository;

  final Rx<InventoryOverview> overview = const InventoryOverview(
    totalProducts: 0,
    totalVariants: 0,
    totalCurrentStockPcs: 0,
    totalDefectStockPcs: 0,
    lowStockVariantCount: 0,
    outOfStockVariantCount: 0,
  ).obs;

  final Rx<TodayMovementSummary> todaySummary = const TodayMovementSummary(
    totalInPcs: 0,
    totalOutPcs: 0,
    movementCount: 0,
  ).obs;

  final RxList<LowStockVariantItem> lowStockItems = <LowStockVariantItem>[].obs;
  final RxBool isLoading = false.obs;

  int _loadRequestId = 0;

  @override
  void onInit() {
    super.onInit();
    loadDashboard();
  }

  /// Memuat ulang KPI gudang, ringkasan harian WIB, dan daftar varian stok menipis.
  Future<void> loadDashboard() async {
    final requestId = ++_loadRequestId;
    isLoading.value = true;
    try {
      final results = await Future.wait<dynamic>([
        _productRepository.getInventoryOverview(),
        _stockRepository.getTodaySummary(),
        _productRepository.getLowStockVariants(limit: 5),
      ]);
      if (requestId != _loadRequestId) return;

      overview.value = results[0] as InventoryOverview;
      todaySummary.value = results[1] as TodayMovementSummary;
      lowStockItems.assignAll(results[2] as List<LowStockVariantItem>);
    } finally {
      if (requestId == _loadRequestId) {
        isLoading.value = false;
      }
    }
  }

  /// Membuka layar Catat Cepat dengan mode transaksi (`IN` / `OUT`) & produk opsional.
  Future<void> openQuickRecord({
    required MovementType type,
    String? productId,
  }) async {
    await Get.toNamed<dynamic>(
      AppRoutes.quickRecord,
      arguments: <String, dynamic>{
        'initialType': type,
        'productId': ?productId,
      },
    );
    await loadDashboard();
  }

  /// Membuka detail produk dari item peringatan stok menipis.
  Future<void> openProductDetail(String productId) async {
    await Get.toNamed<dynamic>(
      AppRoutes.productDetail,
      arguments: productId,
    );
    await loadDashboard();
  }

  /// Membuka tab Katalog Produk dengan filter Stok Menipis aktif.
  Future<void> openAllLowStock() async {
    if (Get.isRegistered<ProductsController>()) {
      final productsCtrl = Get.find<ProductsController>();
      productsCtrl.lowStockOnly.value = true;
      await productsCtrl.loadProducts();
    }
    if (Get.isRegistered<MainNavigationController>()) {
      Get.find<MainNavigationController>().switchTab(1);
    } else {
      await Get.toNamed<dynamic>(AppRoutes.products);
    }
  }

  /// Membuka form tambah produk pertama saat gudang masih kosong.
  Future<void> openAddFirstProduct() async {
    final created = await Get.toNamed<dynamic>(AppRoutes.productForm);
    if (created == true) {
      await loadDashboard();
      if (Get.isRegistered<ProductsController>()) {
        await Get.find<ProductsController>().loadProducts();
      }
    }
  }
}
