// GetX 4.x uses package:flutter/material.dart internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/sku_generator.dart';
import '../../../data/models/product_model.dart';
import '../../../data/models/variant_model.dart';
import '../../../data/repositories/product_repository.dart';
import '../../../data/services/image_storage_service.dart';
import '../../../shared/widgets/app_product_image.dart';
import '../../../shared/widgets/color_swatch_badge.dart';

/// Form Tambah / Edit Produk Induk.
/// Saat mode tambah baru, juga menyediakan bagian opsional untuk langsung
/// menambahkan varian warna pertama (dengan stok awal otomatis dicatat `IN`).
class ProductFormView extends StatefulWidget {
  const ProductFormView({
    super.key,
    this.editingProduct,
  });

  final ProductModel? editingProduct;

  @override
  State<ProductFormView> createState() => _ProductFormViewState();
}

class _ProductFormViewState extends State<ProductFormView> {
  static const List<String> _categoryPresets = [
    'Pashmina',
    'Segiempat',
    'Mukena',
    'Kerudung',
    'Bergo',
    'Ciput',
  ];

  static const List<String> _materialPresets = [
    'Ceruty Babydoll',
    'Armani Silk',
    'Voal Ultrafine',
    'Rayon Viscose',
    'Polycotton',
    'Jersey Premium',
  ];

  static const List<String> _sizePresets = [
    'All Size',
    'Standar',
    'Jumbo',
    '115x115',
    '130x130',
  ];

  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _categoryCtrl = TextEditingController();
  final _materialCtrl = TextEditingController();

  // Optional initial variant fields (only on create mode)
  final _variantColorCtrl = TextEditingController(text: 'Hitam');
  final _variantSizeCtrl = TextEditingController(text: 'All Size');
  final _variantSkuCtrl = TextEditingController();
  final _variantInitialStockCtrl = TextEditingController(text: '0');
  final _variantMinStockCtrl = TextEditingController(text: '5');
  final _variantRackCtrl = TextEditingController();

  late final ProductRepository _productRepo;
  late final ImageStorageService _imageService;

  ProductModel? _product;
  String? _localImagePath;
  String? _remoteImageUrl;
  ImageSyncStatus _imageSyncStatus = ImageSyncStatus.none;

  bool _includeInitialVariant = true;
  String _selectedColorHex = AppColors.fabricPresets.first.hex;
  bool _manualSkuEdited = false;
  Set<String> _existingSkus = {};
  bool _isSaving = false;

  bool get _isEdit => _product != null;

  @override
  void initState() {
    super.initState();
    _productRepo = Get.isRegistered<ProductRepository>()
        ? Get.find<ProductRepository>()
        : ProductRepository();
    _imageService = Get.isRegistered<ImageStorageService>()
        ? Get.find<ImageStorageService>()
        : ImageStorageService();

    final arg = widget.editingProduct ??
        (Get.arguments is ProductModel ? Get.arguments as ProductModel : null);
    _product = arg;

    if (arg != null) {
      _nameCtrl.text = arg.name;
      _categoryCtrl.text = arg.category;
      _materialCtrl.text = arg.material ?? '';
      _localImagePath = arg.localImagePath;
      _remoteImageUrl = arg.remoteImageUrl;
      _imageSyncStatus = arg.imageSyncStatus;
      _includeInitialVariant = false;
    } else {
      _categoryCtrl.text = 'Pashmina';
      _loadExistingSkus();
      _refreshAutoSku();
    }
  }

  Future<void> _loadExistingSkus() async {
    try {
      final skus = await _productRepo.getAllSkus();
      if (!mounted) return;
      setState(() {
        _existingSkus = skus;
      });
      _refreshAutoSku();
    } catch (_) {
      // Abaikan jika gagal memuat daftar SKU eksisting.
    }
  }

