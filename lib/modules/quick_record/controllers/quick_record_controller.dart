import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_units.dart';
import '../../../core/utils/unit_converter.dart';
import '../../../data/models/stock_movement_model.dart';
import '../../../data/models/variant_model.dart';
import '../../../data/repositories/product_repository.dart';
import '../../../data/repositories/stock_repository.dart';
import '../../dashboard/controllers/dashboard_controller.dart';
import '../../history/controllers/history_controller.dart';
import '../../opname_report/controllers/opname_report_controller.dart';
import '../../products/controllers/product_detail_controller.dart';
import '../../products/controllers/products_controller.dart';

/// Hasil penyimpanan transaksi Catat Cepat untuk umpan balik UI.
class QuickRecordSubmitResult {
  const QuickRecordSubmitResult({
    required this.success,
    required this.message,
  });

  final bool success;
  final String message;
}

/// Controller untuk layar Catat Stok Cepat (Batch Input per Warna).
class QuickRecordController extends GetxController {
  QuickRecordController({
    this.initialProductId,
    MovementType initialType = MovementType.stockIn,
    ProductRepository? productRepository,
    StockRepository? stockRepository,
  })  : _productRepository = productRepository ?? Get.find<ProductRepository>(),
        _stockRepository = stockRepository ?? Get.find<StockRepository>(),
        movementType = initialType.obs;

  final String? initialProductId;
  final ProductRepository _productRepository;
  final StockRepository _stockRepository;

  final TextEditingController noteController = TextEditingController();

  final Rx<MovementType> movementType;
  final Rx<StockUnit> selectedUnit = StockUnit.pcs.obs;
  final RxList<ProductWithSummary> allProducts = <ProductWithSummary>[].obs;
  final Rxn<ProductWithSummary> selectedProduct = Rxn<ProductWithSummary>();
  final RxMap<String, int> variantQuantities = <String, int>{}.obs;
  final RxBool isLoading = false.obs;
  final RxBool isSaving = false.obs;

  @override
  void onInit() {
    super.onInit();
    loadProducts();
  }

  @override
  void onClose() {
    noteController.dispose();
    super.onClose();
  }

  List<VariantModel> get variants =>
      selectedProduct.value?.variants ?? const <VariantModel>[];

  int qtyFor(String variantId) => variantQuantities[variantId] ?? 0;

  int pcsFor(String variantId) =>
      UnitConverter.toPcs(qtyFor(variantId), selectedUnit.value);

  int get activeColorCount {
    var count = 0;
    for (final v in variants) {
      if (qtyFor(v.id) > 0) count++;
    }
    return count;
  }

  int get totalUnits {
    var sum = 0;
    for (final v in variants) {
      sum += qtyFor(v.id);
    }
    return sum;
  }

  int get totalPcs => UnitConverter.toPcs(totalUnits, selectedUnit.value);

  bool get hasChanges => activeColorCount > 0;

  bool get isIncoming => movementType.value == MovementType.stockIn;

  bool get isOutgoing => movementType.value == MovementType.stockOut;

  bool get isToDefect => movementType.value == MovementType.toDefect;

  String get signPrefix => isIncoming ? '+' : '-';

  String get summaryPrefix {
    switch (movementType.value) {
      case MovementType.stockIn:
        return 'Total Tambahan';
      case MovementType.stockOut:
        return 'Total Keluar';
      case MovementType.toDefect:
        return 'Total Pindah BS';
      case MovementType.adjust:
      case MovementType.defectOut:
        return 'Total';
    }
  }

  String get notePlaceholder {
    switch (movementType.value) {
      case MovementType.stockIn:
        return 'Catatan: Kiriman dari Konveksi Pak Budi...';
      case MovementType.stockOut:
        return 'Catatan: Order Shopee / Reseller...';
      case MovementType.toDefect:
        return 'Catatan: Jahitan lepas / noda kain...';
      case MovementType.adjust:
      case MovementType.defectOut:
        return 'Catatan transaksi (opsional)...';
    }
  }

  String get primaryRackLabel {
    final racks = variants
        .map((v) => v.rackLocation?.trim() ?? '')
        .where((r) => r.isNotEmpty)
        .toSet()
        .toList();
    if (racks.isEmpty) return '';
    return racks.first;
  }

  /// True jika jumlah yang diinput melebihi `current_stock` pada mode Keluar / Pindah BS.
  bool isExceedingStock(VariantModel variant) {
    if (isIncoming) return false;
    final requestedPcs = pcsFor(variant.id);
    return requestedPcs > variant.currentStock;
  }

  bool get hasAnyStockExceeded => variants.any(isExceedingStock);

