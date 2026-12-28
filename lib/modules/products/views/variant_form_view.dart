// GetX 4.x uses package:flutter/material.dart internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/sku_generator.dart';
import '../../../core/utils/unit_converter.dart';
import '../../../data/models/product_model.dart';
import '../../../data/models/variant_model.dart';
import '../../../data/repositories/product_repository.dart';
import '../../../data/services/image_storage_service.dart';
import '../../../shared/widgets/app_product_image.dart';
import '../../../shared/widgets/color_swatch_badge.dart';

/// Form Tambah / Edit Varian Warna & Ukuran.
///
/// Aturan bisnis mutlak (`AGENTS.md`):
/// - Pada mode edit varian, angka `current_stock` TIDAK boleh diubah langsung
///   lewat form ini (hanya tampil read-only).
/// - Pada mode tambah varian baru, stok awal (`> 0`) otomatis dicatat sebagai
///   mutasi `IN` di `stock_movements` dalam satu transaksi atomik.
class VariantFormView extends StatefulWidget {
  const VariantFormView({
    super.key,
    this.product,
    this.editingVariant,
  });

  final ProductModel? product;
  final VariantModel? editingVariant;

  @override
  State<VariantFormView> createState() => _VariantFormViewState();
}

class _VariantFormViewState extends State<VariantFormView> {
  static const List<String> _sizePresets = [
    'All Size',
    'Standar',
    'Jumbo',
    '115x115',
    '130x130',
    'S',
    'M',
    'L',
    'XL',
  ];

  /// Warna tambahan untuk mode custom color swatch.
  static const List<String> _extraCustomHexes = [
    '#F8BBD0',
    '#E6CCB2',
    '#B5838D',
    '#6D6875',
    '#A3B18A',
    '#588157',
    '#DDA15E',
    '#BC6C25',
    '#457B9D',
    '#1D3557',
    '#8D5B4C',
    '#374151',
  ];

  final _formKey = GlobalKey<FormState>();
  final _colorNameCtrl = TextEditingController();
  final _customHexCtrl = TextEditingController();
  final _sizeCtrl = TextEditingController();
  final _skuCtrl = TextEditingController();
  final _initialStockCtrl = TextEditingController(text: '0');
  final _minStockCtrl = TextEditingController(text: '5');
  final _rackCtrl = TextEditingController();

  late final ProductRepository _productRepo;
  late final ImageStorageService _imageService;

  ProductModel? _product;
  VariantModel? _editingVariant;

  String _selectedColorHex = AppColors.fabricPresets.first.hex;
  bool _manualSkuEdited = false;
  Set<String> _existingSkus = {};

  String? _localImagePath;
  String? _remoteImageUrl;
  ImageSyncStatus _imageSyncStatus = ImageSyncStatus.none;
  bool _isSaving = false;

  bool get _isEdit => _editingVariant != null;

  @override
  void initState() {
    super.initState();
    _productRepo = Get.isRegistered<ProductRepository>()
        ? Get.find<ProductRepository>()
        : ProductRepository();
    _imageService = Get.isRegistered<ImageStorageService>()
        ? Get.find<ImageStorageService>()
        : ImageStorageService();

    final args = Get.arguments;
    if (widget.product != null) {
      _product = widget.product;
    } else if (args is Map && args['product'] is ProductModel) {
      _product = args['product'] as ProductModel;
    }

    if (widget.editingVariant != null) {
      _editingVariant = widget.editingVariant;
    } else if (args is Map && args['variant'] is VariantModel) {
      _editingVariant = args['variant'] as VariantModel;
    }

    if (_editingVariant != null) {
      final v = _editingVariant!;
      _colorNameCtrl.text = v.colorName;
      _selectedColorHex = v.colorHex ?? AppColors.fabricPresets.first.hex;
      _customHexCtrl.text = _selectedColorHex;
      _sizeCtrl.text = v.size;
      _skuCtrl.text = v.sku;
      _minStockCtrl.text = v.minStock.toString();
      _rackCtrl.text = v.rackLocation ?? '';
      _localImagePath = v.localImagePath;
      _remoteImageUrl = v.remoteImageUrl;
      _imageSyncStatus = v.imageSyncStatus;
      _manualSkuEdited = true;
    } else {
      _colorNameCtrl.text = AppColors.fabricPresets.first.name;
      _selectedColorHex = AppColors.fabricPresets.first.hex;
      _customHexCtrl.text = _selectedColorHex;
      _sizeCtrl.text = 'All Size';
      _loadExistingSkus();
      _refreshAutoSku();
    }
  }

