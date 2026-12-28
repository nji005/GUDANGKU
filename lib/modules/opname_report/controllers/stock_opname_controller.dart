import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../core/utils/unit_converter.dart';
import '../../../data/models/product_model.dart';
import '../../../data/models/stock_movement_model.dart';
import '../../../data/models/variant_model.dart';
import '../../../data/repositories/product_repository.dart';
import '../../../data/repositories/stock_repository.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../history/controllers/history_controller.dart';
import '../../products/controllers/products_controller.dart';
import 'opname_report_controller.dart';

/// Baris gabungan produk + varian untuk daftar hitung fisik Stock Opname.
class OpnameVariantRow {
  const OpnameVariantRow({
    required this.product,
    required this.variant,
  });

  final ProductModel product;
  final VariantModel variant;
}

/// Hasil penyimpanan Stock Opname atomik.
class OpnameSubmitResult {
  const OpnameSubmitResult({
    required this.success,
    required this.message,
  });

  final bool success;
  final String message;
}

/// Controller untuk Mode Stock Opname (Hitung Fisik per Produk / per Rak).
class StockOpnameController extends GetxController {
  StockOpnameController({
    ProductRepository? productRepository,
    StockRepository? stockRepository,
  })  : _productRepository = productRepository ?? Get.find<ProductRepository>(),
        _stockRepository = stockRepository ?? Get.find<StockRepository>();

  final ProductRepository _productRepository;
  final StockRepository _stockRepository;

  final TextEditingController noteController = TextEditingController();

  final RxList<ProductWithSummary> allProducts = <ProductWithSummary>[].obs;
  final RxList<String> availableRacks = <String>[].obs;

  final RxString selectedProductId = ''.obs;
  final RxString selectedRack = ''.obs;
  final RxMap<String, int> actualCounts = <String, int>{}.obs;
  final RxBool isLoading = false.obs;
  final RxBool isSaving = false.obs;

  @override
  void onInit() {
    super.onInit();
    loadInventory();
  }

  @override
  void onClose() {
    noteController.dispose();
    super.onClose();
  }

  /// Seluruh baris varian yang tampil sesuai filter produk dan rak.
  List<OpnameVariantRow> get visibleRows {
    final rows = <OpnameVariantRow>[];
    final prodFilter = selectedProductId.value;
    final rackFilter = selectedRack.value.toLowerCase();

    for (final item in allProducts) {
      if (prodFilter.isNotEmpty && item.product.id != prodFilter) {
        continue;
      }
      for (final variant in item.variants) {
        if (rackFilter.isNotEmpty) {
          final vRack = (variant.rackLocation ?? '').trim().toLowerCase();
          if (vRack != rackFilter) continue;
        }
        rows.add(OpnameVariantRow(product: item.product, variant: variant));
      }
    }
    return rows;
  }

  List<OpnameVariantRow> get _allRows {
    final rows = <OpnameVariantRow>[];
    for (final item in allProducts) {
      for (final variant in item.variants) {
        rows.add(OpnameVariantRow(product: item.product, variant: variant));
      }
    }
    return rows;
  }

  int actualFor(VariantModel variant) =>
      actualCounts[variant.id] ?? variant.currentStock;

  int diffFor(VariantModel variant) =>
      actualFor(variant) - variant.currentStock;

  int get adjustedVariantCount {
    var count = 0;
    for (final row in _allRows) {
      if (diffFor(row.variant) != 0) count++;
    }
    return count;
  }

  int get totalNetDiffPcs {
    var net = 0;
    for (final row in _allRows) {
      net += diffFor(row.variant);
    }
    return net;
  }

  String get selectedProductLabel {
    final id = selectedProductId.value;
    if (id.isEmpty) return 'Semua Produk';
    for (final item in allProducts) {
      if (item.product.id == id) return item.product.name;
    }
    return 'Semua Produk';
  }

  Future<void> loadInventory() async {
    isLoading.value = true;
    try {
      final loaded = await _productRepository.getProductsWithSummary(
        includeVariants: true,
      );
      allProducts.assignAll(loaded);

      final racksSet = <String>{};
      final countsMap = <String, int>{};
      for (final item in loaded) {
        for (final variant in item.variants) {
          countsMap[variant.id] = variant.currentStock;
          final rack = variant.rackLocation?.trim();
          if (rack != null && rack.isNotEmpty) {
            racksSet.add(rack);
          }
        }
      }

      final sortedRacks = racksSet.toList()..sort();
      availableRacks.assignAll(sortedRacks);
      actualCounts.assignAll(countsMap);
    } finally {
      isLoading.value = false;
    }
  }

  void setProductFilter(String productId) {
    selectedProductId.value = productId;
  }

  void setRackFilter(String rack) {
    selectedRack.value = rack;
  }

  void incrementActual(VariantModel variant) {
    actualCounts[variant.id] = actualFor(variant) + 1;
  }

  void decrementActual(VariantModel variant) {
    final current = actualFor(variant);
    if (current > 0) {
      actualCounts[variant.id] = current - 1;
    }
  }

  void setActual(VariantModel variant, int value) {
    actualCounts[variant.id] = value < 0 ? 0 : value;
  }

  /// Menyimpan seluruh selisih opname dalam satu transaksi atomik bertipe `ADJUST`.
  Future<OpnameSubmitResult> saveOpname() async {
    if (isSaving.value) {
      return const OpnameSubmitResult(
        success: false,
        message: 'Sedang menyimpan hasil opname...',
      );
    }

    final adjustments = <BatchStockMovementItem>[];
    for (final row in _allRows) {
      final diff = diffFor(row.variant);
      if (diff != 0) {
        adjustments.add(
          BatchStockMovementItem.opnameAdjustment(
            variantId: row.variant.id,
            actualPhysicalStockPcs: actualFor(row.variant),
          ),
        );
      }
    }

    if (adjustments.isEmpty) {
      return const OpnameSubmitResult(
        success: false,
        message: 'Belum ada selisih fisik yang diubah.',
      );
    }

    isSaving.value = true;
    try {
      final defaultNote = selectedRack.value.isNotEmpty
          ? 'Hasil Stock Opname ${selectedRack.value}'
          : 'Hasil Stock Opname Gudang';
      final note = noteController.text.trim().isEmpty
          ? defaultNote
          : noteController.text.trim();

      final recorded = await _stockRepository.recordBatchMovement(
        type: MovementType.adjust,
        items: adjustments,
        batchNote: note,
      );

      final netDelta = recorded.fold<int>(0, (sum, m) => sum + m.qtyChange);
      final sign = netDelta >= 0 ? '+' : '-';

      await _refreshAllControllers();

      return OpnameSubmitResult(
        success: true,
        message:
            'Stock Opname tersimpan untuk ${recorded.length} varian (selisih bersih $sign${UnitConverter.formatPcs(netDelta.abs())}).',
      );
    } catch (error) {
      return OpnameSubmitResult(
        success: false,
        message: 'Gagal menyimpan Stock Opname: $error',
      );
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> _refreshAllControllers() async {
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
