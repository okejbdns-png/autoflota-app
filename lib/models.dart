import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'util.dart';

// ---------------------------------------------------------------- stałe

const List<String> kDocKeys = ['oc', 'ac', 'inspection', 'udt'];
const Map<String, String> kDocLabels = {
  'oc': 'OC',
  'ac': 'AC',
  'inspection': 'Przegląd techniczny',
  'udt': 'UDT',
};
const Map<String, String> kDocLong = {
  'oc': 'Ubezpieczenie OC',
  'ac': 'Autocasco AC',
  'inspection': 'Przegląd techniczny',
  'udt': 'Dozór UDT',
};
const Map<String, String> kDocShort = {
  'oc': 'OC',
  'ac': 'AC',
  'inspection': 'PT',
  'udt': 'UDT',
};
const Map<String, String> kDocInfoLabels = {
  'oc': 'Ubezpieczyciel / nr polisy',
  'ac': 'Ubezpieczyciel / nr polisy',
  'inspection': 'Stacja kontroli / uwagi',
  'udt': 'Uwagi (np. nr decyzji)',
};

const String kCatLabor = 'Robocizna';
const String kCatInspection = 'Przegląd techniczny';
const String kCatUdt = 'UDT';
const List<String> kSpecialCategories = [kCatLabor, kCatInspection, kCatUdt];

const List<String> kDefaultCategories = [
  'Olej silnikowy',
  'Filtr oleju',
  'Filtr powietrza',
  'Filtr kabinowy (pyłkowy)',
  'Filtr paliwa',
  'Świece zapłonowe',
  'Świece żarowe',
  'Klocki hamulcowe przód',
  'Klocki hamulcowe tył',
  'Tarcze hamulcowe przód',
  'Tarcze hamulcowe tył',
  'Płyn hamulcowy',
  'Płyn chłodniczy',
  'Płyn do spryskiwaczy',
  'Akumulator',
  'Żarówki',
  'Wycieraczki',
  'Opony letnie',
  'Opony zimowe',
  'Opony całoroczne',
  'Amortyzatory',
  'Sprężyny zawieszenia',
  'Wahacze',
  'Łączniki stabilizatora',
  'Łożysko koła',
  'Rozrząd (zestaw)',
  'Pompa wody',
  'Pasek osprzętu',
  'Olej w skrzyni biegów',
  'Sprzęgło',
  'Rozrusznik',
  'Alternator',
  'Filtr DPF / katalizator',
  'AdBlue',
  'Uszczelka pod głowicą',
  'Termostat',
];

const List<String> kDefaultBrands = [
  'Bosch',
  'Castrol',
  'Mobil',
  'Shell',
  'Liqui Moly',
  'Motul',
  'TotalEnergies',
  'Elf',
  'Valvoline',
  'Orlen Oil',
  'Mann-Filter',
  'Mahle',
  'Knecht',
  'Filtron',
  'Hengst',
  'Fram',
  'Purflux',
  'Sofima',
  'ATE',
  'Brembo',
  'TRW',
  'Ferodo',
  'Textar',
  'Zimmermann',
  'Ridex',
  'NGK',
  'Denso',
  'Champion',
  'Varta',
  'Exide',
  'Banner',
  'Yuasa',
  'Continental',
  'Michelin',
  'Bridgestone',
  'Goodyear',
  'Pirelli',
  'Dunlop',
  'Sachs',
  'Monroe',
  'KYB',
  'Bilstein',
  'Lemförder',
  'Febi Bilstein',
  'SKF',
  'INA',
  'Gates',
  'Dayco',
  'ContiTech',
  'Valeo',
  'Hella',
  'Osram',
  'Philips',
  'Oryginał (OEM)',
];

// ---------------------------------------------------------------- dokumenty

class DocInfo {
  final String expiry; // yyyy-MM-dd
  final String info;
  const DocInfo({required this.expiry, this.info = ''});

  DateTime? get date => parseDate(expiry);

  Map<String, dynamic> toMap() => {'expiry': expiry, 'info': info};

