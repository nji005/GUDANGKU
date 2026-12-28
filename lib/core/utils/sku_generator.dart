import '../constants/app_colors.dart';

/// Generator SKU otomatis untuk produk tekstil muslimah.
/// Contoh hasil: `MKN-SLK-SGE-JMB` (Mukena - Silk - Sage Green - Jumbo).
class SkuGenerator {
  SkuGenerator._();

  static const Map<String, String> _categoryCodes = {
    'mukena': 'MKN',
    'pashmina': 'PSH',
    'segiempat': 'SGE',
    'segi empat': 'SGE',
    'kerudung': 'KRD',
    'hijab': 'HJB',
    'bergo': 'BRG',
    'khimar': 'KHM',
    'ciput': 'CPT',
    'inner': 'INR',
    'gamis': 'GMS',
  };

  static const Map<String, String> _materialCodes = {
    'silk': 'SLK',
    'armani silk': 'SLK',
    'sutra': 'STR',
    'ceruty': 'CRT',
    'ceruty babydoll': 'CRT',
    'voal': 'VOL',
    'paris': 'PRS',
    'jersey': 'JRS',
    'katun': 'KTN',
    'katun mikro': 'KTM',
    'rayon': 'RYN',
    'crinkle': 'CRK',
    'airflow': 'AFW',
    'kaos': 'KOS',
    'satin': 'STN',
    'chiffon': 'CHF',
    'plisket': 'PLS',
    'spandex': 'SPX',
  };

  static const Map<String, String> _sizeCodes = {
    'all size': 'ALL',
    'allsize': 'ALL',
    'jumbo': 'JMB',
    'standar': 'STD',
    'standard': 'STD',
    'reguler': 'REG',
    'regular': 'REG',
    'mini': 'MNI',
    'dewasa': 'DWS',
    'anak': 'ANK',
    'syari': 'SYR',
    "syar'i": 'SYR',
    'xs': 'XS',
    's': 'S',
    'm': 'M',
    'l': 'L',
    'xl': 'XL',
    'xxl': 'XXL',
  };

  /// Menghasilkan SKU terstruktur dari kategori, bahan (atau nama model),
  /// warna kain, dan ukuran.
  static String generate({
    required String category,
    required String colorName,
    String? material,
    String? productName,
    String size = 'All Size',
  }) {
    final categoryPart = _resolveCode(
      category,
      _categoryCodes,
      fallbackDefault: 'PRD',
    );

    final secondSource = (material != null && material.trim().isNotEmpty)
        ? material
        : (productName ?? '');
    final materialPart = secondSource.trim().isNotEmpty
        ? _resolveCode(secondSource, _materialCodes, fallbackDefault: 'STD')
        : null;

    final preset = AppColors.findPresetByName(colorName);
    final colorPart = preset?.code ?? _abbreviate(colorName, fallback: 'WRN');

    final sizePart = _resolveSizeCode(size);

    final parts = <String>[
      categoryPart,
      ?materialPart,
      colorPart,
      if (sizePart.isNotEmpty) sizePart,
    ];

    return parts.join('-');
  }

  /// Memastikan SKU unik terhadap kumpulan SKU yang sudah ada
  /// dengan menambahkan akhiran angka (`-02`, `-03`, dst.) jika bentrok.
  static String ensureUnique(String baseSku, Iterable<String> existingSkus) {
    final normalizedExisting =
        existingSkus.map((sku) => sku.trim().toUpperCase()).toSet();
    final candidate = baseSku.trim().toUpperCase();
    if (!normalizedExisting.contains(candidate)) {
      return candidate;
    }

    var counter = 2;
    while (true) {
      final suffix = counter.toString().padLeft(2, '0');
      final nextCandidate = '$candidate-$suffix';
      if (!normalizedExisting.contains(nextCandidate)) {
        return nextCandidate;
      }
      counter++;
    }
  }

  static String _resolveCode(
    String raw,
    Map<String, String> dictionary, {
    required String fallbackDefault,
  }) {
    final cleaned = raw.trim().toLowerCase();
    if (cleaned.isEmpty) return fallbackDefault;

    if (dictionary.containsKey(cleaned)) {
      return dictionary[cleaned]!;
    }

    for (final entry in dictionary.entries) {
      if (cleaned.contains(entry.key)) {
        return entry.value;
      }
    }

    return _abbreviate(raw, fallback: fallbackDefault);
  }

  static String _resolveSizeCode(String size) {
    final cleaned = size.trim().toLowerCase();
    if (cleaned.isEmpty) return 'ALL';
    if (_sizeCodes.containsKey(cleaned)) {
      return _sizeCodes[cleaned]!;
    }

    // Jika ukuran berupa dimensi seperti "115x115" atau "180 x 75", ambil angka depan.
    final dimensionMatch = RegExp(r'^(\d{2,3})\s*[xX×]\s*\d{2,3}$')
        .firstMatch(cleaned);
    if (dimensionMatch != null) {
      return dimensionMatch.group(1)!;
    }

    return _abbreviate(size, fallback: 'ALL');
  }

  /// Membuat singkatan 3 huruf kapital yang mudah dibaca dari input teks bebas.
  static String _abbreviate(String input, {required String fallback}) {
    final normalized = input
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9\s]'), ' ')
        .trim();
    if (normalized.isEmpty) return fallback;

    final words =
        normalized.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return fallback;

    if (words.length >= 2) {
      final buffer = StringBuffer();
      for (final word in words) {
        if (buffer.length < 3) {
          buffer.write(word[0]);
        }
      }
      if (buffer.length < 3 && words.last.length > 1) {
        buffer.write(words.last[1]);
      }
      if (buffer.length < 3 && words.first.length > 1) {
        buffer.write(words.first[1]);
      }
      return buffer.toString().substring(
            0,
            buffer.length >= 3 ? 3 : buffer.length,
          );
    }

    final single = words.first;
    if (single.length <= 3) return single;

    // Prioritaskan huruf pertama + konsonan berikutnya agar mirip singkatan bahasa Indonesia.
    final firstChar = single[0];
    final consonants = single
        .substring(1)
        .replaceAll(RegExp(r'[AEIOU]'), '');
    final combined = '$firstChar$consonants';
    if (combined.length >= 3) {
      return combined.substring(0, 3);
    }

    return single.substring(0, 3);
  }
}
