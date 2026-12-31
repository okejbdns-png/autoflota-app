import 'package:intl/intl.dart';

DateTime today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

DateTime? parseDate(String? s) {
  if (s == null || s.isEmpty) return null;
  try {
    final p = s.split('-');
    return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
  } catch (_) {
    return null;
  }
}

String fmtIso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String fmtDate(DateTime? d) =>
    d == null ? '—' : DateFormat('dd.MM.yyyy').format(d);

/// Liczba dni od [a] do [b] (b - a), niezależnie od zmiany czasu.
int daysBetween(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day)
    .difference(DateTime.utc(a.year, a.month, a.day))
    .inDays;

DateTime addMonths(DateTime d, int m) {
  final total = d.month - 1 + m;
  final y = d.year + total ~/ 12;
  final mo = total % 12 + 1;
  final last = DateTime(y, mo + 1, 0).day;
  return DateTime(y, mo, d.day > last ? last : d.day);
}

String fmtMoney(double v) => '${NumberFormat('#,##0.00', 'pl_PL').format(v)} zł';

String fmtMoney0(double v) => '${NumberFormat('#,##0', 'pl_PL').format(v)} zł';

String fmtNum(double v, [int d = 1]) =>
    NumberFormat.decimalPatternDigits(locale: 'pl_PL', decimalDigits: d)
        .format(v);

const List<String> kMonthShort = [
  'sty', 'lut', 'mar', 'kwi', 'maj', 'cze',
  'lip', 'sie', 'wrz', 'paź', 'lis', 'gru',
];

String fmtKm(int v) => '${NumberFormat('#,##0', 'pl_PL').format(v)} km';

int? parseKm(String s) => int.tryParse(s.replaceAll(RegExp(r'[^0-9]'), ''));

double? parseMoney(String s) =>
    double.tryParse(s.trim().replaceAll(' ', '').replaceAll(',', '.'));

String daysPhrase(int d) {
  if (d > 1) return 'za $d dni';
  if (d == 1) return 'jutro';
  if (d == 0) return 'dzisiaj';
  final a = -d;
  if (a == 1) return '1 dzień po terminie';
  return '$a dni po terminie';
}

/// Stabilny (między uruchomieniami) skrót tekstu -> dodatnia liczba 31-bitowa.
int stableId(String s) {
  var h = 0x811C9DC5;
  for (final c in s.codeUnits) {
    h ^= c;
    h = (h * 0x01000193) & 0xFFFFFFFF;
  }
  return h & 0x7FFFFFFF;
}