  static DocInfo? fromMap(dynamic m) {
    if (m is! Map) return null;
    final e = m['expiry'];
    if (e is! String || e.isEmpty) return null;
    return DocInfo(expiry: e, info: (m['info'] ?? '').toString());
  }
}

// ---------------------------------------------------------------- interwały

class ServiceInterval {
  final String id;
  final String name;
  final int? km;
  final int? months;
  final int? lastKm;
  final String? lastDate;

  const ServiceInterval({
    required this.id,
    required this.name,
    this.km,
    this.months,
    this.lastKm,
    this.lastDate,
  });

  ServiceInterval copyWith({int? lastKm, String? lastDate}) => ServiceInterval(
        id: id,
        name: name,
        km: km,
        months: months,
        lastKm: lastKm ?? this.lastKm,
        lastDate: lastDate ?? this.lastDate,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'km': km,
        'months': months,
        'lastKm': lastKm,
        'lastDate': lastDate,
      };

  factory ServiceInterval.fromMap(Map<String, dynamic> m) => ServiceInterval(
        id: (m['id'] ?? '').toString(),
        name: (m['name'] ?? '').toString(),
        km: (m['km'] as num?)?.toInt(),
        months: (m['months'] as num?)?.toInt(),
        lastKm: (m['lastKm'] as num?)?.toInt(),
        lastDate: m['lastDate'] as String?,
      );
}

// ---------------------------------------------------------------- pojazd

class Vehicle {
  final String id;
  final String plate;
  final String brand;
  final String model;
  final String vin;
  final String note;
  final int? year;
  final int? odometer;
  final int? kmPerYear; // referencyjny roczny przebieg (wpisany ręcznie)
  final String? odometerDate; // data ostatniego odczytu przebiegu
  final Map<String, DocInfo> docs;
  final List<ServiceInterval> intervals;

  const Vehicle({
    required this.id,
    required this.plate,
    required this.brand,
    this.model = '',
    this.vin = '',
    this.note = '',
    this.year,
    this.odometer,
    this.kmPerYear,
    this.odometerDate,
    this.docs = const {},
    this.intervals = const [],
  });

  String get title => [brand, model].where((e) => e.isNotEmpty).join(' ');
  String get fullName => year != null ? '$title ($year)' : title;

  factory Vehicle.fromMap(String id, Map<String, dynamic> m) {
    final docs = <String, DocInfo>{};
    for (final k in kDocKeys) {
      final d = DocInfo.fromMap(m[k]);
      if (d != null) docs[k] = d;
    }
    final raw = m['intervals'];
    final ivs = <ServiceInterval>[];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) ivs.add(ServiceInterval.fromMap(Map<String, dynamic>.from(e)));
      }
    }
    return Vehicle(
      id: id,
      plate: (m['plate'] ?? '').toString(),
      brand: (m['brand'] ?? '').toString(),
      model: (m['model'] ?? '').toString(),
      vin: (m['vin'] ?? '').toString(),
      note: (m['note'] ?? '').toString(),
      year: (m['year'] as num?)?.toInt(),
      odometer: (m['odometer'] as num?)?.toInt(),
      kmPerYear: (m['kmPerYear'] as num?)?.toInt(),
      odometerDate: m['odometerDate'] as String?,
      docs: docs,
      intervals: ivs,
    );
  }

  /// Pola edytowane w formularzu (bez interwałów - te zapisujemy osobno).
  Map<String, dynamic> coreMap({required bool forUpdate}) {
    final m = <String, dynamic>{
      'plate': plate,
      'brand': brand,
      'model': model,
      'vin': vin,
      'note': note,
      'year': year,
      'odometer': odometer,
      'kmPerYear': kmPerYear,
      'odometerDate': odometerDate,
    };
    for (final k in kDocKeys) {
      final d = docs[k];
      if (d != null) {
        m[k] = d.toMap();
      } else if (forUpdate) {
        m[k] = FieldValue.delete();
      }
    }
    return m;
  }
}

// ---------------------------------------------------------------- części

