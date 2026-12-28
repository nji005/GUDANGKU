// GetX 4.x uses package:flutter/material.dart internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

/// Indikator bulatan warna kain dengan border tipis agar warna terang
/// seperti Broken White tetap kontras di atas latar putih.
class ColorSwatchBadge extends StatelessWidget {
  const ColorSwatchBadge({
    super.key,
    this.colorHex,
    this.color,
    this.size = 16,
    this.borderColor = AppColors.border,
    this.borderWidth = 1.2,
  });

  final String? colorHex;
  final Color? color;
  final double size;
  final Color borderColor;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    final resolvedColor = color ?? AppColors.fromHex(colorHex);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: resolvedColor,
        shape: BoxShape.circle,
        border: Border.all(
          color: borderColor,
          width: borderWidth,
        ),
      ),
    );
  }
}

/// Tumpukan mini swatch dots (maks 3 warna) untuk badge "X Warna" pada kartu katalog.
class MiniSwatchStack extends StatelessWidget {
  const MiniSwatchStack({
    super.key,
    required this.colorHexes,
    this.dotSize = 10,
  });

  final List<String?> colorHexes;
  final double dotSize;

  @override
  Widget build(BuildContext context) {
    final items = colorHexes.isEmpty
        ? const <String?>['#D8A7B1', '#9CAF88', '#EFE6D5']
        : colorHexes.take(3).toList();
    final overlap = dotSize * 0.35;
    final totalWidth = dotSize + ((items.length - 1) * (dotSize - overlap));

    return SizedBox(
      width: totalWidth,
      height: dotSize,
      child: Stack(
        children: [
          for (var i = 0; i < items.length; i++)
            Positioned(
              left: i * (dotSize - overlap),
              child: Container(
                width: dotSize,
                height: dotSize,
                decoration: BoxDecoration(
                  color: AppColors.fromHex(items[i]),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.background,
                    width: 1.2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