  void _refreshAutoSku({bool force = false}) {
    if (_isEdit || (!_includeInitialVariant && !force)) return;
    if (_manualSkuEdited && !force) return;

    final rawSku = SkuGenerator.generate(
      category: _categoryCtrl.text.trim().isEmpty
          ? 'Produk'
          : _categoryCtrl.text.trim(),
      material: _materialCtrl.text.trim(),
      productName: _nameCtrl.text.trim(),
      colorName: _variantColorCtrl.text.trim().isEmpty
          ? 'Warna'
          : _variantColorCtrl.text.trim(),
      size: _variantSizeCtrl.text.trim().isEmpty
          ? 'All Size'
          : _variantSizeCtrl.text.trim(),
    );
    _variantSkuCtrl.text = SkuGenerator.ensureUnique(rawSku, _existingSkus);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _categoryCtrl.dispose();
    _materialCtrl.dispose();
    _variantColorCtrl.dispose();
    _variantSizeCtrl.dispose();
    _variantSkuCtrl.dispose();
    _variantInitialStockCtrl.dispose();
    _variantMinStockCtrl.dispose();
    _variantRackCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final savedPath = await _imageService.pickAndSaveLocalImage(
        source: source,
        previousLocalPath: _localImagePath,
      );
      if (savedPath == null || !mounted) return;
      setState(() {
        _localImagePath = savedPath;
        _remoteImageUrl = null;
        _imageSyncStatus = ImageSyncStatus.pending;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal mengambil foto. Periksa izin kamera/galeri.'),
        ),
      );
    }
  }

  Future<void> _removeImage() async {
    final oldPath = _localImagePath;
    setState(() {
      _localImagePath = null;
      _remoteImageUrl = null;
      _imageSyncStatus = ImageSyncStatus.none;
    });
    if (oldPath != null) {
      await _imageService.deleteLocalImage(oldPath);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;

    setState(() => _isSaving = true);
    try {
      if (_isEdit) {
        await _productRepo.updateProduct(
          _product!.copyWith(
            name: _nameCtrl.text.trim(),
            category: _categoryCtrl.text.trim(),
            material: _materialCtrl.text.trim(),
            clearMaterial: _materialCtrl.text.trim().isEmpty,
            localImagePath: _localImagePath,
            clearLocalImagePath: _localImagePath == null,
            remoteImageUrl: _remoteImageUrl,
            clearRemoteImageUrl: _remoteImageUrl == null,
            imageSyncStatus: _imageSyncStatus,
          ),
        );
      } else if (_includeInitialVariant) {
        const uuid = Uuid();
        final now = DateTime.now().toUtc();
        final productId = uuid.v4();
        final initialStock =
            int.tryParse(_variantInitialStockCtrl.text.trim()) ?? 0;
        final minStock = int.tryParse(_variantMinStockCtrl.text.trim()) ?? 5;

        final newProduct = ProductModel(
          id: productId,
          name: _nameCtrl.text.trim(),
          category: _categoryCtrl.text.trim(),
          material: _materialCtrl.text.trim().isEmpty
              ? null
              : _materialCtrl.text.trim(),
          localImagePath: _localImagePath,
          remoteImageUrl: _remoteImageUrl,
          imageSyncStatus: _imageSyncStatus,
          createdAt: now,
          updatedAt: now,
        );

        final firstVariant = VariantModel(
          id: uuid.v4(),
          productId: productId,
          sku: _variantSkuCtrl.text.trim().toUpperCase(),
          colorName: _variantColorCtrl.text.trim(),
          colorHex: _selectedColorHex,
          size: _variantSizeCtrl.text.trim().isEmpty
              ? 'All Size'
              : _variantSizeCtrl.text.trim(),
          currentStock: initialStock,
          defectStock: 0,
          minStock: minStock,
          rackLocation: _variantRackCtrl.text.trim().isEmpty
              ? null
              : _variantRackCtrl.text.trim(),
          updatedAt: now,
        );

        await _productRepo.createProductWithVariants(
          product: newProduct,
          variants: [firstVariant],
        );
      } else {
        await _productRepo.createProduct(
          name: _nameCtrl.text.trim(),
          category: _categoryCtrl.text.trim(),
          material: _materialCtrl.text.trim(),
          localImagePath: _localImagePath,
          remoteImageUrl: _remoteImageUrl,
          imageSyncStatus: _imageSyncStatus,
        );
      }

      if (!mounted) return;
      Get.back<bool>(result: true);
    } catch (error) {
      if (!mounted) return;
      final message = error.toString().contains('UNIQUE')
          ? 'SKU sudah digunakan varian lain. Silakan ubah kode SKU.'
          : 'Gagal menyimpan produk: $error';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasPhoto = (_localImagePath?.isNotEmpty ?? false) ||
        (_remoteImageUrl?.isNotEmpty ?? false);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Get.back<void>(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: Text(_isEdit ? 'Ubah Info Produk' : 'Tambah Produk Baru'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.md,
              AppSpacing.xl,
              AppSpacing.xxl,
            ),
            children: [
              // Foto Produk Section
              Text('Foto Produk', style: textTheme.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: AppRadius.xlBorder,
                ),
                child: Column(
                  children: [
                    AspectRatio(
                      aspectRatio: 16 / 10,
                      child: AppProductImage(
                        localImagePath: _localImagePath,
                        remoteImageUrl: _remoteImageUrl,
                        borderRadius: AppRadius.lgBorder,
                        placeholderIconSize: 40,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _pickImage(ImageSource.camera),
                            icon: const Icon(Icons.photo_camera_outlined, size: 18),
                            label: const Text('Kamera'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _pickImage(ImageSource.gallery),
                            icon: const Icon(Icons.photo_library_outlined, size: 18),
                            label: const Text('Galeri'),
                          ),
                        ),
                      ],
                    ),
                    if (hasPhoto) ...[
                      const SizedBox(height: AppSpacing.xs),
                      TextButton.icon(
                        onPressed: _removeImage,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 16,
                          color: AppColors.error,
                        ),
                        label: Text(
                          'Hapus Foto',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),

              // Nama Produk
              Text('Nama Model Produk *', style: textTheme.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                key: const Key('product_name_field'),
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => _refreshAutoSku(),
                decoration: const InputDecoration(
                  hintText: 'Contoh: Pashmina Ceruty Babydoll',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nama model produk wajib diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.lg),

              // Kategori
              Text('Kategori *', style: textTheme.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final preset in _categoryPresets)
                    ChoiceChip(
                      label: Text(preset),
                      selected: _categoryCtrl.text.trim().toLowerCase() ==
                          preset.toLowerCase(),
                      onSelected: (_) {
                        setState(() {
                          _categoryCtrl.text = preset;
                        });
                        _refreshAutoSku();
                      },
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _categoryCtrl,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) {
                  setState(() {});
                  _refreshAutoSku();
                },
                decoration: const InputDecoration(
                  hintText: 'Atau tulis kategori lain...',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Kategori produk wajib diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.lg),

              // Bahan Kain
              Text('Bahan Kain (Opsional)', style: textTheme.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _materialCtrl,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) {
                  setState(() {});
                  _refreshAutoSku();
                },
                decoration: const InputDecoration(
                  hintText: 'Contoh: Armani Silk, Voal Ultrafine',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final mat in _materialPresets)
                    ActionChip(
                      label: Text(mat),
                      onPressed: () {
                        setState(() {
                          _materialCtrl.text = mat;
                        });
                        _refreshAutoSku();
                      },
                    ),
                ],
              ),

              // Bagian Varian Awal (hanya saat buat produk baru)
              if (!_isEdit) ...[
                const SizedBox(height: AppSpacing.xl),
                const Divider(),
                const SizedBox(height: AppSpacing.md),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  activeTrackColor: AppColors.primary,
                  title: Text(
                    'Langsung tambah varian pertama',
                    style: textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    'Stok dicatat di level varian warna & ukuran.',
                    style: textTheme.bodySmall,
                  ),
                  value: _includeInitialVariant,
                  onChanged: (val) {
                    setState(() => _includeInitialVariant = val);
                    if (val) _refreshAutoSku();
                  },
                ),
                if (_includeInitialVariant) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text('Pilih Warna Kain', style: textTheme.labelLarge),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final preset in AppColors.fabricPresets.take(8))
                        _PresetColorPill(
                          preset: preset,
                          isSelected: _variantColorCtrl.text.trim().toLowerCase() ==
                              preset.name.toLowerCase(),
                          onTap: () {
                            setState(() {
                              _variantColorCtrl.text = preset.name;
                              _selectedColorHex = preset.hex;
                            });
                            _refreshAutoSku();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _variantColorCtrl,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) => _refreshAutoSku(),
                    decoration: InputDecoration(
                      hintText: 'Nama warna kain',
                      prefixIcon: Padding(
                        padding: const EdgeInsets.all(14),
                        child: ColorSwatchBadge(
                          colorHex: _selectedColorHex,
                          size: 18,
                        ),
                      ),
                    ),
                    validator: (value) {
                      if (_includeInitialVariant &&
                          (value == null || value.trim().isEmpty)) {
                        return 'Nama warna wajib diisi';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text('Ukuran', style: textTheme.labelLarge),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final size in _sizePresets)
                        ChoiceChip(
                          label: Text(size),
                          selected: _variantSizeCtrl.text.trim() == size,
                          onSelected: (_) {
                            setState(() => _variantSizeCtrl.text = size);
                            _refreshAutoSku();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text('SKU Otomatis', style: textTheme.labelLarge),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: _variantSkuCtrl,
                    textCapitalization: TextCapitalization.characters,
                    onChanged: (_) => _manualSkuEdited = true,
                    decoration: InputDecoration(
                      hintText: 'Mis. PSH-CRT-HTM-ALL',
                      suffixIcon: IconButton(
                        tooltip: 'Buat ulang SKU otomatis',
                        onPressed: () {
                          _manualSkuEdited = false;
                          _refreshAutoSku(force: true);
                        },
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                      ),
                    ),
                    validator: (value) {
                      if (_includeInitialVariant &&
                          (value == null || value.trim().isEmpty)) {
                        return 'SKU varian wajib diisi';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Stok Awal (Pcs)', style: textTheme.labelLarge),
                            const SizedBox(height: AppSpacing.sm),
                            TextFormField(
                              key: const Key('initial_stock_field'),
                              controller: _variantInitialStockCtrl,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              style: AppTheme.tabularStyle(textTheme.bodyMedium),
                              decoration: const InputDecoration(hintText: '0'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Min. Stok', style: textTheme.labelLarge),
                            const SizedBox(height: AppSpacing.sm),
                            TextFormField(
                              controller: _variantMinStockCtrl,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              style: AppTheme.tabularStyle(textTheme.bodyMedium),
                              decoration: const InputDecoration(hintText: '5'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text('Lokasi Rak (Opsional)', style: textTheme.labelLarge),
                  const SizedBox(height: AppSpacing.sm),
                  TextFormField(
                    controller: _variantRackCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      hintText: 'Contoh: Rak A-01',
                    ),
                  ),
                ],
              ],

              const SizedBox(height: AppSpacing.xxl),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  key: const Key('save_product_button'),
                  onPressed: _isSaving ? null : _submit,
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.background,
                          ),
                        )
                      : Text(
                          _isEdit ? 'Simpan Perubahan' : 'Simpan Produk',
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

class _PresetColorPill extends StatelessWidget {
  const _PresetColorPill({
    required this.preset,
    required this.isSelected,
    required this.onTap,
  });

  final FabricColorPreset preset;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: isSelected ? AppColors.primary : AppColors.surface,
      borderRadius: AppRadius.fullBorder,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.fullBorder,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ColorSwatchBadge(
                colorHex: preset.hex,
                size: 14,
                borderColor:
                    isSelected ? AppColors.background : AppColors.border,
              ),
              const SizedBox(width: 6),
              Text(
                preset.name,
                style: textTheme.labelSmall?.copyWith(
                  color: isSelected
                      ? AppColors.background
                      : AppColors.textPrimary,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