class Part {
  final String id;
  final String vehicleId;
  final String category;
  final String brand;
  final String number;
  final String note;

  const Part({
    required this.id,
    required this.vehicleId,
    required this.category,
    this.brand = '',
    this.number = '',
    this.note = '',
  });

  /// "Marka Numer" - tak części są pokazywane na listach.
  String get label => [brand, number].where((e) => e.isNotEmpty).join(' · ');

  Map<String, dynamic> toMap() => {
        'vehicleId': vehicleId,
        'category': category,
        'brand': brand,
        'number': number,
        'note': note,
      };

  factory Part.fromMap(String id, Map<String, dynamic> m) => Part(
        id: id,
        vehicleId: (m['vehicleId'] ?? '').toString(),
        category: (m['category'] ?? '').toString(),
        brand: (m['brand'] ?? '').toString(),
        number: (m['number'] ?? '').toString(),
        note: (m['note'] ?? '').toString(),
      );
}

// ---------------------------------------------------------------- serwis

class ServiceItem {
  final String category;
  final String brand;
  final String number; // dla robocizny: opis
  final int qty;
  final double price; // cena jednostkowa
  final String? expiry; // nowy termin (przegląd / UDT)
  final bool updateVehicle; // czy zaktualizować termin w danych auta
  final bool saveToCatalog; // czy dopisać część do katalogu auta (nie zapisywane)

  const ServiceItem({
    required this.category,
    this.brand = '',
    this.number = '',
    this.qty = 1,
    this.price = 0,
    this.expiry,
    this.updateVehicle = true,
    this.saveToCatalog = false,
  });

  String get label => [brand, number].where((e) => e.isNotEmpty).join(' · ');
  double get total => qty * price;

  Map<String, dynamic> toMap() => {
        'category': category,
        'brand': brand,
        'number': number,
        'qty': qty,
        'price': price,
        'expiry': expiry,
        'updateVehicle': updateVehicle,
      };

  factory ServiceItem.fromMap(Map<String, dynamic> m) => ServiceItem(
        category: (m['category'] ?? '').toString(),
        brand: (m['brand'] ?? '').toString(),
        number: (m['number'] ?? '').toString(),
        qty: (m['qty'] as num?)?.toInt() ?? 1,
        price: (m['price'] as num?)?.toDouble() ?? 0,
        expiry: m['expiry'] as String?,
        updateVehicle: (m['updateVehicle'] as bool?) ?? true,
      );
}

class ServiceRecord {
  final String id;
  final String vehicleId;
  final String date; // yyyy-MM-dd
  final int? km;
  final String place;
  final String placeInfo;
  final String note;
  final List<ServiceItem> items;

  const ServiceRecord({
    required this.id,
    required this.vehicleId,
    required this.date,
    this.km,
    this.place = '',
    this.placeInfo = '',
    this.note = '',
    this.items = const [],
  });

  DateTime? get dateTime => parseDate(date);
  double get total => items.fold(0.0, (s, e) => s + e.total);

  Map<String, dynamic> toMap() => {
        'vehicleId': vehicleId,
        'date': date,
        'km': km,
        'place': place,
        'placeInfo': placeInfo,
        'note': note,
        'items': items.map((e) => e.toMap()).toList(),
        'total': total,
      };

  factory ServiceRecord.fromMap(String id, Map<String, dynamic> m) {
    final items = <ServiceItem>[];
    final raw = m['items'];
    if (raw is List) {
      for (final e in raw) {
        if (e is Map) items.add(ServiceItem.fromMap(Map<String, dynamic>.from(e)));
      }
    }
    return ServiceRecord(
      id: id,
      vehicleId: (m['vehicleId'] ?? '').toString(),
      date: (m['date'] ?? '').toString(),
      km: (m['km'] as num?)?.toInt(),
      place: (m['place'] ?? '').toString(),
      placeInfo: (m['placeInfo'] ?? '').toString(),
      note: (m['note'] ?? '').toString(),
      items: items,
    );
  }
}

// ---------------------------------------------------------------- paliwo

