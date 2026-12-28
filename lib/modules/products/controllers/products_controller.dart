import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../../data/repositories/product_repository.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../history/controllers/history_controller.dart';

/// Controller untuk layar Katalog Produk & Stok (`ProductCatalogView`).
class ProductsController extends GetxController {
  ProductsController({
    ProductRepository? productRepository,
  }) : _productRepository = productRepository ?? Get.find<ProductRepository>();

  static const List<String> defaultCategories = [
    'Semua',
    'Pashmina',
    'Segiempat',
    'Mukena',
    'Ciput',
  ];

  final ProductRepository _productRepository;

  final TextEditingController searchTextController = TextEditingController();

  final RxList<ProductWithSummary> products = <ProductWithSummary>[].obs;
  final RxList<String> categories = List<String>.from(defaultCategories).obs;
  final RxList<String> availableRacks = <String>[].obs;

  final RxString selectedCategory = 'Semua'.obs;
  final RxString searchQuery = ''.obs;
  final RxString selectedRack = ''.obs;
  final RxBool lowStockOnly = false.obs;
  final RxBool isLoading = false.obs;

  final RxInt totalActiveModels = 0.obs;
  final RxInt lowStockModelCount = 0.obs;
  int _loadRequestId = 0;

  @override
  void onInit() {
    super.onInit();
    loadProducts();
  }

  @override
  void onClose() {
    searchTextController.dispose();
    super.onClose();
  }

  bool get hasActiveFilters =>
      selectedCategory.value != 'Semua' ||
      searchQuery.value.trim().isNotEmpty ||
      lowStockOnly.value ||
      selectedRack.value.isNotEmpty;

  /// Memuat ulang katalog produk beserta ringkasan varian & daftar kategori.
  Future<void> loadProducts() async {
    final requestId = ++_loadRequestId;
    isLoading.value = true;
    try {
      // Muat seluruh produk aktif terlebih dahulu untuk angka badge & daftar rak.
      final allActive = await _productRepository.getProductsWithSummary(
        includeVariants: true,
      );
      if (requestId != _loadRequestId) return;

      totalActiveModels.value = allActive.length;
      lowStockModelCount.value =
          allActive.where((item) => item.hasLowStock).length;

      // Kumpulkan kategori default + kategori kustom dari database.
      final mergedCategories = <String>[...defaultCategories];
      final racksSet = <String>{};
      for (final item in allActive) {
        final cat = item.product.category.trim();
        if (cat.isNotEmpty &&
            !mergedCategories
                .any((existing) => existing.toLowerCase() == cat.toLowerCase())) {
          mergedCategories.add(cat);
        }
        for (final variant in item.variants) {
          final rack = variant.rackLocation?.trim();
          if (rack != null && rack.isNotEmpty) {
            racksSet.add(rack);
          }
        }
      }
      categories.assignAll(mergedCategories);
      final sortedRacks = racksSet.toList()..sort();
      availableRacks.assignAll(sortedRacks);

      // Query terfilter berdasarkan pencarian & kategori.
      final filtered = await _productRepository.getProductsWithSummary(
        searchQuery: searchQuery.value,
        category: selectedCategory.value,
        includeVariants: true,
      );
      if (requestId != _loadRequestId) return;

      final result = filtered.where((item) {
        if (lowStockOnly.value && !item.hasLowStock) {
          return false;
        }
        if (selectedRack.value.isNotEmpty) {
          final rackMatch = item.variants.any(
            (v) =>
                (v.rackLocation ?? '').trim().toLowerCase() ==
                selectedRack.value.toLowerCase(),
          );
          if (!rackMatch) return false;
        }
        return true;
      }).toList();

      products.assignAll(result);
    } finally {
      if (requestId == _loadRequestId) {
        isLoading.value = false;
      }
    }
  }

  Future<void> selectCategory(String category) async {
    if (selectedCategory.value == category) return;
    selectedCategory.value = category;
    await loadProducts();
  }

  Future<void> onSearchChanged(String value) async {
    searchQuery.value = value;
    await loadProducts();
  }

  Future<void> clearSearch() async {
    searchTextController.clear();
    searchQuery.value = '';
    await loadProducts();
  }

  Future<void> toggleLowStockOnly() async {
    lowStockOnly.value = !lowStockOnly.value;
    await loadProducts();
  }

  Future<void> setRackFilter(String rack) async {
    selectedRack.value = rack;
    await loadProducts();
  }

  Future<void> resetFilters() async {
    searchTextController.clear();
    searchQuery.value = '';
    selectedCategory.value = 'Semua';
    selectedRack.value = '';
    lowStockOnly.value = false;
    await loadProducts();
  }

  Future<void> openAddProduct() async {
    final result = await Get.toNamed<dynamic>(AppRoutes.productForm);
    if (result == true) {
      await loadProducts();
      await _syncSiblingTabs();
    }
  }

  Future<void> openProductDetail(String productId) async {
    await Get.toNamed<dynamic>(
      AppRoutes.productDetail,
      arguments: productId,
    );
    await loadProducts();
    await _syncSiblingTabs();
  }

  Future<void> _syncSiblingTabs() async {
    if (Get.isRegistered<DashboardController>()) {
      await Get.find<DashboardController>().loadDashboard();
    }
    if (Get.isRegistered<HistoryController>()) {
      await Get.find<HistoryController>().loadMovements();
    }
  }
}