  Future<void> _loadExistingSkus() async {
    try {
      final skus = await _productRepo.getAllSkus();
      if (!mounted) return;
      setState(() => _existingSkus = skus);
      _refreshAutoSku();
    } catch (_) {
      // Abaikan jika gagal memuat daftar SKU.
    }
  }

  void _refreshAutoSku({bool force = false}) {
    if (_manualSkuEdited && !force) return;
    final product = _product;
    final rawSku = SkuGenerator.generate(
      category: product?.category ?? 'Produk',
      material: product?.material,
      productName: product?.name,
      colorName: _colorNameCtrl.text.trim().isEmpty
          ? 'Warna'
          : _colorNameCtrl.text.trim(),
      size: _sizeCtrl.text.trim().isEmpty ? 'All Size' : _sizeCtrl.text.trim(),
    );
    final blocked = Set<String>.from(_existingSkus);
    if (_editingVariant != null) {
      blocked.remove(_editingVariant!.sku.toUpperCase());
    }
    _skuCtrl.text = SkuGenerator.ensureUnique(rawSku, blocked);
  }

  @override
  void dispose() {
    _colorNameCtrl.dispose();
    _customHexCtrl.dispose();
    _sizeCtrl.dispose();
    _skuCtrl.dispose();
    _initialStockCtrl.dispose();
    _minStockCtrl.dispose();
    _rackCtrl.dispose();
    super.dispose();
  }

