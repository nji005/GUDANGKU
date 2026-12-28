// GetX 4.x uses package:flutter/material.dart internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/unit_converter.dart';
import '../../../data/repositories/stock_repository.dart';
import '../../../shared/widgets/color_swatch_badge.dart';
import '../controllers/opname_report_controller.dart';

/// Layar Laporan & Stock Opname — mengacu pada `laporan_opname/screen.png`.
class OpnameReportView extends GetView<OpnameReportController> {
  const OpnameReportView({super.key});

  static const Color _successText = Color(0xFF047857);
  static const Color _errorText = Color(0xFFB91C1C);

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: controller.loadReport,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.lg,
              AppSpacing.xl,
              112,
            ),
            children: [
              // Header
              Text('Laporan & Opname', style: textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.lg),

              // Kartu Status Backup Foto Cloudinary
              Obx(() {
                final isConfigured = controller.isCloudinaryConfigured.value;
                final pendingCount = controller.pendingImageCount.value;
                final isSyncing = controller.isSyncingImages.value;

                final IconData cloudIcon;
                final Color cloudIconColor;
                final Color cloudIconBg;
                if (!isConfigured) {
                  cloudIcon = Icons.cloud_off_outlined;
                  cloudIconColor = AppColors.textSecondary;
                  cloudIconBg = AppColors.border;
                } else if (pendingCount > 0) {
                  cloudIcon = Icons.cloud_upload_outlined;
                  cloudIconColor = const Color(0xFFB45309);
                  cloudIconBg = AppColors.warning.withValues(alpha: 0.18);
                } else {
                  cloudIcon = Icons.cloud_done_outlined;
                  cloudIconColor = AppColors.secondary;
                  cloudIconBg = AppColors.secondary.withValues(alpha: 0.14);
                }

                return Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppRadius.lgBorder,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: cloudIconBg,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          cloudIcon,
                          size: 20,
                          color: cloudIconColor,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              controller.syncStatusTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              controller.syncStatusSubtitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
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
                      Material(
                        color: AppColors.background,
                        borderRadius: AppRadius.fullBorder,
                        child: InkWell(
                          key: const Key('btn_sync_cloudinary'),
                          onTap: isSyncing ? null : () => _handleSync(context),
                          borderRadius: AppRadius.fullBorder,
                          child: Container(
                            constraints: const BoxConstraints(
                              minWidth: 72,
                              minHeight: 44,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: AppRadius.fullBorder,
                              border: Border.all(color: AppColors.border),
                            ),
                            alignment: Alignment.center,
                            child: isSyncing
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.primary,
                                    ),
                                  )
                                : Text(
                                    'Sinkron',
                                    style: textTheme.labelSmall?.copyWith(
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: AppSpacing.lg),

              // Banner Stock Opname (Dark Charcoal Card)
              Container(
                padding: const EdgeInsets.all(AppSpacing.xl),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: AppRadius.xlBorder,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Mulai Stock Opname',
                      style: textTheme.titleLarge?.copyWith(
                        color: AppColors.background,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Cocokkan hitungan fisik rak dengan stok sistem secara cepat.',
                      style: textTheme.labelSmall?.copyWith(
                        color: AppColors.surface,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Material(
                      color: AppColors.background,
                      borderRadius: AppRadius.fullBorder,
                      child: InkWell(
                        key: const Key('btn_start_opname'),
                        onTap: controller.openStockOpname,
                        borderRadius: AppRadius.fullBorder,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 44),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                            vertical: AppSpacing.sm,
                          ),
                          child: Text(
                            'Hitung Fisik Sekarang',
                            style: textTheme.titleSmall?.copyWith(
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              // Rekap Bulanan Header + Month Switcher
              Obx(() {
                final recap = controller.monthlyRecap.value;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Rekap Bulan ${controller.selectedMonthLabel}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium?.copyWith(fontSize: 15),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Bulan sebelumnya',
                          onPressed: controller.previousMonth,
                          icon: const Icon(
                            Icons.chevron_left_rounded,
                            size: 20,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Bulan berikutnya',
                          onPressed: controller.nextMonth,
                          icon: const Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Expanded(
                          child: _MonthlyMetricCard(
                            label: 'Total Barang Masuk',
                            value:
                                '+${UnitConverter.formatPcs(recap.totalInPcs)}',
                            valueColor: _successText,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: _MonthlyMetricCard(
                            label: 'Total Barang Keluar',
                            value:
                                '-${UnitConverter.formatPcs(recap.totalOutPcs)}',
                            valueColor: _errorText,
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              }),
              const SizedBox(height: AppSpacing.lg),

              // Warna Paling Laris Bulan Ini
              Obx(() {
                final topColors =
                    controller.monthlyRecap.value.topSellingColors;
                final maxOut = topColors.isEmpty
                    ? 1
                    : topColors.first.totalOutPcs.clamp(1, 999999999);

                return Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: AppRadius.lgBorder,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Warna Paling Laris Bulan Ini',
                        style: textTheme.titleMedium?.copyWith(fontSize: 15),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      if (topColors.isEmpty)
                        Text(
                          'Belum ada data barang keluar pada bulan ini.',
                          style: textTheme.bodySmall,
                        )
                      else
                        Column(
                          children: [
                            for (var i = 0; i < topColors.length; i++) ...[
                              if (i > 0) const SizedBox(height: AppSpacing.md),
                              _TopColorBarRow(
                                item: topColors[i],
                                ratio: topColors[i].totalOutPcs / maxOut,
                              ),
                            ],
                          ],
                        ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: AppSpacing.xl),

              // Ekspor Arsip Laporan
              Text(
                'Ekspor Arsip Laporan',
                style: textTheme.titleMedium?.copyWith(fontSize: 15),
              ),
              const SizedBox(height: AppSpacing.sm),
              Obx(() {
                final exportingPdf = controller.isExportingPdf.value;
                final exportingCsv = controller.isExportingCsv.value;

                return Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('btn_export_pdf'),
                        onPressed:
                            exportingPdf ? null : () => _handleExportPdf(context),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: 14,
                          ),
                        ),
                        child: exportingPdf
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.primary,
                                ),
                              )
                            : const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.picture_as_pdf_outlined,
                                    size: 18,
                                  ),
                                  SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'Ekspor PDF',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('btn_export_csv'),
                        onPressed:
                            exportingCsv ? null : () => _handleExportCsv(context),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                            vertical: 14,
                          ),
                        ),
                        child: exportingCsv
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.primary,
                                ),
                              )
                            : const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.table_view_outlined,
                                    size: 18,
                                  ),
                                  SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'Ekspor CSV/Excel',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ],
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleSync(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await controller.syncPendingImages();
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.success ? AppColors.primary : AppColors.warning,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleExportPdf(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await controller.exportPdf();
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.success ? AppColors.primary : AppColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleExportCsv(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await controller.exportCsv();
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.success ? AppColors.primary : AppColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class _MonthlyMetricCard extends StatelessWidget {
  const _MonthlyMetricCard({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: AppRadius.lgBorder,
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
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
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.tabularStyle(
              textTheme.titleLarge?.copyWith(color: valueColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _TopColorBarRow extends StatelessWidget {
  const _TopColorBarRow({
    required this.item,
    required this.ratio,
  });

  final TopColorRecap item;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final clamped = ratio.clamp(0.05, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  ColorSwatchBadge(colorHex: item.colorHex, size: 14),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      item.colorName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              '${UnitConverter.formatPcs(item.totalOutPcs)} keluar',
              style: AppTheme.tabularStyle(
                textTheme.labelSmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: AppRadius.fullBorder,
          child: LinearProgressIndicator(
            value: clamped,
            minHeight: 8,
            backgroundColor: AppColors.surface,
            valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
          ),
        ),
      ],
    );
  }
}
