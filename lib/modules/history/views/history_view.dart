// GetX 4.x uses package:flutter/material.dart internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_units.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/unit_converter.dart';
import '../../../data/models/stock_movement_model.dart';
import '../../../data/repositories/stock_repository.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../controllers/history_controller.dart';

/// Layar Riwayat / Kartu Stok — mengacu pada `riwayat_kartu_stok/screen.png`.
/// Bersifat immutable: tidak ada tombol edit atau hapus pada baris kartu stok.
class HistoryView extends GetView<HistoryController> {
  const HistoryView({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: controller.loadMovements,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // Header: "Kartu Stok" + Date Range Button
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xl,
                    AppSpacing.lg,
                    AppSpacing.xl,
                    AppSpacing.md,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Kartu Stok',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.headlineMedium,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Obx(() {
                        final hasRange = controller.dateRange.value != null;
                        return Tooltip(
                          message: 'Filter rentang tanggal',
                          child: Material(
                            color: hasRange
                                ? AppColors.primary
                                : AppColors.surface,
                            shape: const CircleBorder(),
                            child: InkWell(
                              key: const Key('history_date_filter_btn'),
                              onTap: () => _pickDateRange(context),
                              customBorder: const CircleBorder(),
                              child: SizedBox(
                                width: 44,
                                height: 44,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Icon(
                                      Icons.date_range_outlined,
                                      size: 20,
                                      color: hasRange
                                          ? AppColors.background
                                          : AppColors.textPrimary,
                                    ),
                                    if (hasRange)
                                      Positioned(
                                        top: 9,
                                        right: 9,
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
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),

              // Search Bar Pill + Active Date Range Chip
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Obx(() {
                        final hasQuery =
                            controller.searchQuery.value.trim().isNotEmpty;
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
                                  key: const Key('history_search_field'),
                                  controller: controller.searchTextController,
                                  onChanged: controller.onSearchChanged,
                                  textInputAction: TextInputAction.search,
                                  style: textTheme.bodyMedium,
                                  decoration: InputDecoration(
                                    hintText:
                                        'Cari produk, warna, atau catatan...',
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
                            ],
                          ),
                        );
                      }),

                      // Active Date Range Indicator
                      Obx(() {
                        if (controller.dateRange.value == null) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.sm),
                          child: InputChip(
                            avatar: const Icon(
                              Icons.calendar_today_outlined,
                              size: 14,
                              color: AppColors.secondary,
                            ),
                            label: Text(controller.formattedDateRangeLabel),
                            onDeleted: controller.clearDateRange,
                            backgroundColor: AppColors.accentSoft,
                            labelStyle: textTheme.labelSmall?.copyWith(
                              color: AppColors.secondary,
                              fontWeight: FontWeight.w600,
                            ),
                            deleteIconColor: AppColors.secondary,
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),

              // Horizontal Filter Chips: Semua, Masuk, Keluar, Opname, Cacat (BS)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(
                    top: AppSpacing.md,
                    bottom: AppSpacing.lg,
                  ),
                  child: SizedBox(
                    height: 44,
                    child: Obx(() {
                      final active = controller.selectedFilter.value;
                      return ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xl,
                        ),
                        itemCount: HistoryFilter.values.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(width: AppSpacing.sm),
                        itemBuilder: (_, index) {
                          final filter = HistoryFilter.values[index];
                          final isSelected = filter == active;
                          return Material(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.surface,
                            borderRadius: AppRadius.fullBorder,
                            child: InkWell(
                              onTap: () => controller.selectFilter(filter),
                              borderRadius: AppRadius.fullBorder,
                              child: Container(
                                constraints: const BoxConstraints(minHeight: 44),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.lg,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  filter.label,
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

              // Chronological Grouped Ledger List
              Obx(() {
                if (controller.isLoading.value && controller.movements.isEmpty) {
                  return const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    ),
                  );
                }

                final groups = controller.groupedMovements;
                if (groups.isEmpty) {
                  final hasFilter = controller.hasActiveFilters;
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xl,
                      ),
                      child: EmptyStateWidget(
                        icon: hasFilter
                            ? Icons.search_off_rounded
                            : Icons.history_rounded,
                        title: hasFilter
                            ? 'Riwayat tidak ditemukan'
                            : 'Belum ada riwayat mutasi',
                        subtitle: hasFilter
                            ? 'Ubah kata kunci, jenis mutasi, atau rentang tanggal filter.'
                            : 'Setiap transaksi masuk, keluar, BS, dan opname akan tercatat permanen di sini.',
                        actionLabel: hasFilter ? 'Reset Filter' : null,
                        onAction: hasFilter ? controller.resetFilters : null,
                      ),
                    ),
                  );
                }

                return SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, groupIndex) {
                        final group = groups[groupIndex];
                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: groupIndex == groups.length - 1
                                ? 0
                                : AppSpacing.lg,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                group.headerLabel,
                                style: AppTheme.tabularStyle(
                                  textTheme.labelSmall?.copyWith(
                                    letterSpacing: 0.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              for (var i = 0; i < group.items.length; i++) ...[
                                if (i > 0)
                                  const SizedBox(height: AppSpacing.sm),
                                _MovementLedgerCard(detail: group.items[i]),
                              ],
                            ],
                          ),
                        );
                      },
                      childCount: groups.length,
                    ),
                  ),
                );
              }),

