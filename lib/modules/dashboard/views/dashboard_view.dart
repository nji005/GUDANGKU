// GetX 4.x uses package:flutter/material.dart internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/unit_converter.dart';
import '../../../data/models/stock_movement_model.dart';
import '../../../data/repositories/product_repository.dart';
import '../../../shared/widgets/app_product_image.dart';
import '../../../shared/widgets/color_swatch_badge.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../controllers/dashboard_controller.dart';

/// Layar Beranda (Dashboard) — mengacu pada `beranda/screen.png`.
class DashboardView extends GetView<DashboardController> {
  const DashboardView({super.key});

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
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: controller.loadDashboard,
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

                      // Notifikasi stok menipis dengan badge jumlah
                      Obx(() {
                        final lowCount =
                            controller.overview.value.lowStockVariantCount;
                        return _NotificationBellBadge(
                          count: lowCount,
                          onTap: controller.openAllLowStock,
                        );
                      }),
                    ],
                  ),
                ),
              ),

              // Main Content
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Greeting Header
                      Text(
                        'Halo, Pemilik',
                        style: textTheme.labelSmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Ringkasan Gudang\nHari Ini',
                        style: textTheme.headlineMedium,
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // 2 Kartu Aksi Cepat berdampingan: Barang Masuk & Barang Keluar
                      Row(
                        children: [
                          Expanded(
                            child: _QuickActionCard(
                              key: const Key('dashboard_quick_in'),
                              title: 'Barang Masuk',
                              subtitle: 'Dari konveksi / retur',
                              icon: Icons.arrow_downward_rounded,
                              iconBg: AppColors.success.withValues(alpha: 0.2),
                              iconColor: AppColors.success,
                              backgroundColor: AppColors.primary,
                              titleColor: AppColors.background,
                              subtitleColor:
                                  AppColors.surface.withValues(alpha: 0.8),
                              onTap: () => controller.openQuickRecord(
                                type: MovementType.stockIn,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: _QuickActionCard(
                              key: const Key('dashboard_quick_out'),
                              title: 'Barang Keluar',
                              subtitle: 'Order / reseller / BS',
                              icon: Icons.arrow_upward_rounded,
                              iconBg: AppColors.error.withValues(alpha: 0.14),
                              iconColor: AppColors.error,
                              backgroundColor: AppColors.surface,
                              borderColor: AppColors.border,
                              titleColor: AppColors.textPrimary,
                              subtitleColor: AppColors.textSecondary,
                              onTap: () => controller.openQuickRecord(
                                type: MovementType.stockOut,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // Grid 2x2 KPI Summary real-time
                      Obx(() {
                        final ov = controller.overview.value;
                        final today = controller.todaySummary.value;

                        final todayInSub = today.totalInPcs > 0
                            ? '${today.movementCount} mutasi hari ini'
                            : 'Belum ada masuk';
                        final todayOutSub = today.totalOutPcs > 0
                            ? 'Reseller & harian'
                            : 'Belum ada keluar';
                        final defectSub = ov.totalDefectStockPcs > 0
                            ? 'Perlu sortir ulang'
                            : 'Tidak ada stok BS';

                        return Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: _KpiSummaryCard(
                                    label: 'Total Stok Aktif',
                                    value: UnitConverter.formatPcs(
                                      ov.totalCurrentStockPcs,
                                    ),
                                    subtitle: '${ov.totalProducts} Model',
                                    valueColor: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: _KpiSummaryCard(
                                    label: 'Masuk Hari Ini',
                                    value:
                                        '+${UnitConverter.formatPcs(today.totalInPcs)}',
                                    subtitle: todayInSub,
                                    valueColor: _successText,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Row(
                              children: [
                                Expanded(
                                  child: _KpiSummaryCard(
                                    label: 'Keluar Hari Ini',
                                    value:
                                        '-${UnitConverter.formatPcs(today.totalOutPcs)}',
                                    subtitle: todayOutSub,
                                    valueColor: _errorText,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: _KpiSummaryCard(
                                    label: 'Stok Cacat (BS)',
                                    value: UnitConverter.formatPcs(
                                      ov.totalDefectStockPcs,
                                    ),
                                    subtitle: defectSub,
                                    valueColor: _warningText,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      }),
                      const SizedBox(height: AppSpacing.xl),

                      // Low-Stock Alert Section
                      Obx(() {
                        final lowCount =
                            controller.overview.value.lowStockVariantCount;
                        final totalProducts =
                            controller.overview.value.totalProducts;
                        final items = controller.lowStockItems;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'Stok Menipis • $lowCount Varian',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.tabularStyle(
                                      textTheme.titleMedium
                                          ?.copyWith(fontSize: 15),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                InkWell(
                                  onTap: controller.openAllLowStock,
                                  borderRadius: AppRadius.fullBorder,
                                  child: Container(
                                    constraints:
                                        const BoxConstraints(minHeight: 44),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.sm,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      'Lihat Semua',
                                      style: textTheme.labelSmall?.copyWith(
                                        color: AppColors.secondary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),

                            if (totalProducts == 0)
                              EmptyStateWidget(
                                icon: Icons.inventory_2_outlined,
                                title: 'Gudang masih kosong',
                                subtitle:
                                    'Tambahkan model kerudung, pashmina, atau mukena pertama Anda.',
                                actionLabel: 'Tambah Produk',
                                onAction: controller.openAddFirstProduct,
                              )
                            else if (items.isEmpty)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(AppSpacing.lg),
                                decoration: BoxDecoration(
                                  color: AppColors.successSoft,
                                  borderRadius: AppRadius.lgBorder,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.check_circle_outline_rounded,
                                      color: _successText,
                                      size: 20,
                                    ),
                                    const SizedBox(width: AppSpacing.md),
                                    Expanded(
                                      child: Text(
                                        'Semua stok varian saat ini berada di atas batas minimum.',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: _successText,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              Column(
                                children: [
                                  for (var i = 0; i < items.length; i++) ...[
                                    if (i > 0)
                                      const SizedBox(height: AppSpacing.sm),
                                    _LowStockAlertRow(
                                      item: items[i],
                                      onTapDetail: () =>
                                          controller.openProductDetail(
                                        items[i].variant.productId,
                                      ),
                                      onTapRestock: () =>
                                          controller.openQuickRecord(
                                        type: MovementType.stockIn,
                                        productId: items[i].variant.productId,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                          ],
                        );
                      }),
                    ],
                  ),
                ),
              ),

              const SliverToBoxAdapter(
                child: SizedBox(height: 112),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationBellBadge extends StatelessWidget {
  const _NotificationBellBadge({
    required this.count,
    required this.onTap,
  });

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Peringatan stok menipis ($count)',
      child: Material(
        color: AppColors.surface,
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                const Icon(
                  Icons.notifications_outlined,
                  size: 20,
                  color: AppColors.textPrimary,
                ),
                if (count > 0)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: AppColors.error,
                        borderRadius: AppRadius.fullBorder,
                        border: Border.all(
                          color: AppColors.background,
                          width: 1.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        count > 99 ? '99+' : '$count',
                        style: AppTheme.tabularStyle(
                          Theme.of(context).textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                height: 1,
                                fontWeight: FontWeight.w700,
                                color: AppColors.background,
                              ),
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

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.backgroundColor,
    this.borderColor,
    required this.titleColor,
    required this.subtitleColor,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final Color backgroundColor;
  final Color? borderColor;
  final Color titleColor;
  final Color subtitleColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: backgroundColor,
      borderRadius: AppRadius.lgBorder,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.lgBorder,
        child: Container(
          constraints: const BoxConstraints(minHeight: 118),
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            borderRadius: AppRadius.lgBorder,
            border: borderColor != null ? Border.all(color: borderColor!) : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: iconBg,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 20, color: iconColor),
              ),
              const SizedBox(height: AppSpacing.md),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall?.copyWith(color: titleColor),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(color: subtitleColor),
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

class _KpiSummaryCard extends StatelessWidget {
  const _KpiSummaryCard({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.valueColor,
  });

  final String label;
  final String value;
  final String subtitle;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 102),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.lgBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelSmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.tabularStyle(
                  textTheme.titleLarge?.copyWith(color: valueColor),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.tabularStyle(
                  textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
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

class _LowStockAlertRow extends StatelessWidget {
  const _LowStockAlertRow({
    required this.item,
    required this.onTapDetail,
    required this.onTapRestock,
  });

  final LowStockVariantItem item;
  final VoidCallback onTapDetail;
  final VoidCallback onTapRestock;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final variant = item.variant;
    final isOut = variant.isOutOfStock;

    final rackText =
        (variant.rackLocation != null && variant.rackLocation!.trim().isNotEmpty)
            ? variant.rackLocation!.trim()
            : 'Tanpa Rak';
    final variantLabel = variant.size == 'All Size'
        ? variant.colorName
        : '${variant.colorName} ${variant.size}';

    final localImg = (variant.localImagePath?.isNotEmpty ?? false)
        ? variant.localImagePath
        : item.productLocalImagePath;
    final remoteImg = (variant.remoteImageUrl?.isNotEmpty ?? false)
        ? variant.remoteImageUrl
        : item.productRemoteImageUrl;

    return Material(
      color: AppColors.background,
      borderRadius: AppRadius.lgBorder,
      child: InkWell(
        onTap: onTapDetail,
        borderRadius: AppRadius.lgBorder,
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: AppRadius.lgBorder,
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              AppProductImage(
                localImagePath: localImg,
                remoteImageUrl: remoteImg,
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
                    Row(
                      children: [
                        ColorSwatchBadge(
                          colorHex: variant.colorHex,
                          size: 10,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${item.productName} — $variantLabel',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      '$rackText • Min ${variant.minStock}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.tabularStyle(textTheme.labelSmall),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Tooltip(
                message: 'Ketuk untuk restok cepat',
                child: Material(
                  color: isOut ? AppColors.error : AppColors.warning,
                  borderRadius: AppRadius.fullBorder,
                  child: InkWell(
                    onTap: onTapRestock,
                    borderRadius: AppRadius.fullBorder,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 32),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xs,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        UnitConverter.formatPcs(variant.currentStock),
                        style: AppTheme.tabularStyle(
                          textTheme.labelSmall?.copyWith(
                            color: isOut
                                ? AppColors.background
                                : AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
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
