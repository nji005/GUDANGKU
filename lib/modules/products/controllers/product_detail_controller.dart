import 'package:get/get.dart';

import '../../../core/routes/app_routes.dart';
import '../../../data/models/variant_model.dart';
import '../../../data/repositories/product_repository.dart';

/// Controller untuk layar Detail Produk & Varian (`ProductDetailView`).
class ProductDetailController extends GetxController {
  ProductDetailController({
    required this.productId,
    ProductRepository? productRepository,
  }) : _productRepository = productRepository ?? Get.find<ProductRepository>();

  final String productId;
  final ProductRepository _productRepository;

  final Rxn<ProductWithSummary> detail = Rxn<ProductWithSummary>();
  final RxBool isLoading = false.obs;
  final RxString selectedSize = 'Semua Ukuran'.obs;

  @override
  void onInit() {
    super.onInit();
    loadDetail();
  }

  List<String> get availableSizes {
    final variants = detail.value?.variants ?? const <VariantModel>[];
    final sizes = <String>['Semua Ukuran'];
    for (final v in variants) {
      final s = v.size.trim();
      if (s.isNotEmpty && !sizes.contains(s)) {
        sizes.add(s);
      }
    }
    return sizes;
  }

  List<VariantModel> get filteredVariants {
    final variants = detail.value?.variants ?? const <VariantModel>[];
    if (selectedSize.value == 'Semua Ukuran') {
      return variants;
    }
    return variants
        .where((v) => v.size.trim() == selectedSize.value)
        .toList();
  }

  String get primaryRackLabel {
    final variants = detail.value?.variants ?? const <VariantModel>[];
    final racks = variants
        .map((v) => v.rackLocation?.trim() ?? '')
        .where((r) => r.isNotEmpty)
        .toSet()
        .toList();
    if (racks.isEmpty) return 'Belum diatur';
    if (racks.length == 1) return racks.first;
    return '${racks.first} (+${racks.length - 1})';
  }

  Future<void> loadDetail() async {
    isLoading.value = true;
    try {
      final loaded = await _productRepository.getProductDetail(productId);
      detail.value = loaded;
      if (!availableSizes.contains(selectedSize.value)) {
        selectedSize.value = 'Semua Ukuran';
      }
    } finally {
      isLoading.value = false;
    }
  }

  void setSizeFilter(String size) {
    selectedSize.value = size;
  }

  Future<void> openEditProduct() async {
    final current = detail.value;
    if (current == null) return;
    final result = await Get.toNamed<dynamic>(
      AppRoutes.productForm,
      arguments: current.product,
    );
    if (result == true) {
      await loadDetail();
    }
  }

  Future<void> openAddVariant() async {
    final current = detail.value;
    if (current == null) return;
    final result = await Get.toNamed<dynamic>(
      AppRoutes.variantForm,
      arguments: {
        'product': current.product,
      },
    );
    if (result == true) {
      await loadDetail();
    }
  }

  Future<void> openEditVariant(VariantModel variant) async {
    final current = detail.value;
    if (current == null) return;
    final result = await Get.toNamed<dynamic>(
      AppRoutes.variantForm,
      arguments: {
        'product': current.product,
        'variant': variant,
      },
    );
    if (result == true) {
      await loadDetail();
    }
  }

  Future<void> openQuickRecord() async {
    await Get.toNamed<dynamic>(
      AppRoutes.quickRecord,
      arguments: productId,
    );
    await loadDetail();
  }

  /// Soft delete produk (`is_archived = 1`) sehingga riwayat kartu stok tetap utuh.
  Future<void> archiveProduct() async {
    await _productRepository.archiveProduct(productId);
    Get.back<bool>(result: true);
  }
}