  void _applyHexInput(String raw) {
    final cleaned = raw.trim().replaceFirst('#', '');
    if (cleaned.length == 6 && int.tryParse(cleaned, radix: 16) != null) {
      setState(() {
        _selectedColorHex = '#${cleaned.toUpperCase()}';
      });
    }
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
          content: Text('Gagal mengambil foto varian. Coba lagi.'),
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
    final product = _product;
    if (product == null && _editingVariant == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Produk induk tidak ditemukan.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final minStock = int.tryParse(_minStockCtrl.text.trim()) ?? 5;
      final cleanSize =
          _sizeCtrl.text.trim().isEmpty ? 'All Size' : _sizeCtrl.text.trim();
      final cleanRack =
          _rackCtrl.text.trim().isEmpty ? null : _rackCtrl.text.trim();

      if (_isEdit) {
        await _productRepo.updateVariantMetadata(
          _editingVariant!.copyWith(
            sku: _skuCtrl.text.trim().toUpperCase(),
            colorName: _colorNameCtrl.text.trim(),
            colorHex: _selectedColorHex,
            size: cleanSize,
            minStock: minStock,
            rackLocation: cleanRack,
            clearRackLocation: cleanRack == null,
            localImagePath: _localImagePath,
            clearLocalImagePath: _localImagePath == null,
            remoteImageUrl: _remoteImageUrl,
            clearRemoteImageUrl: _remoteImageUrl == null,
            imageSyncStatus: _imageSyncStatus,
          ),
        );
      } else {
        final initialStock = int.tryParse(_initialStockCtrl.text.trim()) ?? 0;
        await _productRepo.createVariant(
          productId: product!.id,
          sku: _skuCtrl.text.trim().toUpperCase(),
          colorName: _colorNameCtrl.text.trim(),
          colorHex: _selectedColorHex,
          size: cleanSize,
          initialStock: initialStock,
          minStock: minStock,
          rackLocation: cleanRack,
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
          ? 'SKU sudah terpakai oleh varian lain. Silakan ubah kode SKU.'
          : 'Gagal menyimpan varian: $error';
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
        title: Text(_isEdit ? 'Ubah Varian' : 'Tambah Varian Baru'),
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
              if (_product != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppRadius.lgBorder,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.inventory_2_outlined,
                        size: 18,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          '${_product!.name} (${_product!.category})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],

              // Read-only stock summary on edit mode (NEVER edit current_stock directly)
              if (_isEdit) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppRadius.lgBorder,
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.lock_outline_rounded,
                            size: 16,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Saldo Stok Saat Ini (Terkunci)',
                              style: textTheme.titleSmall,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.xs,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: AppRadius.fullBorder,
                            ),
                            child: Text(
                              'Layak Jual: ${UnitConverter.formatPcs(_editingVariant!.currentStock)}',
                              style: AppTheme.tabularStyle(
                                textTheme.labelSmall?.copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.xs,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: AppRadius.fullBorder,
                            ),
                            child: Text(
                              'Stok BS: ${UnitConverter.formatPcs(_editingVariant!.defectStock)}',
                              style: AppTheme.tabularStyle(
                                textTheme.labelSmall?.copyWith(
                                  color: const Color(0xFFB45309),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Angka stok hanya dapat diubah melalui Catat Cepat atau Stock Opname agar kartu stok tetap akurat.',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
              ],

              // Preset Swatch Warna Kain
              Text('Pilih Warna Kain *', style: textTheme.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final preset in AppColors.fabricPresets)
                    _FabricPresetChip(
                      preset: preset,
                      isSelected: _colorNameCtrl.text.trim().toLowerCase() ==
                          preset.name.toLowerCase(),
                      onTap: () {
                        setState(() {
                          _colorNameCtrl.text = preset.name;
                          _selectedColorHex = preset.hex;
                          _customHexCtrl.text = preset.hex;
                        });
                        _refreshAutoSku();
                      },
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),

              // Input Nama Warna + Custom Color Hex
              TextFormField(
                controller: _colorNameCtrl,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => _refreshAutoSku(),
                decoration: InputDecoration(
                  hintText: 'Nama warna kain (contoh: Sage Green)',
                  prefixIcon: Padding(
                    padding: const EdgeInsets.all(14),
                    child: ColorSwatchBadge(
                      colorHex: _selectedColorHex,
                      size: 18,
                    ),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nama warna wajib diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),

              // Custom Color Palette & Hex Input
              Text('Warna Kustom (Opsional)', style: textTheme.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final hex in _extraCustomHexes)
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedColorHex = hex;
                          _customHexCtrl.text = hex;
                        });
                      },
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.fromHex(hex),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _selectedColorHex.toUpperCase() ==
                                    hex.toUpperCase()
                                ? AppColors.primary
                                : AppColors.border,
                            width: _selectedColorHex.toUpperCase() ==
                                    hex.toUpperCase()
                                ? 2.5
                                : 1.2,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _customHexCtrl,
                textCapitalization: TextCapitalization.characters,
                onChanged: _applyHexInput,
                decoration: const InputDecoration(
                  hintText: 'Kode Hex warna (mis. #9CAF88)',
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Ukuran
              Text('Ukuran *', style: textTheme.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final size in _sizePresets)
                    ChoiceChip(
                      label: Text(size),
                      selected: _sizeCtrl.text.trim() == size,
                      onSelected: (_) {
                        setState(() => _sizeCtrl.text = size);
                        _refreshAutoSku();
                      },
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _sizeCtrl,
                onChanged: (_) => _refreshAutoSku(),
                decoration: const InputDecoration(
                  hintText: 'Contoh: All Size, Jumbo, 115x115',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Ukuran varian wajib diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.lg),

              // SKU
              Text('Kode SKU *', style: textTheme.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _skuCtrl,
                textCapitalization: TextCapitalization.characters,
                onChanged: (_) => _manualSkuEdited = true,
                decoration: InputDecoration(
                  hintText: 'Contoh: MKN-SLK-SGE-JMB',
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
                  if (value == null || value.trim().isEmpty) {
                    return 'Kode SKU wajib diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.lg),

              // Stok Awal (hanya pada mode Tambah Varian Baru)
              if (!_isEdit) ...[
                Text('Stok Awal (Pcs)', style: textTheme.labelLarge),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _initialStockCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: AppTheme.tabularStyle(textTheme.bodyMedium),
                  decoration: const InputDecoration(
                    hintText: '0',
                    helperText:
                        'Jika > 0, otomatis tercatat sebagai Barang Masuk (IN) di kartu stok.',
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],

              // Min Stock & Lokasi Rak
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Min. Stok Alert', style: textTheme.labelLarge),
                        const SizedBox(height: AppSpacing.sm),
                        TextFormField(
                          controller: _minStockCtrl,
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
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Lokasi Rak', style: textTheme.labelLarge),
                        const SizedBox(height: AppSpacing.sm),
                        TextFormField(
                          controller: _rackCtrl,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            hintText: 'Mis. Rak A-01',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // Foto Varian (Opsional)
              Text('Foto Khusus Varian (Opsional)', style: textTheme.labelLarge),
              const SizedBox(height: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: AppRadius.xlBorder,
                ),
                child: Column(
                  children: [
                    if (hasPhoto) ...[
                      AspectRatio(
                        aspectRatio: 16 / 9,
                        child: AppProductImage(
                          localImagePath: _localImagePath,
                          remoteImageUrl: _remoteImageUrl,
                          borderRadius: AppRadius.lgBorder,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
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
                    if (hasPhoto)
                      TextButton.icon(
                        onPressed: _removeImage,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 16,
                          color: AppColors.error,
                        ),
                        label: Text(
                          'Hapus Foto Varian',
                          style: textTheme.labelSmall?.copyWith(
                            color: AppColors.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.xxl),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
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
                          _isEdit ? 'Simpan Perubahan' : 'Simpan Varian',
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

class _FabricPresetChip extends StatelessWidget {
  const _FabricPresetChip({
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