  /// Memuat seluruh produk aktif beserta variannya dan memilih produk awal.
  Future<void> loadProducts() async {
    isLoading.value = true;
    try {
      final loaded = await _productRepository.getProductsWithSummary(
        includeVariants: true,
      );
      allProducts.assignAll(loaded);

      if (loaded.isEmpty) {
        selectedProduct.value = null;
        variantQuantities.clear();
        return;
      }

      ProductWithSummary? match;
      final targetId = selectedProduct.value?.product.id ?? initialProductId;
      if (targetId != null && targetId.isNotEmpty) {
        for (final item in loaded) {
          if (item.product.id == targetId) {
            match = item;
            break;
          }
        }
      }
      match ??= loaded.firstWhere(
        (item) => item.variants.isNotEmpty,
        orElse: () => loaded.first,
      );

      _applySelectedProduct(match, resetQuantities: true);
    } finally {
      isLoading.value = false;
    }
  }

  void selectProduct(ProductWithSummary product) {
    _applySelectedProduct(product, resetQuantities: true);
  }

  void _applySelectedProduct(
    ProductWithSummary product, {
    required bool resetQuantities,
  }) {
    selectedProduct.value = product;
    if (resetQuantities) {
      final initialMap = <String, int>{};
      for (final variant in product.variants) {
        initialMap[variant.id] = 0;
      }
      variantQuantities.assignAll(initialMap);
    }
  }

  void setMovementType(MovementType type) {
    if (movementType.value == type) return;
    movementType.value = type;
  }

  void setUnit(StockUnit unit) {
    if (selectedUnit.value == unit) return;
    selectedUnit.value = unit;
  }

  void increment(String variantId) {
    final current = qtyFor(variantId);
    variantQuantities[variantId] = current + 1;
  }

  void decrement(String variantId) {
    final current = qtyFor(variantId);
    if (current > 0) {
      variantQuantities[variantId] = current - 1;
    }
  }

  void setQuantity(String variantId, int qty) {
    variantQuantities[variantId] = qty < 0 ? 0 : qty;
  }

  /// Menyimpan seluruh perubahan varian secara atomik melalui [StockRepository].
  Future<QuickRecordSubmitResult> submitTransaction() async {
    if (isSaving.value) {
      return const QuickRecordSubmitResult(
        success: false,
        message: 'Sedang menyimpan transaksi...',
      );
    }

    final product = selectedProduct.value;
    if (product == null || variants.isEmpty) {
      return const QuickRecordSubmitResult(
        success: false,
        message: 'Pilih produk yang memiliki minimal satu varian warna.',
      );
    }

    final items = <BatchStockMovementItem>[];
    for (final variant in variants) {
      final qty = qtyFor(variant.id);
      if (qty > 0) {
        items.add(
          BatchStockMovementItem(
            variantId: variant.id,
            unitInput: selectedUnit.value,
            unitQty: qty,
          ),
        );
      }
    }

    if (items.isEmpty) {
      return const QuickRecordSubmitResult(
        success: false,
        message: 'Masukkan jumlah minimal untuk 1 warna terlebih dahulu.',
      );
    }

    isSaving.value = true;
    try {
      final recorded = await _stockRepository.recordBatchMovement(
        type: movementType.value,
        items: items,
        batchNote: noteController.text.trim(),
      );

      final recordedPcs = recorded.fold<int>(
        0,
        (sum, m) => sum + m.qtyChange.abs(),
      );
      final sign = isIncoming ? '+' : '-';

      // Refresh reaktif seluruh controller aktif (Katalog, Detail Produk, dst.)
      await _refreshDependentControllers();

      return QuickRecordSubmitResult(
        success: true,
        message:
            'Berhasil mencatat $sign${UnitConverter.formatPcs(recordedPcs)} (${recorded.length} warna).',
      );
    } on InsufficientStockException catch (e) {
      return QuickRecordSubmitResult(
        success: false,
        message: e.toString(),
      );
    } on InvalidStockMovementException catch (e) {
      return QuickRecordSubmitResult(
        success: false,
        message: e.toString(),
      );
    } catch (e) {
      return QuickRecordSubmitResult(
        success: false,
        message: 'Gagal menyimpan transaksi: $e',
      );
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> _refreshDependentControllers() async {
    if (Get.isRegistered<DashboardController>()) {
      await Get.find<DashboardController>().loadDashboard();
    }
    if (Get.isRegistered<ProductsController>()) {
      await Get.find<ProductsController>().loadProducts();
    }
    if (Get.isRegistered<ProductDetailController>()) {
      await Get.find<ProductDetailController>().loadDetail();
    }
    if (Get.isRegistered<HistoryController>()) {
      await Get.find<HistoryController>().loadMovements();
    }
    if (Get.isRegistered<OpnameReportController>()) {
      await Get.find<OpnameReportController>().loadReport();
    }
  }
}
