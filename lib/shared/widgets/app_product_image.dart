import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
// GetX 4.x uses package:flutter/material.dart internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

/// Smart image loader hybrid offline-first sesuai strategi `AGENTS.md`:
/// 1. Cek `localImagePath` (jika file ada di disk -> `Image.file`, hemat bandwidth).
/// 2. Fallback ke `remoteImageUrl` (`CachedNetworkImage`).
/// 3. Fallback terakhir ke placeholder ikon tekstil.
class AppProductImage extends StatelessWidget {
  const AppProductImage({
    super.key,
    this.localImagePath,
    this.remoteImageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.placeholderIconSize = 32,
  });

  final String? localImagePath;
  final String? remoteImageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final double placeholderIconSize;

  @override
  Widget build(BuildContext context) {
    final child = _buildImage();
    if (borderRadius == null) return child;
    return ClipRRect(
      borderRadius: borderRadius!,
      child: child,
    );
  }

  Widget _buildImage() {
    final cleanLocal = localImagePath?.trim();
    if (cleanLocal != null && cleanLocal.isNotEmpty) {
      final file = File(cleanLocal);
      if (file.existsSync()) {
        return Image.file(
          file,
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (_, _, _) => _buildRemoteOrPlaceholder(),
        );
      }
    }
    return _buildRemoteOrPlaceholder();
  }

  Widget _buildRemoteOrPlaceholder() {
    final cleanRemote = remoteImageUrl?.trim();
    if (cleanRemote != null && cleanRemote.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: cleanRemote,
        width: width,
        height: height,
        fit: fit,
        placeholder: (_, _) => _buildPlaceholder(isLoading: true),
        errorWidget: (_, _, _) => _buildPlaceholder(),
      );
    }
    return _buildPlaceholder();
  }

  Widget _buildPlaceholder({bool isLoading = false}) {
    return Container(
      width: width,
      height: height,
      color: AppColors.surface,
      alignment: Alignment.center,
      child: isLoading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.textSecondary,
              ),
            )
          : Icon(
              Icons.checkroom_outlined,
              size: placeholderIconSize,
              color: AppColors.textSecondary,
            ),
    );
  }
}
