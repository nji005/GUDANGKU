// GetX 4.x uses package:flutter/material.dart internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/unit_converter.dart';
import '../../../data/repositories/product_repository.dart';
import '../../../shared/widgets/app_product_image.dart';
import '../../../shared/widgets/color_swatch_badge.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../controllers/products_controller.dart';

/// Layar Katalog Produk & Stok — mengacu pada `katalog_produk_stok/screen.png`.
class ProductCatalogView extends GetView<ProductsController> {
  const ProductCatalogView({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: controller.loadProducts,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // Top App Shell
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xl,
                    AppSpacing.md,
                    AppSpacing.xl,
                    AppSpacing.md,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Top Status Pill: "Gudang Utama • Offline Siap"
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: AppSpacing.sm,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: AppRadius.fullBorder,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.inventory_2_outlined,
                                size: 16,
                                color: AppColors.background,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Flexible(
                                child: Text(
                                  'Gudang Utama • Offline Siap',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: AppColors.background,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),

                      // Right Actions: Low-stock bell + Add Product button
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Obx(() {
                            final lowCount =
                                controller.lowStockModelCount.value;
                            final isLowActive = controller.lowStockOnly.value;
                            return _CircleIconAction(
                              icon: Icons.notifications_outlined,
                              tooltip: 'Filter stok menipis',
                              isActive: isLowActive,
                              showRedDot: lowCount > 0,
                              onTap: controller.toggleLowStockOnly,
                            );
                          }),
                          const SizedBox(width: AppSpacing.sm),
                          _CircleIconAction(
                            icon: Icons.add_rounded,
                            tooltip: 'Tambah produk baru',
                            onTap: controller.openAddProduct,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // Headline + Search + Category Chips
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kelola Stok\nKerudung & Mukena',
                        style: textTheme.headlineMedium,
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Search Bar Pill
                      Obx(() {
                        final hasQuery =
                            controller.searchQuery.value.trim().isNotEmpty;
                        final hasRack =
                            controller.selectedRack.value.isNotEmpty;
                        return Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: AppRadius.fullBorder,
                          ),
                          padding: const EdgeInsets.only(
                            left: AppSpacing.lg,
                            right: AppSpacing.xs,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.search_rounded,
                                size: 20,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: TextField(
                                  controller: controller.searchTextController,
                                  onChanged: controller.onSearchChanged,
                                  textInputAction: TextInputAction.search,
                                  style: textTheme.bodyMedium,
                                  decoration: InputDecoration(
                                    hintText: 'Cari nama, bahan, atau warna...',
                                    hintStyle: textTheme.bodyMedium?.copyWith(
                                      color: AppColors.textSecondary,
                                    ),
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    filled: false,
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                              if (hasQuery)
                                IconButton(
                                  onPressed: controller.clearSearch,
                                  tooltip: 'Hapus pencarian',
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              IconButton(
                                onPressed: () => _showFilterSheet(context),
                                tooltip: 'Filter rak dan stok',
                                icon: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    const Icon(
                                      Icons.tune_rounded,
                                      size: 20,
                                      color: AppColors.textPrimary,
                                    ),
                                    if (hasRack)
                                      Positioned(
                                        right: -2,
                                        top: -2,
                                        child: Container(
                                          width: 8,
                                          height: 8,
                                          decoration: const BoxDecoration(
                                            color: AppColors.secondary,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),

              // Horizontal Category Filter Chips
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.md),
                  child: SizedBox(
                    height: 44,
                    child: Obx(() {
                      final cats = controller.categories.toList();
                      final active = controller.selectedCategory.value;
                      return ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xl,
                        ),
                        itemCount: cats.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(width: AppSpacing.sm),
                        itemBuilder: (_, index) {
                          final cat = cats[index];
                          final isSelected = cat == active;
                          return Material(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.surface,
                            borderRadius: AppRadius.fullBorder,
                            child: InkWell(
                              onTap: () => controller.selectCategory(cat),
                              borderRadius: AppRadius.fullBorder,
                              child: Container(
                                constraints: const BoxConstraints(minHeight: 44),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.lg,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  cat,
                                  style: textTheme.labelSmall?.copyWith(
                                    fontWeight: isSelected
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                    color: isSelected
                                        ? AppColors.background
                                        : AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    }),
                  ),
                ),
              ),

              // Section Subheader: "Daftar Produk (X Model)" & "Stok Menipis (Y)"
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xl,
                    AppSpacing.lg,
                    AppSpacing.xl,
                    AppSpacing.sm,
                  ),
                  child: Obx(() {
                    final visibleCount = controller.products.length;
                    final lowCount = controller.lowStockModelCount.value;
                    final isLowOnly = controller.lowStockOnly.value;
                    final heading = isLowOnly
                        ? 'Stok Menipis ($visibleCount Model)'
                        : 'Daftar Produk ($visibleCount Model)';

                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            heading,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium?.copyWith(
                              fontSize: 15,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        InkWell(
                          onTap: controller.toggleLowStockOnly,
                          borderRadius: AppRadius.fullBorder,
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 44),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              'Stok Menipis ($lowCount)',
                              style: AppTheme.tabularStyle(
                                textTheme.labelSmall?.copyWith(
                                  color: AppColors.secondary,
                                  fontWeight: isLowOnly
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  decoration: isLowOnly
                                      ? TextDecoration.underline
                                      : TextDecoration.none,
                                  decorationColor: AppColors.secondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  }),
                ),
              ),

              // Active Rack Filter Chip (when applied)
              SliverToBoxAdapter(
                child: Obx(() {
                  final rack = controller.selectedRack.value;
                  if (rack.isEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.xl,
                      0,
                      AppSpacing.xl,
                      AppSpacing.md,
                    ),
                    child: Row(
                      children: [
                        InputChip(
                          label: Text('Rak: $rack'),
                          onDeleted: () => controller.setRackFilter(''),
                          backgroundColor: AppColors.accentSoft,
                          labelStyle: textTheme.labelSmall?.copyWith(
                            color: AppColors.secondary,
                            fontWeight: FontWeight.w600,
                          ),
                          deleteIconColor: AppColors.secondary,
                        ),
                      ],
                    ),
                  );
                }),
              ),

              // 2-Column Product Photo Card Grid or Empty State
              Obx(() {
                if (controller.isLoading.value && controller.products.isEmpty) {
                  return const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    ),
                  );
                }

                final items = controller.products;
                if (items.isEmpty) {
                  final hasFilter = controller.hasActiveFilters;
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xl,
                        vertical: AppSpacing.md,
                      ),
                      child: EmptyStateWidget(
                        icon: hasFilter
                            ? Icons.search_off_rounded
                            : Icons.inventory_2_outlined,
                        title: hasFilter
                            ? 'Model produk tidak ditemukan'
                            : 'Belum ada produk di gudang',
                        subtitle: hasFilter
                            ? 'Coba kata kunci lain atau reset filter kategori & stok.'
                            : 'Tambahkan model kerudung, pashmina, atau mukena pertama Anda.',
                        actionLabel:
                            hasFilter ? 'Reset Filter' : 'Tambah Produk',
                        onAction: hasFilter
                            ? controller.resetFilters
                            : controller.openAddProduct,
                      ),
                    ),
                  );
                }

                return SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: AppSpacing.md,
                      mainAxisSpacing: AppSpacing.md,
                      childAspectRatio: 4 / 5,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final item = items[index];
                        return _ProductPhotoCard(
                          item: item,
                          onTap: () =>
                              controller.openProductDetail(item.product.id),
                        );
                      },
                      childCount: items.length,
                    ),
                  ),
                );
              }),

              // Extra scroll space above FloatingPillNavbar
              const SliverToBoxAdapter(
                child: SizedBox(height: 112),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showFilterSheet(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Obx(() {
              final racks = controller.availableRacks;
              final activeRack = controller.selectedRack.value;
              final isLow = controller.lowStockOnly.value;

              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Filter Katalog', style: textTheme.titleLarge),
                      IconButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(Icons.close_rounded, size: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    activeTrackColor: AppColors.primary,
                    title: Text(
                      'Hanya tampilkan stok menipis',
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    value: isLow,
                    onChanged: (_) => controller.toggleLowStockOnly(),
                  ),
                  if (racks.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Lokasi Rak',
                      style: textTheme.labelLarge,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        ChoiceChip(
                          label: const Text('Semua Rak'),
                          selected: activeRack.isEmpty,
                          onSelected: (_) => controller.setRackFilter(''),
                        ),
                        for (final rack in racks)
                          ChoiceChip(
                            label: Text(rack),
                            selected: activeRack == rack,
                            onSelected: (_) => controller.setRackFilter(rack),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            controller.resetFilters();
                            Navigator.of(sheetContext).pop();
                          },
                          child: const Text('Reset'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          child: const Text('Terapkan'),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            }),
          ),
        );
      },
    );
  }
}

class _CircleIconAction extends StatelessWidget {
  const _CircleIconAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.isActive = false,
    this.showRedDot = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool isActive;
  final bool showRedDot;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: isActive ? AppColors.primary : AppColors.surface,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: isActive
                      ? AppColors.background
                      : AppColors.textPrimary,
                ),
                if (showRedDot)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: AppColors.error,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isActive
                              ? AppColors.primary
                              : AppColors.surface,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductPhotoCard extends StatelessWidget {
  const _ProductPhotoCard({
    required this.item,
    required this.onTap,
  });

  final ProductWithSummary item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final product = item.product;

    final variantColorHexes = item.variants.map((v) => v.colorHex).toList();
    final firstRack = item.variants
        .map((v) => v.rackLocation?.trim() ?? '')
        .firstWhere((r) => r.isNotEmpty, orElse: () => '');

    final metaParts = <String>[
      if (product.material != null && product.material!.trim().isNotEmpty)
        product.material!.trim()
      else
        product.category,
      if (firstRack.isNotEmpty) firstRack,
    ];

    final Color statusBg;
    final Color statusFg;
    final IconData statusIcon;
    if (item.isAllOutOfStock) {
      statusBg = AppColors.error;
      statusFg = AppColors.background;
      statusIcon = Icons.priority_high_rounded;
    } else if (item.hasLowStock) {
      statusBg = AppColors.warning;
      statusFg = AppColors.textPrimary;
      statusIcon = Icons.priority_high_rounded;
    } else {
      statusBg = AppColors.secondary;
      statusFg = AppColors.background;
      statusIcon = Icons.check_rounded;
    }

    return Material(
      color: AppColors.surface,
      borderRadius: AppRadius.xlBorder,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Full-bleed product image
            AppProductImage(
              localImagePath: product.localImagePath,
              remoteImageUrl: product.remoteImageUrl,
              fit: BoxFit.cover,
              placeholderIconSize: 36,
            ),

            // Dark linear gradient scrim (WCAG AA contrast for overlaid text)
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  stops: [0.0, 0.44, 0.78],
                  colors: [
                    Color(0xC7000000),
                    Color(0x57000000),
                    Color(0x00000000),
                  ],
                ),
              ),
            ),

            // Overlay Content
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top row: status badge + total pcs pill
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: statusBg,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          statusIcon,
                          size: 14,
                          color: statusFg,
                        ),
                      ),
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.78),
                            borderRadius: AppRadius.fullBorder,
                          ),
                          child: Text(
                            UnitConverter.formatPcs(item.totalCurrentStock),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.tabularStyle(
                              textTheme.labelSmall?.copyWith(
                                color: AppColors.background,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Bottom info: mini swatch pill + product name + material/rack
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xs,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: AppRadius.fullBorder,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (variantColorHexes.isNotEmpty) ...[
                              MiniSwatchStack(colorHexes: variantColorHexes),
                              const SizedBox(width: 6),
                            ],
                            Flexible(
                              child: Text(
                                '${item.variantCount} Warna',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.tabularStyle(
                                  textTheme.labelSmall?.copyWith(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          color: AppColors.background,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        metaParts.join(' • '),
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
          ],
        ),
      ),
    );
  }
}
