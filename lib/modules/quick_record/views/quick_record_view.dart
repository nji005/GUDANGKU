// GetX 4.x uses package:flutter/material.dart internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_units.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/unit_converter.dart';
import '../../../data/models/stock_movement_model.dart';
import '../../../data/models/variant_model.dart';
import '../../../data/repositories/product_repository.dart';
import '../../../shared/widgets/app_product_image.dart';
import '../../../shared/widgets/color_swatch_badge.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../controllers/quick_record_controller.dart';

/// Layar Catat Stok Cepat (Batch Input per Warna) — mengacu pada `catat_stok_cepat/screen.png`.
class QuickRecordView extends GetView<QuickRecordController> {
  const QuickRecordView({super.key});

  static const Color _successText = Color(0xFF047857);
  static const Color _errorText = Color(0xFFB91C1C);
  static const Color _warningText = Color(0xFFB45309);

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Top Bar: Close circle button + Centered Title
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.md,
                AppSpacing.xl,
                AppSpacing.md,
              ),
              child: Row(
                children: [
                  Material(
                    color: AppColors.surface,
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: () => Get.back<void>(),
                      customBorder: const CircleBorder(),
                      child: const SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      'Catat Stok Cepat',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
            ),

            // Scrollable Body
            Expanded(
              child: Obx(() {
                if (controller.isLoading.value &&
                    controller.allProducts.isEmpty) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  );
                }

                final selected = controller.selectedProduct.value;
                final activeType = controller.movementType.value;
                final activeUnit = controller.selectedUnit.value;

                return ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xl,
                    AppSpacing.xs,
                    AppSpacing.xl,
                    AppSpacing.xxl,
                  ),
                  children: [
                    // Segmented Control Pill: Barang Masuk | Barang Keluar
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.xs),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: AppRadius.fullBorder,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _TransactionTypeTab(
                              label: 'Barang Masuk',
                              dotColor: AppColors.success,
                              isSelected: activeType == MovementType.stockIn,
                              onTap: () => controller.setMovementType(
                                MovementType.stockIn,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: _TransactionTypeTab(
                              label: 'Barang Keluar',
                              dotColor: AppColors.error,
                              isSelected: activeType == MovementType.stockOut,
                              onTap: () => controller.setMovementType(
                                MovementType.stockOut,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Opsi Tambahan: Pindah ke Stok BS (TO_DEFECT)
                    _DefectModeTogglePill(
                      isSelected: activeType == MovementType.toDefect,
                      onTap: () =>
                          controller.setMovementType(MovementType.toDefect),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Product Selector Card
                    if (selected == null)
                      EmptyStateWidget(
                        icon: Icons.inventory_2_outlined,
                        title: 'Belum ada produk',
                        subtitle:
                            'Tambahkan produk dan varian warna terlebih dahulu sebelum mencatat stok.',
                        actionLabel: 'Tambah Produk',
                        onAction: () async {
                          final created = await Get.toNamed<dynamic>(
                            AppRoutes.productForm,
                          );
                          if (created == true) {
                            await controller.loadProducts();
                          }
                        },
                      )
                    else ...[
                      _ProductSelectorCard(
                        item: selected,
                        rackLabel: controller.primaryRackLabel,
                        onTap: () => _showProductPickerSheet(context),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Unit Selector Row: Pcs (1), Lusin (12), Kodi (20)
                      Text(
                        'Pilih Satuan Input',
                        style: textTheme.titleMedium?.copyWith(fontSize: 15),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          for (var i = 0; i < StockUnit.values.length; i++) ...[
                            if (i > 0) const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: _UnitPillOption(
                                unit: StockUnit.values[i],
                                isSelected: activeUnit == StockUnit.values[i],
                                onTap: () =>
                                    controller.setUnit(StockUnit.values[i]),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Batch Variant List
                      Text(
                        'Masukkan Jumlah per Warna',
                        style: textTheme.titleMedium?.copyWith(fontSize: 15),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      if (selected.variants.isEmpty)
                        EmptyStateWidget(
                          icon: Icons.palette_outlined,
                          title: 'Belum ada varian warna',
                          subtitle:
                              'Produk ini belum memiliki varian warna. Tambahkan varian terlebih dahulu.',
                          actionLabel: '+ Tambah Varian',
                          onAction: () async {
                            final added = await Get.toNamed<dynamic>(
                              AppRoutes.variantForm,
                              arguments: {'product': selected.product},
                            );
                            if (added == true) {
                              await controller.loadProducts();
                            }
                          },
                        )
                      else
                        Column(
                          children: [
                            for (var i = 0;
                                i < selected.variants.length;
                                i++) ...[
                              if (i > 0) const SizedBox(height: AppSpacing.md),
                              _VariantBatchRow(
                                variant: selected.variants[i],
                                qty: controller.qtyFor(selected.variants[i].id),
                                pcsDelta:
                                    controller.pcsFor(selected.variants[i].id),
                                movementType: activeType,
                                exceedsStock: controller
                                    .isExceedingStock(selected.variants[i]),
                                onDecrement: () => controller
                                    .decrement(selected.variants[i].id),
                                onIncrement: () => controller
                                    .increment(selected.variants[i].id),
                                onTapNumber: () => _showManualQtyDialog(
                                  context,
                                  variant: selected.variants[i],
                                  currentQty: controller
                                      .qtyFor(selected.variants[i].id),
                                  unit: activeUnit,
                                ),
                              ),
                            ],
                          ],
                        ),

                      const SizedBox(height: AppSpacing.lg),

                      // Note Input Field
                      TextField(
                        controller: controller.noteController,
                        textCapitalization: TextCapitalization.sentences,
                        style: textTheme.bodyMedium,
                        decoration: InputDecoration(
                          hintText: controller.notePlaceholder,
                          filled: true,
                          fillColor: AppColors.surface,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                            vertical: AppSpacing.md,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: AppRadius.lgBorder,
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: AppRadius.lgBorder,
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: AppRadius.lgBorder,
                            borderSide: const BorderSide(
                              color: AppColors.primary,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              }),
            ),
          ],
        ),
      ),

      // Sticky Bottom Bar
      bottomNavigationBar: Obx(() {
        final activeColors = controller.activeColorCount;
        final totalUnits = controller.totalUnits;
        final totalPcs = controller.totalPcs;
        final unit = controller.selectedUnit.value;
        final sign = controller.signPrefix;
        final isSaving = controller.isSaving.value;

        final Color totalColor;
        if (totalPcs == 0) {
          totalColor = AppColors.textSecondary;
        } else if (controller.isIncoming) {
          totalColor = _successText;
        } else if (controller.isToDefect) {
          totalColor = _warningText;
        } else {
          totalColor = _errorText;
        }

        final unitSuffix = unit == StockUnit.pcs || totalUnits == 0
            ? ''
            : ' (${UnitConverter.formatNumber(totalUnits)} ${unit.label})';
        final totalDisplay = totalPcs == 0
            ? '0 pcs'
            : '$sign${UnitConverter.formatPcs(totalPcs)}$unitSuffix';

        return Container(
          decoration: const BoxDecoration(
            color: AppColors.background,
            border: Border(
              top: BorderSide(color: AppColors.border),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.md,
                AppSpacing.xl,
                AppSpacing.lg,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          '${controller.summaryPrefix}: $activeColors Warna',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.tabularStyle(
                            textTheme.labelSmall?.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Flexible(
                        child: Text(
                          totalDisplay,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: AppTheme.tabularStyle(
                            textTheme.titleSmall?.copyWith(color: totalColor),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      key: const Key('save_quick_record_button'),
                      onPressed: isSaving
                          ? null
                          : () => _handleSubmit(context),
                      child: isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.background,
                              ),
                            )
                          : const Text('Simpan Transaksi'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  Future<void> _handleSubmit(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await controller.submitTransaction();

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor:
            result.success ? AppColors.primary : AppColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );

    if (result.success) {
      Get.back<bool>(result: true);
    }
  }

  void _showProductPickerSheet(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    var query = '';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final all = controller.allProducts;
            final filtered = query.trim().isEmpty
                ? all
                : all.where((item) {
                    final q = query.trim().toLowerCase();
                    return item.product.name.toLowerCase().contains(q) ||
                        item.product.category.toLowerCase().contains(q) ||
                        (item.product.material ?? '').toLowerCase().contains(q);
                  }).toList();

            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.72,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xl,
                    AppSpacing.lg,
                    AppSpacing.xl,
                    AppSpacing.xl,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Pilih Produk', style: textTheme.titleLarge),
                          IconButton(
                            onPressed: () => Navigator.of(sheetContext).pop(),
                            icon: const Icon(Icons.close_rounded, size: 20),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextField(
                        onChanged: (val) => setModalState(() => query = val),
                        decoration: const InputDecoration(
                          hintText: 'Cari nama model atau bahan...',
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            size: 20,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Flexible(
                        child: filtered.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.symmetric(vertical: 24),
                                child: Center(
                                  child: Text('Produk tidak ditemukan'),
                                ),
                              )
                            : ListView.separated(
                                shrinkWrap: true,
                                itemCount: filtered.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: AppSpacing.sm),
                                itemBuilder: (_, index) {
                                  final item = filtered[index];
                                  final isCurrent =
                                      controller.selectedProduct.value?.product
                                              .id ==
                                          item.product.id;

                                  return Material(
                                    color: isCurrent
                                        ? AppColors.accentSoft
                                        : AppColors.surface,
                                    borderRadius: AppRadius.lgBorder,
                                    child: InkWell(
                                      borderRadius: AppRadius.lgBorder,
                                      onTap: () {
                                        controller.selectProduct(item);
                                        Navigator.of(sheetContext).pop();
                                      },
                                      child: Padding(
                                        padding:
                                            const EdgeInsets.all(AppSpacing.md),
                                        child: Row(
                                          children: [
                                            AppProductImage(
                                              localImagePath:
                                                  item.product.localImagePath,
                                              remoteImageUrl:
                                                  item.product.remoteImageUrl,
                                              width: 44,
                                              height: 44,
                                              borderRadius: AppRadius.mdBorder,
                                              placeholderIconSize: 20,
                                            ),
                                            const SizedBox(
                                              width: AppSpacing.md,
                                            ),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    item.product.name,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: textTheme.titleSmall,
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    '${item.variantCount} Varian • ${UnitConverter.formatPcs(item.totalCurrentStock)}',
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: AppTheme.tabularStyle(
                                                      textTheme.labelSmall,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if (isCurrent)
                                              const Icon(
                                                Icons.check_circle_rounded,
                                                size: 20,
                                                color: AppColors.secondary,
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showManualQtyDialog(
    BuildContext context, {
    required VariantModel variant,
    required int currentQty,
    required StockUnit unit,
  }) async {
    final result = await showDialog<int>(
      context: context,
      builder: (_) => _ManualQtyDialog(
        colorName: variant.colorName,
        currentQty: currentQty,
        unit: unit,
      ),
    );

    if (result != null) {
      controller.setQuantity(variant.id, result);
    }
  }
}

class _ManualQtyDialog extends StatefulWidget {
  const _ManualQtyDialog({
    required this.colorName,
    required this.currentQty,
    required this.unit,
  });

  final String colorName;
  final int currentQty;
  final StockUnit unit;

  @override
  State<_ManualQtyDialog> createState() => _ManualQtyDialogState();
}

class _ManualQtyDialogState extends State<_ManualQtyDialog> {
  late final TextEditingController _inputCtrl;

  @override
  void initState() {
    super.initState();
    _inputCtrl = TextEditingController(
      text: widget.currentQty > 0 ? widget.currentQty.toString() : '',
    );
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Jumlah ${widget.colorName}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Masukkan jumlah dalam satuan ${widget.unit.label} (1 ${widget.unit.label} = ${widget.unit.multiplier} pcs).',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            key: const Key('manual_qty_input'),
            controller: _inputCtrl,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: AppTheme.tabularStyle(
              Theme.of(context).textTheme.titleMedium,
            ),
            decoration: InputDecoration(
              hintText: '0',
              suffixText: widget.unit.label,
            ),
            onSubmitted: (val) {
              Navigator.of(context).pop(int.tryParse(val) ?? 0);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: () {
            final parsed = int.tryParse(_inputCtrl.text.trim()) ?? 0;
            Navigator.of(context).pop(parsed);
          },
          child: const Text('Terapkan'),
        ),
      ],
    );
  }
}

class _TransactionTypeTab extends StatelessWidget {
  const _TransactionTypeTab({
    required this.label,
    required this.dotColor,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final Color dotColor;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? AppColors.primary : Colors.transparent,
      borderRadius: AppRadius.fullBorder,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.fullBorder,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: isSelected
                            ? AppColors.background
                            : AppColors.textSecondary,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DefectModeTogglePill extends StatelessWidget {
  const _DefectModeTogglePill({
    required this.isSelected,
    required this.onTap,
  });

  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? AppColors.primary : AppColors.surface,
      borderRadius: AppRadius.fullBorder,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.fullBorder,
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.warning,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  'Pindah ke Stok BS (Cacat)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: isSelected
                            ? AppColors.background
                            : AppColors.textSecondary,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductSelectorCard extends StatelessWidget {
  const _ProductSelectorCard({
    required this.item,
    required this.rackLabel,
    required this.onTap,
  });

  final ProductWithSummary item;
  final String rackLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final meta = rackLabel.isEmpty
        ? '${item.variantCount} Varian'
        : '${item.variantCount} Varian • $rackLabel';

    return Material(
      color: AppColors.surface,
      borderRadius: AppRadius.lgBorder,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.lgBorder,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              AppProductImage(
                localImagePath: item.product.localImagePath,
                remoteImageUrl: item.product.remoteImageUrl,
                width: 48,
                height: 48,
                borderRadius: AppRadius.mdBorder,
                placeholderIconSize: 22,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item.product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.tabularStyle(textTheme.labelSmall),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Ganti',
                    style: textTheme.labelSmall?.copyWith(
                      color: AppColors.secondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: AppColors.secondary,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UnitPillOption extends StatelessWidget {
  const _UnitPillOption({
    required this.unit,
    required this.isSelected,
    required this.onTap,
  });

  final StockUnit unit;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? AppColors.primary : AppColors.surface,
      borderRadius: AppRadius.fullBorder,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.fullBorder,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          alignment: Alignment.center,
          child: Text(
            '${unit.label} (${unit.multiplier})',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.tabularStyle(
              Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected
                        ? AppColors.background
                        : AppColors.textSecondary,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VariantBatchRow extends StatelessWidget {
  const _VariantBatchRow({
    required this.variant,
    required this.qty,
    required this.pcsDelta,
    required this.movementType,
    required this.exceedsStock,
    required this.onDecrement,
    required this.onIncrement,
    required this.onTapNumber,
  });

  final VariantModel variant;
  final int qty;
  final int pcsDelta;
  final MovementType movementType;
  final bool exceedsStock;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final VoidCallback onTapNumber;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isIncoming = movementType == MovementType.stockIn;
    final isToDefect = movementType == MovementType.toDefect;

    final Color previewColor;
    final String previewText;
    if (exceedsStock) {
      previewColor = const Color(0xFFB91C1C);
      previewText = '-$pcsDelta pcs (Stok kurang!)';
    } else if (isIncoming) {
      previewColor = const Color(0xFF047857);
      previewText = '+${UnitConverter.formatPcs(pcsDelta)}';
    } else if (isToDefect) {
      previewColor = const Color(0xFFB45309);
      previewText = '-${UnitConverter.formatPcs(pcsDelta)} → BS';
    } else {
      previewColor = const Color(0xFFB91C1C);
      previewText = '-${UnitConverter.formatPcs(pcsDelta)}';
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: AppRadius.lgBorder,
        border: Border.all(
          color: exceedsStock ? AppColors.error : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          ColorSwatchBadge(colorHex: variant.colorHex, size: 16),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  variant.colorName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  '${variant.size} • Stok: ${UnitConverter.formatPcs(variant.currentStock)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.tabularStyle(textTheme.labelSmall),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: AppRadius.fullBorder,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      button: true,
                      label: 'Kurangi ${variant.colorName}',
                      child: InkWell(
                        key: Key('stepper_dec_${variant.id}'),
                        onTap: onDecrement,
                        customBorder: const CircleBorder(),
                        child: const SizedBox(
                          width: 44,
                          height: 44,
                          child: Icon(
                            Icons.remove_rounded,
                            size: 18,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    Semantics(
                      button: true,
                      label: 'Ketik jumlah ${variant.colorName}',
                      child: InkWell(
                        key: Key('stepper_val_${variant.id}'),
                        onTap: onTapNumber,
                        borderRadius: AppRadius.smBorder,
                        child: Container(
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 44,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          alignment: Alignment.center,
                          child: Text(
                            '$qty',
                            style: AppTheme.tabularStyle(textTheme.titleSmall),
                          ),
                        ),
                      ),
                    ),
                    Semantics(
                      button: true,
                      label: 'Tambah ${variant.colorName}',
                      child: InkWell(
                        key: Key('stepper_inc_${variant.id}'),
                        onTap: onIncrement,
                        customBorder: const CircleBorder(),
                        child: const SizedBox(
                          width: 44,
                          height: 44,
                          child: Icon(
                            Icons.add_rounded,
                            size: 18,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (qty > 0) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  previewText,
                  style: AppTheme.tabularStyle(
                    textTheme.labelSmall?.copyWith(
                      color: previewColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
