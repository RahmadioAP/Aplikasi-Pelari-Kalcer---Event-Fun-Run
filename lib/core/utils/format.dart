const _bulanId = [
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
const _bulanEn = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _hariId = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];
const _hariEn = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

String rupiah(
  int value, {
  String languageCode = 'id',
  bool freeWhenZero = true,
}) {
  if (value == 0 && freeWhenZero) {
    return languageCode == 'en' ? 'Free' : 'Gratis';
  }
  final separator = languageCode == 'en' ? ',' : '.';
  final prefix = languageCode == 'en' ? 'IDR ' : 'Rp';
  final s = value.abs().toString();
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(separator);
    out.write(s[i]);
  }
  return '${value < 0 ? '-' : ''}$prefix$out';
}

String tanggalPendek(DateTime d, {String languageCode = 'id'}) {
  final months = languageCode == 'en' ? _bulanEn : _bulanId;
  return '${d.day} ${months[d.month - 1].substring(0, 3)} ${d.year}';
}

String hariTanggal(DateTime d, {String languageCode = 'id'}) {
  final days = languageCode == 'en' ? _hariEn : _hariId;
  final months = languageCode == 'en' ? _bulanEn : _bulanId;
  return '${days[d.weekday - 1]}, ${d.day} ${months[d.month - 1]} ${d.year}';
}

String jam(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

String jarak(double km) =>
    km == km.roundToDouble() ? '${km.toInt()}K' : '${km}K';
