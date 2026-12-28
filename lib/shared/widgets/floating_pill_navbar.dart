// GetX 4.x uses package:flutter/material.dart internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// Floating white pill bottom navigation bar dengan soft shadow,
/// 4 tab utama (Beranda, Produk, Riwayat, Laporan), dan center charcoal `+` FAB.
class FloatingPillNavbar extends StatelessWidget {
  const FloatingPillNavbar({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
    required this.onCenterFabTap,
  });

  final int currentIndex;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onCenterFabTap;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: SizedBox(
          height: 76,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              // Floating white pill container
              Container(
                height: 64,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: AppRadius.fullBorder,
                  border: Border.all(
                    color: AppColors.border.withValues(alpha: 0.75),
                  ),
                  boxShadow: AppTheme.floatingNavShadow,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _NavTabButton(
                        icon: Icons.home_outlined,
                        activeIcon: Icons.home_rounded,
                        label: 'Beranda',
                        isActive: currentIndex == 0,
                        onTap: () => onTabSelected(0),
                      ),
                    ),
                    Expanded(
                      child: _NavTabButton(
                        icon: Icons.grid_view_outlined,
                        activeIcon: Icons.grid_view_rounded,
                        label: 'Produk',
                        isActive: currentIndex == 1,
                        onTap: () => onTabSelected(1),
                      ),
                    ),
                    const SizedBox(width: 60),
                    Expanded(
                      child: _NavTabButton(
                        icon: Icons.history_rounded,
                        activeIcon: Icons.history_rounded,
                        label: 'Riwayat',
                        isActive: currentIndex == 2,
                        onTap: () => onTabSelected(2),
                      ),
                    ),
                    Expanded(
                      child: _NavTabButton(
                        icon: Icons.bar_chart_rounded,
                        activeIcon: Icons.bar_chart_rounded,
                        label: 'Laporan',
                        isActive: currentIndex == 3,
                        onTap: () => onTabSelected(3),
                      ),
                    ),
                  ],
                ),
              ),

              // Elevated center charcoal "+" FAB (Catat Cepat)
              Positioned(
                top: 0,
                child: Semantics(
                  button: true,
                  label: 'Catat stok masuk atau keluar',
                  child: Material(
                    color: AppColors.primary,
                    shape: const CircleBorder(),
                    elevation: 0,
                    child: InkWell(
                      onTap: onCenterFabTap,
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: AppTheme.floatingNavShadow,
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.add_rounded,
                          size: 26,
                          color: AppColors.background,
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

class _NavTabButton extends StatelessWidget {
  const _NavTabButton({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isActive ? AppColors.secondary : AppColors.textSecondary;

    return Semantics(
      selected: isActive,
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.fullBorder,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(isActive ? activeIcon : icon, size: 21, color: color),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 11,
                      fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                      color: color,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
