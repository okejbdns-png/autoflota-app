import 'models.dart';
import 'util.dart';

class FuelStats {
  final double? avg; // średnie spalanie l/100 km
  final double? last; // ostatnie spalanie
  final Map<String, double> perEntry; // spalanie dla pełnych baków
  final double totalLiters;
  final double totalCost;
  final int? distance;
  const FuelStats({
    this.avg,
    this.last,
    this.perEntry = const {},
    this.totalLiters = 0,
    this.totalCost = 0,
    this.distance,
  });
}

/// Metoda "od pełnego do pełnego baku".
FuelStats computeFuel(List<FuelEntry> list) {
  final withKm = list.where((e) => e.km != null).toList()
    ..sort((a, b) {
      final c = a.km!.compareTo(b.km!);
      return c != 0 ? c : a.date.compareTo(b.date);
    });
  final per = <String, double>{};
  int? baseKm;
  var since = 0.0;
  var sumL = 0.0;
  var sumD = 0;
  double? last;
  for (final e in withKm) {
    if (baseKm == null) {
      if (e.full) {
        baseKm = e.km;
        since = 0;
      }
      continue;
    }
    since += e.liters;
    if (e.full) {
      final dist = e.km! - baseKm;
      if (dist > 0) {
        final c = since / dist * 100;
        per[e.id] = c;
        last = c;
        sumL += since;
        sumD += dist;
      }
      baseKm = e.km;
      since = 0;
    }
  }
  return FuelStats(
    avg: sumD > 0 ? sumL / sumD * 100 : null,
    last: last,
    perEntry: per,
    totalLiters: list.fold(0.0, (s, e) => s + e.liters),
    totalCost: list.fold(0.0, (s, e) => s + e.total),
    distance: sumD > 0 ? sumD : null,
  );
}

/// Łączny koszt (serwisy + paliwo) na przejechany kilometr.
double? costPerKm(Vehicle v, List<ServiceRecord> services, List<FuelEntry> fuel) {
  final kms = <int>[
    ...services.where((s) => s.km != null).map((s) => s.km!),
    ...fuel.where((f) => f.km != null).map((f) => f.km!),
  ];
  if (kms.length < 2) return null;
  kms.sort();
  final dist = kms.last - kms.first;
  if (dist < 100) return null;
  final cost = services.fold(0.0, (s, e) => s + e.total) +
      fuel.fold(0.0, (s, e) => s + e.total);
  if (cost <= 0) return null;
  return cost / dist;
}

// ---------------------------------------------------------------- przebieg

class KmEstimate {
  final int? kmNow; // bieżący przebieg (szacowany albo ostatni odczyt)
  final bool estimated; // true = szacunek, false = rzeczywisty odczyt
  final int? perYear; // średni roczny przebieg użyty do szacunku
  final String source; // skąd wzięto roczny przebieg
  final int? lastKm; // ostatni rzeczywisty odczyt
  final DateTime? lastDate;
  const KmEstimate({
    this.kmNow,
    this.estimated = false,
    this.perYear,
    this.source = '',
    this.lastKm,
    this.lastDate,
  });
}

/// Pseudo-automatyczny przebieg: ostatni odczyt + średni roczny przebieg
/// proporcjonalnie do czasu, który upłynął od odczytu.
/// Roczny przebieg: 1) wpisany ręcznie, 2) wyliczony z historii odczytów
/// (serwisy, tankowania), 3) z rocznika auta (przebieg / wiek, zaokr. do 500).
KmEstimate estimateKm(Vehicle v, List<ServiceRecord> sv, List<FuelEntry> fu) {
  final now = today();
  final base = v.odometer;
  final baseDate = parseDate(v.odometerDate);

  final pts = <MapEntry<DateTime, int>>[];
  for (final s in sv) {
    final d = s.dateTime;
    if (s.km != null && d != null) pts.add(MapEntry(d, s.km!));
  }
  for (final f in fu) {
    final d = f.dateTime;
    if (f.km != null && d != null) pts.add(MapEntry(d, f.km!));
  }
  if (base != null && baseDate != null) pts.add(MapEntry(baseDate, base));
  pts.sort((a, b) => a.key.compareTo(b.key));

  int? perYear;
  var source = '';
  if (v.kmPerYear != null && v.kmPerYear! > 0) {
    perYear = v.kmPerYear;
    source = 'wpisany ręcznie';
  } else {
    if (pts.length >= 2) {
      final first = pts.first;
      final last = pts.last;
      final days = daysBetween(first.key, last.key);
      final dk = last.value - first.value;
      if (days >= 90 && dk > 0) {
        perYear = (dk / days * 365.25).round();
        source = 'z historii odczytów, serwisów i tankowań';
      }
    }
    if (perYear == null && base != null && v.year != null) {
      final age = now.year - v.year!;
      final years = age < 1 ? 1 : age;
      final r = ((base / years) / 500).round() * 500;
      if (r > 0) {
        perYear = r;
        source = 'z rocznika auta (średnia z całego okresu)';
      }
    }
  }

  var kmNow = base;
  var est = false;
  if (base != null && perYear != null && baseDate != null) {
    final days = daysBetween(baseDate, now);
    if (days > 0) {
      kmNow = base + (perYear * days / 365.25).round();
      est = true;
    }
  }
  return KmEstimate(
    kmNow: kmNow,
    estimated: est,
    perYear: perYear,
    source: source,
    lastKm: base,
    lastDate: baseDate,
  );
}
