// GetX 4.x uses package:flutter/material.dart internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_colors.dart';
import '../../../shared/widgets/floating_pill_navbar.dart';
import '../../dashboard/views/dashboard_view.dart';
import '../../history/views/history_view.dart';
import '../../opname_report/views/opname_report_view.dart';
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
              children: const [
                DashboardView(),
                ProductCatalogView(),
                HistoryView(),
                OpnameReportView(),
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
