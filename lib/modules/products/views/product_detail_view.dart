// GetX 4.x uses package:flutter/material.dart internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/unit_converter.dart';
import '../../../data/models/variant_model.dart';
import '../../../shared/widgets/app_product_image.dart';
import '../../../shared/widgets/color_swatch_badge.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../controllers/product_detail_controller.dart';

/// Layar Detail Produk & Varian — mengacu pada `detail_produk_varian/screen.png`.
class ProductDetailView extends GetView<ProductDetailController> {
  const ProductDetailView({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Obx(() {
        final detail = controller.detail.value;
        if (controller.isLoading.value && detail == null) {
          return const Center(
            child: CircularProgressIndicator(color: AppColors.primary),
          );
        }

        if (detail == null) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconButton(
                    onPressed: Get.back<void>,
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  EmptyStateWidget(
                    title: 'Produk tidak ditemukan',
                    subtitle: 'Data produk mungkin sudah diarsipkan.',
                    actionLabel: 'Kembali',
                    onAction: Get.back<void>,
                  ),
                ],
              ),
            ),
          );
        }

        final product = detail.product;
        final variants = controller.filteredVariants;
        final sizes = controller.availableSizes;

        return RefreshIndicator(
          color: AppColors.primary,
          onRefresh: controller.loadDetail,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Hero Photo Header (~300px)
                SizedBox(
                  height: 300,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      AppProductImage(
                        localImagePath: product.localImagePath,
                        remoteImageUrl: product.remoteImageUrl,
                        fit: BoxFit.cover,
                        placeholderIconSize: 48,
                      ),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: [0.0, 0.42, 1.0],
                            colors: [
                              Color(0x6B000000),
                              Color(0x14000000),
                              Color(0xC7000000),
                            ],
                          ),
                        ),
                      ),
                      SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.xl,
                            AppSpacing.md,
                            AppSpacing.xl,
                            38,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Top Overlay Controls
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  _HeroCircleButton(
                                    icon: Icons.arrow_back_rounded,
                                    tooltip: 'Kembali ke katalog',
                                    onTap: () => Get.back<void>(),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _HeroCircleButton(
                                        icon: Icons.edit_outlined,
                                        tooltip: 'Ubah info produk',
                                        onTap: controller.openEditProduct,
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      _HeroCircleButton(
                                        icon: Icons.archive_outlined,
                                        tooltip: 'Arsipkan produk',
                                        onTap: () => _confirmArchive(
                                          context,
                                          product.name,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),

                              // Bottom Hero Info
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.md,
                                      vertical: AppSpacing.xs,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.background
                                          .withValues(alpha: 0.92),
                                      borderRadius: AppRadius.fullBorder,
                                    ),
                                    child: Text(
                                      product.category,
                                      style: textTheme.labelSmall?.copyWith(
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Text(
                                    product.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.headlineMedium?.copyWith(
                                      color: AppColors.background,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    'Bahan: ${product.material ?? '-'} • ${detail.variantCount} Varian',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.labelSmall?.copyWith(
                                      color: AppColors.surface,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // White Curved Sheet overlapping Hero by 24px
                Transform.translate(
                  offset: const Offset(0, -24),
                  child: Container(
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.xl,
                      AppSpacing.xl,
                      AppSpacing.xl,
                      AppSpacing.xxl,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Quick Stats Strip
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            _StatPill(
                              label:
                                  'Total Layak: ${UnitConverter.formatPcs(detail.totalCurrentStock)}',
                              textColor: AppColors.textPrimary,
                              isTabular: true,
                            ),
                            _StatPill(
                              label:
                                  'Stok BS: ${UnitConverter.formatPcs(detail.totalDefectStock)}',
                              textColor: const Color(0xFFB45309),
                              isTabular: true,
                            ),
                            _StatPill(
                              label: 'Rak: ${controller.primaryRackLabel}',
                              textColor: AppColors.textSecondary,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // Action Row: "Catat Masuk / Keluar" + "+ Varian"
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed: controller.openQuickRecord,
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.lg,
                                    vertical: 14,
                                  ),
                                ),
                                child: const Text(
                                  'Catat Masuk / Keluar',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            OutlinedButton(
                              onPressed: controller.openAddVariant,
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.lg,
                                  vertical: 14,
                                ),
                              ),
                              child: const Text('+ Varian'),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xl),

                        // Section Header + Size Filter Pill
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Daftar Varian Warna & Ukuran',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleMedium?.copyWith(
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Material(
                              color: AppColors.surface,
                              borderRadius: AppRadius.fullBorder,
                              child: InkWell(
                                onTap: sizes.length > 1
                                    ? () => _showSizeFilterSheet(context, sizes)
                                    : null,
                                borderRadius: AppRadius.fullBorder,
                                child: Container(
                                  constraints:
                                      const BoxConstraints(minHeight: 44),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    controller.selectedSize.value,
                                    style: textTheme.labelSmall?.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Variant List
                        if (variants.isEmpty)
                          EmptyStateWidget(
                            icon: Icons.palette_outlined,
                            title: 'Belum ada varian warna',
                            subtitle:
                                'Tambahkan warna & ukuran kain agar stok bisa dicatat.',
                            actionLabel: '+ Tambah Varian',
                            onAction: controller.openAddVariant,
                          )
                        else
                          Column(
                            children: [
                              for (var i = 0; i < variants.length; i++) ...[
                                if (i > 0)
                                  const SizedBox(height: AppSpacing.md),
                                _VariantRowCard(
                                  variant: variants[i],
                                  onTap: () =>
                                      controller.openEditVariant(variants[i]),
                                ),
                              ],
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  void _showSizeFilterSheet(BuildContext context, List<String> sizes) {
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
                Text('Filter Ukuran', style: textTheme.titleLarge),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final size in sizes)
                      ChoiceChip(
                        label: Text(size),
                        selected: controller.selectedSize.value == size,
                        onSelected: (_) {
                          controller.setSizeFilter(size);
                          Navigator.of(sheetContext).pop();
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmArchive(BuildContext context, String productName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Arsipkan Produk?'),
          content: Text(
            '"$productName" akan disembunyikan dari katalog aktif. '
            'Riwayat kartu stok tetap tersimpan aman.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
              ),
              child: const Text('Arsipkan'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await controller.archiveProduct();
    }
  }
}

class _HeroCircleButton extends StatelessWidget {
  const _HeroCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.background.withValues(alpha: 0.92),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(
              icon,
              size: 19,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.textColor,
    this.isTabular = false,
  });

  final String label;
  final Color textColor;
  final bool isTabular;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: textColor,
          fontWeight: FontWeight.w500,
        );
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.fullBorder,
      ),
      child: Text(
        label,
        style: isTabular ? AppTheme.tabularStyle(base) : base,
      ),
    );
  }
}

class _VariantRowCard extends StatelessWidget {
  const _VariantRowCard({
    required this.variant,
    required this.onTap,
  });

  final VariantModel variant;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    final Color dotColor;
    if (variant.isOutOfStock) {
      dotColor = AppColors.error;
    } else if (variant.isLowStock) {
      dotColor = AppColors.warning;
    } else {
      dotColor = AppColors.secondary;
    }

    final skuMeta = (variant.rackLocation != null &&
            variant.rackLocation!.trim().isNotEmpty)
        ? '${variant.sku} • ${variant.rackLocation!.trim()}'
        : variant.sku;

    return Material(
      color: AppColors.background,
      borderRadius: AppRadius.lgBorder,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.lgBorder,
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            borderRadius: AppRadius.lgBorder,
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              ColorSwatchBadge(
                colorHex: variant.colorHex,
                size: 16,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${variant.colorName} — ${variant.size}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      skuMeta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    UnitConverter.formatPcs(variant.currentStock),
                    style: AppTheme.tabularStyle(textTheme.titleSmall),
                  ),
                  if (variant.isOutOfStock)
                    Text(
                      'Habis',
                      style: textTheme.labelSmall?.copyWith(
                        color: const Color(0xFFB91C1C),
                      ),
                    )
                  else if (variant.isLowStock)
                    Text(
                      'Menipis',
                      style: textTheme.labelSmall?.copyWith(
                        color: const Color(0xFFB45309),
                      ),
                    ),
                  if (variant.defectStock > 0)
                    Text(
                      'BS: ${variant.defectStock}',
                      style: AppTheme.tabularStyle(
                        textTheme.labelSmall?.copyWith(
                          color: const Color(0xFFB91C1C),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: AppSpacing.sm),
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
