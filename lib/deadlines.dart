import 'models.dart';
import 'util.dart';

/// Podmieniane przez AppState: bieżący przebieg z uwzględnieniem szacunku
/// (ostatni odczyt + średni roczny przebieg × upływający czas).
int? Function(Vehicle v) kmResolver = (v) => v.odometer;

int? currentKm(Vehicle v) => kmResolver(v);

enum Severity { ok, soon, urgent, overdue }

Severity sevForDays(int d) {
  if (d < 0) return Severity.overdue;
  if (d <= 7) return Severity.urgent;
  if (d <= 30) return Severity.soon;
  return Severity.ok;
}

Severity sevForKm(int k) {
  if (k < 0) return Severity.overdue;
  if (k <= 500) return Severity.urgent;
  if (k <= 2000) return Severity.soon;
  return Severity.ok;
}

Severity worstOf(Severity a, Severity b) => a.index >= b.index ? a : b;

class Deadline {
  final Vehicle vehicle;
  final String kind; // 'doc' | 'interval'
  final String key; // klucz dokumentu lub id interwału
  final String title;
  final DateTime? date;
  final int? daysLeft;
  final int? kmLeft;
  final Severity sev;
  final String detail;

  const Deadline({
    required this.vehicle,
    required this.kind,
    required this.key,
    required this.title,
    required this.date,
    required this.daysLeft,
    required this.kmLeft,
    required this.sev,
    required this.detail,
  });

  String get whenText {
    final parts = <String>[];
    if (daysLeft != null) parts.add(daysPhrase(daysLeft!));
    if (kmLeft != null) {
      parts.add(kmLeft! >= 0
          ? 'za ${fmtKm(kmLeft!)}'
          : '${fmtKm(-kmLeft!)} ponad limit');
    }
    return parts.join(' · ');
  }
}

Deadline? docDeadline(Vehicle v, String key) {
  final d = v.docs[key];
  final date = d?.date;
  if (d == null || date == null) return null;
  final left = daysBetween(today(), date);
  final info = d.info.isEmpty ? '' : ' · ${d.info}';
  return Deadline(
    vehicle: v,
    kind: 'doc',
    key: key,
    title: kDocLabels[key] ?? key,
    date: date,
    daysLeft: left,
    kmLeft: null,
    sev: sevForDays(left),
    detail: 'Ważne do ${fmtDate(date)}$info',
  );
}

Deadline? intervalDeadline(Vehicle v, ServiceInterval iv) {
  DateTime? due;
  int? daysLeft;
  int? kmLeft;
  if (iv.months != null && iv.lastDate != null) {
    final ld = parseDate(iv.lastDate);
    if (ld != null) {
      due = addMonths(ld, iv.months!);
      daysLeft = daysBetween(today(), due);
    }
  }
  final nowKm = currentKm(v);
  if (iv.km != null && iv.lastKm != null && nowKm != null) {
    kmLeft = iv.lastKm! + iv.km! - nowKm;
  }
  if (due == null && kmLeft == null) return null;

  var sev = Severity.ok;
  if (daysLeft != null) sev = worstOf(sev, sevForDays(daysLeft));
  if (kmLeft != null) sev = worstOf(sev, sevForKm(kmLeft));

  final parts = <String>[];
  if (due != null) parts.add('termin ${fmtDate(due)}');
  if (kmLeft != null) {
    parts.add('przy ${fmtKm(iv.lastKm! + iv.km!)}');
  }
  return Deadline(
    vehicle: v,
    kind: 'interval',
    key: iv.id,
    title: iv.name,
    date: due,
    daysLeft: daysLeft,
    kmLeft: kmLeft,
    sev: sev,
    detail: 'Następny serwis: ${parts.join(', ')}',
  );
}

/// Wszystkie terminy wszystkich aut, od najpilniejszych.
List<Deadline> computeDeadlines(List<Vehicle> vehicles) {
  final out = <Deadline>[];
  for (final v in vehicles) {
    for (final k in kDocKeys) {
      final d = docDeadline(v, k);
      if (d != null) out.add(d);
    }
    for (final iv in v.intervals) {
      final d = intervalDeadline(v, iv);
      if (d != null) out.add(d);
    }
  }
  out.sort((a, b) {
    final s = b.sev.index.compareTo(a.sev.index);
    if (s != 0) return s;
    return (a.daysLeft ?? 100000).compareTo(b.daysLeft ?? 100000);
  });
  return out;
}
