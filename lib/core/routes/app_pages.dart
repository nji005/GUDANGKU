// GetX 4.x uses package:flutter/material.dart internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../constants/app_colors.dart';
import 'app_routes.dart';

/// Definisi halaman & route GetX.
/// Pada Fase 1, layar masih berupa placeholder yang akan diganti
/// oleh modul sebenarnya pada Fase 3 hingga Fase 6.
class AppPages {
  AppPages._();

  static const String initial = AppRoutes.mainNavigation;

  static final List<GetPage<dynamic>> routes = [
    GetPage<dynamic>(
      name: AppRoutes.mainNavigation,
      page: () => const _RoutePlaceholderView(
        title: 'Gudangku',
        subtitle: 'Beranda — siap dikembangkan pada fase berikutnya.',
      ),
    ),
    GetPage<dynamic>(
      name: AppRoutes.dashboard,
      page: () => const _RoutePlaceholderView(
        title: 'Beranda',
        subtitle: 'Ringkasan stok gudang tekstil muslimah.',
      ),
    ),
    GetPage<dynamic>(
      name: AppRoutes.products,
      page: () => const _RoutePlaceholderView(
        title: 'Katalog Produk & Stok',
        subtitle: 'Daftar model kerudung, pashmina, segiempat, dan mukena.',
      ),
    ),
    GetPage<dynamic>(
      name: AppRoutes.productDetail,
      page: () => const _RoutePlaceholderView(
        title: 'Detail Produk & Varian',
        subtitle: 'Daftar varian warna, ukuran, dan lokasi rak.',
      ),
    ),
    GetPage<dynamic>(
      name: AppRoutes.productForm,
      page: () => const _RoutePlaceholderView(
        title: 'Form Produk & Varian',
        subtitle: 'Tambah atau ubah informasi produk induk dan varian warna.',
      ),
    ),
    GetPage<dynamic>(
      name: AppRoutes.quickRecord,
      page: () => const _RoutePlaceholderView(
        title: 'Catat Cepat',
        subtitle: 'Batch input stok masuk, keluar, dan cacat per warna.',
      ),
    ),
    GetPage<dynamic>(
      name: AppRoutes.history,
      page: () => const _RoutePlaceholderView(
        title: 'Riwayat / Kartu Stok',
        subtitle: 'Catatan mutasi stok permanen per varian.',
      ),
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
