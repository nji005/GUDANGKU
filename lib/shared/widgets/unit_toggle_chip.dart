// GetX 4.x uses package:flutter/material.dart internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_units.dart';
import '../../core/theme/app_theme.dart';

/// Pemilih cepat satuan transaksi Pcs (x1), Lusin (x12), dan Kodi (x20)
/// bergaya full-pill dengan touch target minimal 44px.
class UnitToggleChip extends StatelessWidget {
  const UnitToggleChip({
    super.key,
    required this.selectedUnit,
    required this.onChanged,
    this.showMultiplierHint = false,
  });

  final StockUnit selectedUnit;
  final ValueChanged<StockUnit> onChanged;
  final bool showMultiplierHint;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      children: [
        for (var i = 0; i < StockUnit.values.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _UnitPillButton(
              unit: StockUnit.values[i],
              isSelected: StockUnit.values[i] == selectedUnit,
              showMultiplierHint: showMultiplierHint,
              textTheme: textTheme,
              onTap: () => onChanged(StockUnit.values[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _UnitPillButton extends StatelessWidget {
  const _UnitPillButton({
    required this.unit,
    required this.isSelected,
    required this.showMultiplierHint,
    required this.textTheme,
    required this.onTap,
  });

  final StockUnit unit;
  final bool isSelected;
  final bool showMultiplierHint;
  final TextTheme textTheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = showMultiplierHint && unit != StockUnit.pcs
        ? '${unit.label} (×${unit.multiplier})'
        : unit.label;

    return Material(
      color: isSelected ? AppColors.primary : AppColors.surface,
      borderRadius: AppRadius.fullBorder,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.fullBorder,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color:
                  isSelected ? AppColors.background : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
