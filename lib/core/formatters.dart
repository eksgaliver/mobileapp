const List<String> _months = <String>[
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

const List<String> _weekdays = <String>[
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

String formatLongDate(DateTime date) =>
    '${_weekdays[date.weekday - 1]}, ${date.day} ${_months[date.month - 1]} ${date.year}';

String formatShortDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';

String formatClock(DateTime date) =>
    '${date.hour.toString().padLeft(2, '0')}.${date.minute.toString().padLeft(2, '0')}';

/// Jakarta tidak memakai DST: WIB selalu UTC+7.
DateTime toWib(DateTime value) => value.toUtc().add(const Duration(hours: 7));

/// Jam WIB (HH.mm) — semua tampilan presensi memakai zona ini, bukan zona
/// perangkat, supaya jam absen tidak bergeser saat HP memakai UTC.
String formatClockWib(DateTime value) {
  final DateTime wib = toWib(value);
  return '${wib.hour.toString().padLeft(2, '0')}.'
      '${wib.minute.toString().padLeft(2, '0')}';
}

/// Jam WIB lengkap dengan detik untuk jam berjalan di layar Absensi.
String formatClockWibSeconds(DateTime value) {
  final DateTime wib = toWib(value);
  return '${wib.hour.toString().padLeft(2, '0')}:'
      '${wib.minute.toString().padLeft(2, '0')}:'
      '${wib.second.toString().padLeft(2, '0')}';
}

String greeting(DateTime date) {
  if (date.hour < 11) return 'Selamat pagi';
  if (date.hour < 15) return 'Selamat siang';
  if (date.hour < 18) return 'Selamat sore';
  return 'Selamat malam';
}

String percent(double value) => '${(value * 100).round()}%';

/// Rupiah tanpa desimal dengan pemisah ribuan titik (gaya Indonesia).
String formatRupiah(num value) {
  final bool negative = value < 0;
  final String digits = value.round().abs().toString();
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < digits.length; i += 1) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write('.');
    out.write(digits[i]);
  }
  return '${negative ? '-' : ''}Rp $out';
}
