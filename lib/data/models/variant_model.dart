import '../../core/utils/date_formatter.dart';
import 'product_model.dart';

/// Model varian produk (`product_variants`) berdasarkan kombinasi warna & ukuran.
/// Seluruh saldo stok (`currentStock`, `defectStock`, `minStock`) disimpan
/// dalam satuan dasar **Pcs** di level ini.
class VariantModel {
  const VariantModel({
    required this.id,
    required this.productId,
    required this.sku,
    required this.colorName,
    this.colorHex,
    this.size = 'All Size',
    this.currentStock = 0,
    this.defectStock = 0,
    this.minStock = 5,
    this.rackLocation,
    this.localImagePath,
    this.remoteImageUrl,
    this.imageSyncStatus = ImageSyncStatus.none,
    required this.updatedAt,
  });

  final String id;
  final String productId;
  final String sku;
  final String colorName;
  final String? colorHex;
  final String size;
  final int currentStock;
  final int defectStock;
  final int minStock;
  final String? rackLocation;
  final String? localImagePath;
  final String? remoteImageUrl;
  final ImageSyncStatus imageSyncStatus;
  final DateTime updatedAt;

  /// True jika stok layak jual sudah habis (0 pcs).
  bool get isOutOfStock => currentStock <= 0;

  /// True jika stok layak jual masih ada namun berada pada/di bawah batas minimum.
  bool get isLowStock => currentStock > 0 && currentStock <= minStock;

  /// Total fisik di gudang (layak jual + cacat/BS).
  int get totalPhysicalStock => currentStock + defectStock;

  factory VariantModel.fromMap(Map<String, Object?> map) {
    return VariantModel(
      id: map['id'] as String,
      productId: map['product_id'] as String,
      sku: map['sku'] as String,
      colorName: map['color_name'] as String,
      colorHex: map['color_hex'] as String?,
      size: (map['size'] as String?) ?? 'All Size',
      currentStock: (map['current_stock'] as int?) ?? 0,
      defectStock: (map['defect_stock'] as int?) ?? 0,
      minStock: (map['min_stock'] as int?) ?? 5,
      rackLocation: map['rack_location'] as String?,
      localImagePath: map['local_image_path'] as String?,
      remoteImageUrl: map['remote_image_url'] as String?,
      imageSyncStatus: ImageSyncStatus.fromValue(
        map['image_sync_status'] as String?,
      ),
      updatedAt: DateFormatter.parseIso(map['updated_at'] as String),
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'product_id': productId,
      'sku': sku,
      'color_name': colorName,
      'color_hex': colorHex,
      'size': size,
      'current_stock': currentStock,
      'defect_stock': defectStock,
      'min_stock': minStock,
      'rack_location': rackLocation,
      'local_image_path': localImagePath,
      'remote_image_url': remoteImageUrl,
      'image_sync_status': imageSyncStatus.value,
      'updated_at': DateFormatter.toIsoString(updatedAt),
    };
  }

  VariantModel copyWith({
    String? id,
    String? productId,
    String? sku,
    String? colorName,
    String? colorHex,
    bool clearColorHex = false,
    String? size,
    int? currentStock,
    int? defectStock,
    int? minStock,
    String? rackLocation,
    bool clearRackLocation = false,
    String? localImagePath,
    bool clearLocalImagePath = false,
    String? remoteImageUrl,
    bool clearRemoteImageUrl = false,
    ImageSyncStatus? imageSyncStatus,
    DateTime? updatedAt,
  }) {
    return VariantModel(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      sku: sku ?? this.sku,
      colorName: colorName ?? this.colorName,
      colorHex: clearColorHex ? null : (colorHex ?? this.colorHex),
      size: size ?? this.size,
      currentStock: currentStock ?? this.currentStock,
      defectStock: defectStock ?? this.defectStock,
      minStock: minStock ?? this.minStock,
      rackLocation:
          clearRackLocation ? null : (rackLocation ?? this.rackLocation),
      localImagePath:
          clearLocalImagePath ? null : (localImagePath ?? this.localImagePath),
      remoteImageUrl:
          clearRemoteImageUrl ? null : (remoteImageUrl ?? this.remoteImageUrl),
      imageSyncStatus: imageSyncStatus ?? this.imageSyncStatus,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is VariantModel &&
        other.id == id &&
        other.productId == productId &&
        other.sku == sku &&
        other.colorName == colorName &&
        other.colorHex == colorHex &&
        other.size == size &&
        other.currentStock == currentStock &&
        other.defectStock == defectStock &&
        other.minStock == minStock &&
        other.rackLocation == rackLocation &&
        other.localImagePath == localImagePath &&
        other.remoteImageUrl == remoteImageUrl &&
        other.imageSyncStatus == imageSyncStatus &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        productId,
        sku,
        colorName,
        colorHex,
        size,
        currentStock,
        defectStock,
        minStock,
        rackLocation,
        localImagePath,
        remoteImageUrl,
        imageSyncStatus,
        updatedAt,
      );

  @override
  String toString() {
    return 'VariantModel(id: $id, sku: $sku, colorName: $colorName, '
        'size: $size, currentStock: $currentStock, defectStock: $defectStock)';
  }
}
