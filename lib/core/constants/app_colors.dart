import 'package:flutter/painting.dart';

/// Model preset warna kain muslimah untuk pemilih warna cepat dan SKU.
class FabricColorPreset {
  const FabricColorPreset({
    required this.name,
    required this.hex,
    required this.code,
  });

  final String name;
  final String hex;
  final String code;

  Color get color => AppColors.fromHex(hex);
}

/// Token warna aplikasi Gudangku sesuai `docs/DESIGN.md`
/// serta daftar preset warna kain tekstil muslimah.
class AppColors {
  AppColors._();

  // Brand & Core Tokens
  static const Color primary = Color(0xFF18181B);
  static const Color secondary = Color(0xFF3B82F6);
  static const Color accent = secondary;

  // Neutral Surfaces & Text
  static const Color background = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFF3F4F6);
  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color border = Color(0xFFE5E7EB);

  // Semantic Tokens
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);

  // Soft Semantic Tints (flat badge & pill backgrounds)
  static const Color accentSoft = Color(0xFFEFF6FF);
  static const Color successSoft = Color(0xFFECFDF5);
  static const Color warningSoft = Color(0xFFFFFBEB);
  static const Color errorSoft = Color(0xFFFEF2F2);

  // Image Scrim Tokens (untuk teks di atas foto produk agar kontras WCAG AA)
  static const Color scrimStart = Color(0x00000000);
  static const Color scrimEnd = Color(0xB8000000);

  /// Daftar preset warna kain muslimah yang umum di gudang kerudung & mukena.
  static const List<FabricColorPreset> fabricPresets = [
    FabricColorPreset(name: 'Hitam', hex: '#18181B', code: 'HTM'),
    FabricColorPreset(name: 'Sage Green', hex: '#9CAF88', code: 'SGE'),
    FabricColorPreset(name: 'Mocca', hex: '#967969', code: 'MCA'),
    FabricColorPreset(name: 'Dusty Pink', hex: '#D8A7B1', code: 'DPK'),
    FabricColorPreset(name: 'Broken White', hex: '#F5F3EE', code: 'BWT'),
    FabricColorPreset(name: 'Navy', hex: '#1E293B', code: 'NVY'),
    FabricColorPreset(name: 'Milo', hex: '#B0937A', code: 'MLO'),
    FabricColorPreset(name: 'Terracotta', hex: '#C26D53', code: 'TRC'),
    FabricColorPreset(name: 'Wardah', hex: '#6C91A5', code: 'WRD'),
    FabricColorPreset(name: 'Mauve', hex: '#B784A7', code: 'MVE'),
    FabricColorPreset(name: 'Khaki', hex: '#C3B091', code: 'KHK'),
    FabricColorPreset(name: 'Maroon', hex: '#7F1D1D', code: 'MRN'),
    FabricColorPreset(name: 'Cream', hex: '#EFE6D5', code: 'CRM'),
    FabricColorPreset(name: 'Coksu', hex: '#C4A484', code: 'CKS'),
    FabricColorPreset(name: 'Abu Muda', hex: '#D1D5DB', code: 'ABM'),
    FabricColorPreset(name: 'Emerald', hex: '#065F46', code: 'EMR'),
  ];

  /// Mengonversi string hex (`#RRGGBB` atau `RRGGBB`) menjadi [Color].
  static Color fromHex(String? hex, {Color fallback = surface}) {
    if (hex == null || hex.trim().isEmpty) return fallback;
    final cleaned = hex.trim().replaceFirst('#', '');
    if (cleaned.length == 6) {
      final value = int.tryParse('FF$cleaned', radix: 16);
      if (value != null) return Color(value);
    } else if (cleaned.length == 8) {
      final value = int.tryParse(cleaned, radix: 16);
      if (value != null) return Color(value);
    }
    return fallback;
  }

  /// Mencari preset warna kain berdasarkan nama (case-insensitive).
  static FabricColorPreset? findPresetByName(String colorName) {
    final target = colorName.trim().toLowerCase();
    for (final preset in fabricPresets) {
      if (preset.name.toLowerCase() == target) {
        return preset;
      }
    }
    return null;
  }
}
