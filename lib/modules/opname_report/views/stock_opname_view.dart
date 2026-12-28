// GetX 4.x uses package:flutter/material.dart internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/unit_converter.dart';
import '../../../data/models/variant_model.dart';
import '../../../shared/widgets/color_swatch_badge.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../controllers/stock_opname_controller.dart';

/// Layar Mode Stock Opname (Hitung Fisik per Produk / Rak).
/// Mencatat seluruh selisih fisik secara atomik sebagai mutasi `ADJUST`.
class StockOpnameView extends GetView<StockOpnameController> {
  const StockOpnameView({super.key});

  static const Color _successText = Color(0xFF047857);
  static const Color _errorText = Color(0xFFB91C1C);

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Get.back<void>(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Stock Opname'),
      ),
      body: Obx(() {
        if (controller.isLoading.value && controller.allProducts.isEmpty) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }

        final rows = controller.visibleRows;
        final racks = controller.availableRacks;
        final activeRack = controller.selectedRack.value;

        return Column(
          children: [
            // Filter Bar: Pilih Produk & Filter Rak
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.sm,
                AppSpacing.xl,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Material(
                      color: AppColors.surface,
                      borderRadius: AppRadius.fullBorder,
                      child: InkWell(
                        onTap: () => _showProductFilterSheet(context),
                        borderRadius: AppRadius.fullBorder,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 44),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.inventory_2_outlined,
                                size: 17,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  controller.selectedProductLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 18,
                                color: AppColors.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (racks.isNotEmpty)
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xl,
                  ),
                  children: [
                    _RackFilterChip(
                      label: 'Semua Rak',
                      isSelected: activeRack.isEmpty,
                      onTap: () => controller.setRackFilter(''),
                    ),
                    for (final rack in racks) ...[
                      const SizedBox(width: AppSpacing.sm),
                      _RackFilterChip(
                        label: rack,
                        isSelected: activeRack == rack,
                        onTap: () => controller.setRackFilter(rack),
                      ),
                    ],
                  ],
                ),
              ),

            const SizedBox(height: AppSpacing.sm),

            // Daftar Varian untuk Hitung Fisik
            Expanded(
              child: rows.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: EmptyStateWidget(
                        icon: Icons.fact_check_outlined,
                        title: 'Tidak ada varian untuk dihitung',
                        subtitle:
                            'Tambahkan produk/varian atau ubah filter produk & rak.',
                        actionLabel:
                            (controller.selectedProductId.value.isNotEmpty ||
                                    activeRack.isNotEmpty)
                                ? 'Reset Filter'
                                : null,
                        onAction: () {
                          controller.setProductFilter('');
                          controller.setRackFilter('');
                        },
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.xl,
                        AppSpacing.xs,
                        AppSpacing.xl,
                        AppSpacing.xxl,
                      ),
                      children: [
                        for (var i = 0; i < rows.length; i++) ...[
                          if (i > 0) const SizedBox(height: AppSpacing.md),
                          _OpnameRowCard(
                            row: rows[i],
                            actualCount: controller.actualFor(rows[i].variant),
                            diff: controller.diffFor(rows[i].variant),
                            onDecrement: () =>
                                controller.decrementActual(rows[i].variant),
                            onIncrement: () =>
                                controller.incrementActual(rows[i].variant),
                            onTapNumber: () => _showManualActualDialog(
                              context,
                              variant: rows[i].variant,
                              currentActual:
                                  controller.actualFor(rows[i].variant),
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                        TextField(
                          controller: controller.noteController,
                          textCapitalization: TextCapitalization.sentences,
                          style: textTheme.bodyMedium,
                          decoration: InputDecoration(
                            hintText:
                                'Catatan opname (mis. Hitung akhir bulan Rak A)...',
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
                    ),
            ),
          ],
        );
      }),

      // Sticky Bottom Summary & Save Opname
      bottomNavigationBar: Obx(() {
        final adjusted = controller.adjustedVariantCount;
        final net = controller.totalNetDiffPcs;
        final isSaving = controller.isSaving.value;

        final String netText;
        final Color netColor;
        if (adjusted == 0) {
          netText = 'Belum ada selisih';
          netColor = AppColors.textSecondary;
        } else if (net > 0) {
          netText = 'Selisih +${UnitConverter.formatPcs(net)}';
          netColor = _successText;
        } else if (net < 0) {
          netText = 'Selisih -${UnitConverter.formatPcs(net.abs())}';
          netColor = _errorText;
        } else {
          netText = 'Selisih bersih 0 pcs';
          netColor = AppColors.textPrimary;
        }

        return Container(
          decoration: const BoxDecoration(
            color: AppColors.background,
            border: Border(top: BorderSide(color: AppColors.border)),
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
                          'Disesuaikan: $adjusted Varian',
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
                          netText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.tabularStyle(
                            textTheme.titleSmall?.copyWith(color: netColor),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      key: const Key('btn_save_opname'),
                      onPressed: isSaving ? null : () => _handleSave(context),
                      child: isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.background,
                              ),
                            )
                          : const Text('Simpan Hasil Opname'),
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

  Future<void> _handleSave(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await controller.saveOpname();
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.success ? AppColors.primary : AppColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
    if (result.success) {
      Get.back<bool>(result: true);
    }
  }

  void _showProductFilterSheet(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Filter Produk', style: textTheme.titleLarge),
                const SizedBox(height: AppSpacing.md),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      ListTile(
                        title: const Text('Semua Produk'),
                        trailing: controller.selectedProductId.value.isEmpty
                            ? const Icon(
                                Icons.check_rounded,
                                color: AppColors.secondary,
                              )
                            : null,
                        onTap: () {
                          controller.setProductFilter('');
                          Navigator.of(sheetContext).pop();
                        },
                      ),
                      for (final item in controller.allProducts)
                        ListTile(
                          title: Text(item.product.name),
                          subtitle: Text('${item.variantCount} Varian'),
                          trailing:
                              controller.selectedProductId.value ==
                                      item.product.id
                                  ? const Icon(
                                      Icons.check_rounded,
                                      color: AppColors.secondary,
                                    )
                                  : null,
                          onTap: () {
                            controller.setProductFilter(item.product.id);
                            Navigator.of(sheetContext).pop();
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showManualActualDialog(
    BuildContext context, {
    required VariantModel variant,
    required int currentActual,
  }) async {
    final parsed = await showDialog<int>(
      context: context,
      builder: (_) => _OpnameQtyDialog(
        colorName: variant.colorName,
        systemStock: variant.currentStock,
        currentActual: currentActual,
      ),
    );
    if (parsed != null) {
      controller.setActual(variant, parsed);
    }
  }
}

class _RackFilterChip extends StatelessWidget {
  const _RackFilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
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
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          alignment: Alignment.center,
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: isSelected
                      ? AppColors.background
                      : AppColors.textSecondary,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                ),
          ),
        ),
      ),
    );
  }
}

class _OpnameRowCard extends StatelessWidget {
  const _OpnameRowCard({
    required this.row,
    required this.actualCount,
    required this.diff,
    required this.onDecrement,
    required this.onIncrement,
    required this.onTapNumber,
  });

  final OpnameVariantRow row;
  final int actualCount;
  final int diff;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final VoidCallback onTapNumber;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final v = row.variant;
    final rack = (v.rackLocation != null && v.rackLocation!.trim().isNotEmpty)
        ? ' • ${v.rackLocation!.trim()}'
        : '';

    final String diffLabel;
    final Color diffColor;
    if (diff > 0) {
      diffLabel = '+$diff pcs';
      diffColor = const Color(0xFF047857);
    } else if (diff < 0) {
      diffLabel = '$diff pcs';
      diffColor = const Color(0xFFB91C1C);
    } else {
      diffLabel = 'Sesuai';
      diffColor = AppColors.textSecondary;
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: AppRadius.lgBorder,
        border: Border.all(
          color: diff != 0 ? AppColors.primary : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          ColorSwatchBadge(colorHex: v.colorHex, size: 16),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${row.product.name} • ${v.colorName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  'Sistem: ${UnitConverter.formatPcs(v.currentStock)}$rack',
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
                    InkWell(
                      key: Key('opname_dec_${v.id}'),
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
                    InkWell(
                      key: Key('opname_val_${v.id}'),
                      onTap: onTapNumber,
                      borderRadius: AppRadius.smBorder,
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: 34,
                          minHeight: 44,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        alignment: Alignment.center,
                        child: Text(
                          '$actualCount',
                          style: AppTheme.tabularStyle(textTheme.titleSmall),
                        ),
                      ),
                    ),
                    InkWell(
                      key: Key('opname_inc_${v.id}'),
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
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                diffLabel,
                style: AppTheme.tabularStyle(
                  textTheme.labelSmall?.copyWith(
                    color: diffColor,
                    fontWeight: diff != 0 ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OpnameQtyDialog extends StatefulWidget {
  const _OpnameQtyDialog({
    required this.colorName,
    required this.systemStock,
    required this.currentActual,
  });

  final String colorName;
  final int systemStock;
  final int currentActual;

  @override
  State<_OpnameQtyDialog> createState() => _OpnameQtyDialogState();
}

class _OpnameQtyDialogState extends State<_OpnameQtyDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.currentActual.toString());
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Hitungan Fisik ${widget.colorName}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Stok sistem saat ini: ${UnitConverter.formatPcs(widget.systemStock)}.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            key: const Key('opname_manual_input'),
            controller: _ctrl,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: AppTheme.tabularStyle(
              Theme.of(context).textTheme.titleMedium,
            ),
            decoration: const InputDecoration(
              hintText: '0',
              suffixText: 'pcs',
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
            Navigator.of(context).pop(int.tryParse(_ctrl.text.trim()) ?? 0);
          },
          child: const Text('Terapkan'),
        ),
      ],
    );
  }
}
