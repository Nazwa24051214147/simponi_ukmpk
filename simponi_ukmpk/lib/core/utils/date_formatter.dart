class AppDateFormatter {
  AppDateFormatter._();

  static const List<String> _days = [
    '',
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static const List<String> _months = [
    '',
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

  /// Format DateTime menjadi "Hari, Tanggal Bulan Tahun", contoh: "Senin, 14 Desember 2026".
  static String format(DateTime date) {
    final local = date.isUtc ? date.toLocal() : date;
    return '${_days[local.weekday]}, ${local.day} ${_months[local.month]} ${local.year}';
  }

  /// Format string tanggal ISO/database menjadi "Hari, Tanggal Bulan Tahun".
  static String formatString(String? raw, {String fallback = '-'}) {
    if (raw == null || raw.trim().isEmpty) return fallback;
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) return raw;
    return format(parsed);
  }

  /// Format rentang tanggal untuk tampilan UI tanpa mengubah data asli.
  static String formatRange(
    String? start,
    String? end, {
    String emptyFallback = 'Belum dijadwalkan',
    String openEndLabel = 'Selesai',
  }) {
    if (start == null || start.trim().isEmpty) return emptyFallback;
    final startText = formatString(start);
    if (end == null || end.trim().isEmpty) {
      return '$startText s/d $openEndLabel';
    }
    final endText = formatString(end);
    if (startText == endText) return startText;
    return '$startText s/d $endText';
  }
}