              const SliverToBoxAdapter(
                child: SizedBox(height: 112),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickDateRange(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2),
      initialDateRange: controller.dateRange.value,
      helpText: 'Pilih Rentang Tanggal',
      cancelText: 'Batal',
      confirmText: 'Terapkan',
      saveText: 'Terapkan',
    );
    if (picked != null) {
      await controller.setDateRange(picked);
    }
  }
}

/// Kartu mutasi kartu stok permanen (tanpa tombol edit/hapus).
class _MovementLedgerCard extends StatelessWidget {
  const _MovementLedgerCard({required this.detail});

  final StockMovementDetail detail;

  static const Color _successText = Color(0xFF047857);
  static const Color _errorText = Color(0xFFB91C1C);
  static const Color _warningText = Color(0xFFB45309);
  static const Color _accentText = Color(0xFF2563EB);

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final m = detail.movement;

    final IconData icon;
    final Color iconBg;
    final Color accentColor;
    switch (m.type) {
      case MovementType.stockIn:
        icon = Icons.arrow_downward_rounded;
        iconBg = AppColors.success.withValues(alpha: 0.15);
        accentColor = _successText;
      case MovementType.stockOut:
        icon = Icons.arrow_upward_rounded;
        iconBg = AppColors.error.withValues(alpha: 0.15);
        accentColor = _errorText;
      case MovementType.toDefect:
      case MovementType.defectOut:
        icon = Icons.warning_amber_rounded;
        iconBg = AppColors.warning.withValues(alpha: 0.20);
        accentColor = _warningText;
      case MovementType.adjust:
        icon = Icons.tune_rounded;
        iconBg = AppColors.secondary.withValues(alpha: 0.15);
        accentColor = _accentText;
    }

    final variantLabel = detail.size == 'All Size'
        ? detail.colorName
        : '${detail.colorName} ${detail.size}';
    final noteText = (m.note != null && m.note!.trim().isNotEmpty)
        ? m.note!.trim()
        : m.type.label;
    final timeWib = DateFormatter.formatTimeWib(m.createdAt);

    final sign = m.qtyChange >= 0 ? '+' : '-';
    final pcsText = '$sign${UnitConverter.formatPcs(m.qtyChange.abs())}';

    final String unitSubtitle;
    switch (m.type) {
      case MovementType.stockIn:
      case MovementType.stockOut:
        unitSubtitle =
            '$sign${UnitConverter.formatNumber(m.unitQty)} ${m.unitInput.label}';
      case MovementType.toDefect:
        unitSubtitle = m.unitInput == StockUnit.pcs
            ? 'BS'
            : 'BS • ${m.unitQty} ${m.unitInput.label}';
      case MovementType.defectOut:
        unitSubtitle = 'BS Keluar';
      case MovementType.adjust:
        unitSubtitle = 'Opname';
    }

    final transitionText =
        '${UnitConverter.formatNumber(m.stockBefore)} → ${UnitConverter.formatNumber(m.stockAfter)}';

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: AppRadius.lgBorder,
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 18, color: accentColor),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${detail.productName} • $variantLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleSmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  noteText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  timeWib,
                  style: AppTheme.tabularStyle(
                    textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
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
                pcsText,
                style: AppTheme.tabularStyle(
                  textTheme.titleSmall?.copyWith(color: accentColor),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                unitSubtitle,
                style: AppTheme.tabularStyle(
                  textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                transitionText,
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
