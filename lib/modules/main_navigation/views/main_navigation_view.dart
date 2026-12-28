// GetX 4.x uses package:flutter/material.dart internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/empty_state_widget.dart';
import '../../../shared/widgets/floating_pill_navbar.dart';
import '../../products/views/product_catalog_view.dart';
import '../controllers/main_navigation_controller.dart';

/// Shell navigasi utama aplikasi Gudangku (tanpa layar login).
/// Memuat 4 tab utama dalam [IndexedStack] di atas [FloatingPillNavbar].
class MainNavigationView extends GetView<MainNavigationController> {
  const MainNavigationView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Obx(
            () => IndexedStack(
              index: controller.currentIndex.value,
              children: [
                _TabPlaceholderScreen(
                  title: 'Beranda',
                  subtitle:
                      'Ringkasan KPI stok, aksi cepat, dan peringatan stok menipis akan hadir di Fase 5.',
                  icon: Icons.home_outlined,
                  actionLabel: 'Buka Katalog Produk',
                  onAction: () => controller.switchTab(1),
                ),
                const ProductCatalogView(),
                const _TabPlaceholderScreen(
                  title: 'Riwayat / Kartu Stok',
                  subtitle:
                      'Catatan mutasi stok permanen dikelompokkan per tanggal akan hadir di Fase 5.',
                  icon: Icons.history_rounded,
                ),
                const _TabPlaceholderScreen(
                  title: 'Laporan & Stock Opname',
                  subtitle:
                      'Hitung fisik opname, rekap bulanan, sinkronisasi Cloudinary, dan ekspor PDF/CSV akan hadir di Fase 6.',
                  icon: Icons.bar_chart_rounded,
                ),
              ],
            ),
          ),

          // Floating Pill Bottom Navigation Bar
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Obx(
              () => FloatingPillNavbar(
                currentIndex: controller.currentIndex.value,
                onTabSelected: controller.switchTab,
                onCenterFabTap: controller.openQuickRecord,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabPlaceholderScreen extends StatelessWidget {
  const _TabPlaceholderScreen({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.lg,
          AppSpacing.xl,
          112,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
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
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(title, style: textTheme.headlineMedium),
            const SizedBox(height: AppSpacing.xl),
            EmptyStateWidget(
              icon: icon,
              title: title,
              subtitle: subtitle,
              actionLabel: actionLabel,
              onAction: onAction,
            ),
          ],
        ),
      ),
    );
  }
}
