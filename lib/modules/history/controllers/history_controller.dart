// GetX 4.x uses package:flutter/material.dart internally.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/utils/date_formatter.dart';
import '../../../data/models/stock_movement_model.dart';
import '../../../data/repositories/stock_repository.dart';

/// Filter kategori mutasi pada layar Riwayat / Kartu Stok.
enum HistoryFilter {
  all('Semua'),
  stockIn('Masuk'),
  stockOut('Keluar'),
  opname('Opname'),
  defect('Cacat (BS)');

  const HistoryFilter(this.label);

  final String label;

  MovementType? get singleMovementType {
    switch (this) {
      case HistoryFilter.all:
      case HistoryFilter.defect:
        return null;
      case HistoryFilter.stockIn:
        return MovementType.stockIn;
      case HistoryFilter.stockOut:
        return MovementType.stockOut;
      case HistoryFilter.opname:
        return MovementType.adjust;
    }
  }
}

/// Kelompok riwayat mutasi berdasarkan tanggal WIB.
class HistoryDateGroup {
  const HistoryDateGroup({
    required this.dateKey,
    required this.headerLabel,
    required this.items,
  });

  final String dateKey;
  final String headerLabel;
  final List<StockMovementDetail> items;
}

/// Controller untuk layar Riwayat / Kartu Stok (`HistoryView`).
/// Seluruh data bersifat permanen (read-only / immutable stock ledger).
class HistoryController extends GetxController {
  HistoryController({
    StockRepository? stockRepository,
  }) : _stockRepository = stockRepository ?? Get.find<StockRepository>();

  final StockRepository _stockRepository;

  final TextEditingController searchTextController = TextEditingController();

  final RxList<StockMovementDetail> movements = <StockMovementDetail>[].obs;
  final Rx<HistoryFilter> selectedFilter = HistoryFilter.all.obs;
  final RxString searchQuery = ''.obs;
  final Rxn<DateTimeRange> dateRange = Rxn<DateTimeRange>();
  final RxBool isLoading = false.obs;

  int _loadRequestId = 0;

  @override
  void onInit() {
    super.onInit();
    loadMovements();
  }

  @override
  void onClose() {
    searchTextController.dispose();
    super.onClose();
  }

  bool get hasActiveFilters =>
      selectedFilter.value != HistoryFilter.all ||
      searchQuery.value.trim().isNotEmpty ||
      dateRange.value != null;

  /// Mengelompokkan daftar mutasi per tanggal WIB secara kronologis terbalik.
  List<HistoryDateGroup> get groupedMovements {
    final map = <String, List<StockMovementDetail>>{};
    final order = <String>[];
    final now = DateTime.now();

    for (final detail in movements) {
      final key = DateFormatter.dateKeyWib(detail.movement.createdAt);
      if (!map.containsKey(key)) {
        map[key] = <StockMovementDetail>[];
        order.add(key);
      }
      map[key]!.add(detail);
    }

    return order.map((key) {
      final items = map[key]!;
      final sampleDate = items.first.movement.createdAt;
      final groupPrefix = DateFormatter.formatGroupHeader(sampleDate, now: now);
      final shortDate = DateFormatter.formatDate(sampleDate);
      final header = (groupPrefix == 'Hari Ini' || groupPrefix == 'Kemarin')
          ? '$groupPrefix • $shortDate'
          : DateFormatter.formatFullDate(sampleDate);

      return HistoryDateGroup(
        dateKey: key,
        headerLabel: header.toUpperCase(),
        items: items,
      );
    }).toList();
  }

  String get formattedDateRangeLabel {
    final range = dateRange.value;
    if (range == null) return '';
    final startStr = DateFormatter.formatDate(
      DateTime.utc(range.start.year, range.start.month, range.start.day, 12),
    );
    final endStr = DateFormatter.formatDate(
      DateTime.utc(range.end.year, range.end.month, range.end.day, 12),
    );
    if (startStr == endStr) return startStr;
    return '$startStr – $endStr';
  }

  /// Memuat riwayat mutasi stok dari SQLite sesuai filter aktif.
  Future<void> loadMovements() async {
    final requestId = ++_loadRequestId;
    isLoading.value = true;
    try {
      DateTime? startUtc;
      DateTime? endUtc;
      final range = dateRange.value;
      if (range != null) {
        startUtc = DateTime.utc(
          range.start.year,
          range.start.month,
          range.start.day,
        ).subtract(const Duration(hours: 7));
        endUtc = DateTime.utc(
          range.end.year,
          range.end.month,
          range.end.day,
        )
            .add(const Duration(days: 1))
            .subtract(const Duration(hours: 7, milliseconds: 1));
      }

      final filter = selectedFilter.value;
      final rows = await _stockRepository.getStockMovements(
        type: filter.singleMovementType,
        startDate: startUtc,
        endDate: endUtc,
        searchQuery: searchQuery.value,
      );
      if (requestId != _loadRequestId) return;

      if (filter == HistoryFilter.defect) {
        movements.assignAll(
          rows.where(
            (item) =>
                item.movement.type == MovementType.toDefect ||
                item.movement.type == MovementType.defectOut,
          ),
        );
      } else {
        movements.assignAll(rows);
      }
    } finally {
      if (requestId == _loadRequestId) {
        isLoading.value = false;
      }
    }
  }

  Future<void> selectFilter(HistoryFilter filter) async {
    if (selectedFilter.value == filter) return;
    selectedFilter.value = filter;
    await loadMovements();
  }

  Future<void> onSearchChanged(String value) async {
    searchQuery.value = value;
    await loadMovements();
  }

  Future<void> clearSearch() async {
    searchTextController.clear();
    searchQuery.value = '';
    await loadMovements();
  }

  Future<void> setDateRange(DateTimeRange? range) async {
    dateRange.value = range;
    await loadMovements();
  }

  Future<void> clearDateRange() async {
    dateRange.value = null;
    await loadMovements();
  }

  Future<void> resetFilters() async {
    searchTextController.clear();
    searchQuery.value = '';
    selectedFilter.value = HistoryFilter.all;
    dateRange.value = null;
    await loadMovements();
  }
}
