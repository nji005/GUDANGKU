/// Utilitas format tanggal & jam WIB (UTC+7) berbahasa Indonesia
/// untuk Riwayat Kartu Stok, Laporan Opname, dan ekspor PDF/CSV.
class DateFormatter {
  DateFormatter._();

  static const Duration _wibOffset = Duration(hours: 7);

  static const List<String> _monthShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static const List<String> _monthFull = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static const List<String> _dayFull = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  /// Mengonversi [dateTime] ke waktu WIB (UTC+7).
  static DateTime toWib(DateTime dateTime) {
    final utc = dateTime.toUtc();
    return utc.add(_wibOffset);
  }

  /// Format jam WIB: `14:30 WIB`.
  static String formatTimeWib(DateTime dateTime) {
    final wib = toWib(dateTime);
    final hour = wib.hour.toString().padLeft(2, '0');
    final minute = wib.minute.toString().padLeft(2, '0');
    return '$hour:$minute WIB';
  }

  /// Format tanggal singkat: `28 Des 2026`.
  static String formatDate(DateTime dateTime) {
    final wib = toWib(dateTime);
    return '${wib.day} ${_monthShort[wib.month - 1]} ${wib.year}';
  }

  /// Format tanggal lengkap dengan hari: `Senin, 28 Desember 2026`.
  static String formatFullDate(DateTime dateTime) {
    final wib = toWib(dateTime);
    final dayName = _dayFull[wib.weekday - 1];
    final monthName = _monthFull[wib.month - 1];
    return '$dayName, ${wib.day} $monthName ${wib.year}';
  }

  /// Format tanggal & jam WIB: `28 Des 2026, 14:30 WIB`.
  static String formatDateTimeWib(DateTime dateTime) {
    return '${formatDate(dateTime)}, ${formatTimeWib(dateTime)}';
  }

  /// Format bulan & tahun untuk rekap bulanan: `Desember 2026`.
  static String formatMonthYear(DateTime dateTime) {
    final wib = toWib(dateTime);
    return '${_monthFull[wib.month - 1]} ${wib.year}';
  }

  /// Label grup tanggal untuk Riwayat / Kartu Stok:
  /// `Hari Ini`, `Kemarin`, atau tanggal singkat (`28 Des 2026`).
  static String formatGroupHeader(DateTime dateTime, {DateTime? now}) {
    final wibTarget = toWib(dateTime);
    final wibNow = toWib(now ?? DateTime.now());

    final targetDay = DateTime(wibTarget.year, wibTarget.month, wibTarget.day);
    final today = DateTime(wibNow.year, wibNow.month, wibNow.day);
    final differenceDays = today.difference(targetDay).inDays;

    if (differenceDays == 0) return 'Hari Ini';
    if (differenceDays == 1) return 'Kemarin';
    return formatDate(dateTime);
  }

  /// Kunci grup tanggal stabil (`YYYY-MM-DD` dalam WIB) untuk pengelompokan riwayat.
  static String dateKeyWib(DateTime dateTime) {
    final wib = toWib(dateTime);
    final month = wib.month.toString().padLeft(2, '0');
    final day = wib.day.toString().padLeft(2, '0');
    return '${wib.year}-$month-$day';
  }

  /// Serialisasi ke ISO-8601 UTC string untuk penyimpanan konsisten di SQLite.
  static String toIsoString(DateTime dateTime) =>
      dateTime.toUtc().toIso8601String();

  /// Parsing ISO-8601 string dari SQLite menjadi [DateTime].
  static DateTime parseIso(String value) => DateTime.parse(value);
}
