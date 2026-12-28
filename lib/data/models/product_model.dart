import '../../core/utils/date_formatter.dart';

/// Status sinkronisasi foto lokal ke Cloudinary.
enum ImageSyncStatus {
  none('NONE'),
  pending('PENDING'),
  synced('SYNCED');

  const ImageSyncStatus(this.value);

  final String value;

  static ImageSyncStatus fromValue(String? raw) {
    final normalized = (raw ?? '').trim().toUpperCase();
    for (final status in ImageSyncStatus.values) {
      if (status.value == normalized) {
        return status;
      }
    }
    return ImageSyncStatus.none;
  }
}

/// Model produk induk (`products`).
/// Hanya menyimpan identitas model, kategori, bahan, dan foto utama.
/// Angka stok wajib dikelola di level varian ([VariantModel]).
class ProductModel {
  const ProductModel({
    required this.id,
    required this.name,
    required this.category,
    this.material,
    this.localImagePath,
    this.remoteImageUrl,
    this.imageSyncStatus = ImageSyncStatus.none,
    this.isArchived = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String category;
  final String? material;
  final String? localImagePath;
  final String? remoteImageUrl;
  final ImageSyncStatus imageSyncStatus;
  final bool isArchived;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory ProductModel.fromMap(Map<String, Object?> map) {
    return ProductModel(
      id: map['id'] as String,
      name: map['name'] as String,
      category: map['category'] as String,
      material: map['material'] as String?,
      localImagePath: map['local_image_path'] as String?,
      remoteImageUrl: map['remote_image_url'] as String?,
      imageSyncStatus: ImageSyncStatus.fromValue(
        map['image_sync_status'] as String?,
      ),
      isArchived: (map['is_archived'] as int? ?? 0) == 1,
      createdAt: DateFormatter.parseIso(map['created_at'] as String),
      updatedAt: DateFormatter.parseIso(map['updated_at'] as String),
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'name': name,
      'category': category,
      'material': material,
      'local_image_path': localImagePath,
      'remote_image_url': remoteImageUrl,
      'image_sync_status': imageSyncStatus.value,
      'is_archived': isArchived ? 1 : 0,
      'created_at': DateFormatter.toIsoString(createdAt),
      'updated_at': DateFormatter.toIsoString(updatedAt),
    };
  }

  ProductModel copyWith({
    String? id,
    String? name,
    String? category,
    String? material,
    bool clearMaterial = false,
    String? localImagePath,
    bool clearLocalImagePath = false,
    String? remoteImageUrl,
    bool clearRemoteImageUrl = false,
    ImageSyncStatus? imageSyncStatus,
    bool? isArchived,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ProductModel(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      material: clearMaterial ? null : (material ?? this.material),
      localImagePath:
          clearLocalImagePath ? null : (localImagePath ?? this.localImagePath),
      remoteImageUrl:
          clearRemoteImageUrl ? null : (remoteImageUrl ?? this.remoteImageUrl),
      imageSyncStatus: imageSyncStatus ?? this.imageSyncStatus,
      isArchived: isArchived ?? this.isArchived,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ProductModel &&
        other.id == id &&
        other.name == name &&
        other.category == category &&
        other.material == material &&
        other.localImagePath == localImagePath &&
        other.remoteImageUrl == remoteImageUrl &&
        other.imageSyncStatus == imageSyncStatus &&
        other.isArchived == isArchived &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        category,
        material,
        localImagePath,
        remoteImageUrl,
        imageSyncStatus,
        isArchived,
        createdAt,
        updatedAt,
      );

  @override
  String toString() {
    return 'ProductModel(id: $id, name: $name, category: $category, '
        'isArchived: $isArchived)';
  }
}
