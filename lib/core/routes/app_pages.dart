// GetX 4.x uses package:flutter/material.dart internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../modules/dashboard/bindings/dashboard_binding.dart';
import '../../modules/dashboard/views/dashboard_view.dart';
import '../../modules/history/bindings/history_binding.dart';
import '../../modules/history/views/history_view.dart';
import '../../modules/main_navigation/bindings/main_navigation_binding.dart';
import '../../modules/main_navigation/views/main_navigation_view.dart';
import '../../modules/products/bindings/products_binding.dart';
import '../../modules/products/views/product_catalog_view.dart';
import '../../modules/products/views/product_detail_view.dart';
import '../../modules/products/views/product_form_view.dart';
import '../../modules/products/views/variant_form_view.dart';
import '../../modules/quick_record/bindings/quick_record_binding.dart';
import '../../modules/quick_record/views/quick_record_view.dart';
import '../constants/app_colors.dart';
import 'app_routes.dart';

/// Definisi halaman & route GetX.
/// Aplikasi langsung membuka `MainNavigationView` tanpa layar login.
class AppPages {
  AppPages._();

  static const String initial = AppRoutes.mainNavigation;

  static final List<GetPage<dynamic>> routes = [
    GetPage<dynamic>(
      name: AppRoutes.mainNavigation,
      page: () => const MainNavigationView(),
      binding: MainNavigationBinding(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.dashboard,
      page: () => const DashboardView(),
      binding: DashboardBinding(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.products,
      page: () => const ProductCatalogView(),
      binding: ProductsBinding(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.productDetail,
      page: () => const ProductDetailView(),
      binding: ProductDetailBinding(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.productForm,
      page: () => const ProductFormView(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.variantForm,
      page: () => const VariantFormView(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.quickRecord,
      page: () => const QuickRecordView(),
      binding: QuickRecordBinding(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.history,
      page: () => const HistoryView(),
      binding: HistoryBinding(),
    ),
    GetPage<dynamic>(
      name: AppRoutes.opnameReport,
      page: () => const _RoutePlaceholderView(
        title: 'Laporan & Stock Opname',
        subtitle: 'Hitung fisik gudang, rekap bulanan, dan ekspor PDF/CSV.',
      ),
    ),
  ];
}

class _RoutePlaceholderView extends StatelessWidget {
  const _RoutePlaceholderView({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(
                    Icons.inventory_2_outlined,
                    size: 28,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: textTheme.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