class FuelEntry {
  final String id;
  final String vehicleId;
  final String date; // yyyy-MM-dd
  final int? km;
  final double liters;
  final double total; // kwota łączna
  final bool full; // pełny bak
  final String station;

  const FuelEntry({
    required this.id,
    required this.vehicleId,
    required this.date,
    this.km,
    this.liters = 0,
    this.total = 0,
    this.full = true,
    this.station = '',
  });

  DateTime? get dateTime => parseDate(date);
  double get pricePerLiter => liters > 0 ? total / liters : 0;

  Map<String, dynamic> toMap() => {
        'vehicleId': vehicleId,
        'date': date,
        'km': km,
        'liters': liters,
        'total': total,
        'full': full,
        'station': station,
      };

  factory FuelEntry.fromMap(String id, Map<String, dynamic> m) => FuelEntry(
        id: id,
        vehicleId: (m['vehicleId'] ?? '').toString(),
        date: (m['date'] ?? '').toString(),
        km: (m['km'] as num?)?.toInt(),
        liters: (m['liters'] as num?)?.toDouble() ?? 0,
        total: (m['total'] as num?)?.toDouble() ?? 0,
        full: (m['full'] as bool?) ?? true,
        station: (m['station'] ?? '').toString(),
      );
}

// ---------------------------------------------------------------- powiadomienia

class ReminderSettings {
  final List<int> days; // ile dni przed terminem (0 = w dniu terminu)
  final int hour;
  final int minute;
  final bool overdueDaily; // codzienne przypominanie po terminie
  final bool alertsEnabled; // duży alert na ekranie
  final int alertFromDays; // od ilu dni przed terminem alert jest "duży"
  final int snoozeHour; // "Przypomnij później" -> o tej godzinie
  final int snoozeMinute;

  const ReminderSettings({
    this.days = const [30, 14, 7, 3, 1, 0],
    this.hour = 9,
    this.minute = 0,
    this.overdueDaily = true,
    this.alertsEnabled = true,
    this.alertFromDays = 7,
    this.snoozeHour = 18,
    this.snoozeMinute = 0,
  });

  ReminderSettings copyWith({
    List<int>? days,
    int? hour,
    int? minute,
    bool? overdueDaily,
    bool? alertsEnabled,
    int? alertFromDays,
    int? snoozeHour,
    int? snoozeMinute,
  }) =>
      ReminderSettings(
        days: days ?? this.days,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        overdueDaily: overdueDaily ?? this.overdueDaily,
        alertsEnabled: alertsEnabled ?? this.alertsEnabled,
        alertFromDays: alertFromDays ?? this.alertFromDays,
        snoozeHour: snoozeHour ?? this.snoozeHour,
        snoozeMinute: snoozeMinute ?? this.snoozeMinute,
      );

  static ReminderSettings fromPrefs(SharedPreferences p) {
    final raw = p.getStringList('rem_days');
    final days = raw?.map((e) => int.tryParse(e)).whereType<int>().toList();
    return ReminderSettings(
      days: days ?? const [30, 14, 7, 3, 1, 0],
      hour: p.getInt('rem_hour') ?? 9,
      minute: p.getInt('rem_min') ?? 0,
      overdueDaily: p.getBool('rem_overdue') ?? true,
      alertsEnabled: p.getBool('alert_on') ?? true,
      alertFromDays: p.getInt('alert_from') ?? 7,
      snoozeHour: p.getInt('snooze_hour') ?? 18,
      snoozeMinute: p.getInt('snooze_min') ?? 0,
    );
  }

  Future<void> save(SharedPreferences p) async {
    await p.setStringList('rem_days', days.map((e) => e.toString()).toList());
    await p.setInt('rem_hour', hour);
    await p.setInt('rem_min', minute);
    await p.setBool('rem_overdue', overdueDaily);
    await p.setBool('alert_on', alertsEnabled);
    await p.setInt('alert_from', alertFromDays);
    await p.setInt('snooze_hour', snoozeHour);
    await p.setInt('snooze_min', snoozeMinute);
  }
}
