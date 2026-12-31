import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'deadlines.dart';
import 'firebase_setup.dart';
import 'fuel_logic.dart';
import 'models.dart';
import 'notifications.dart';
import 'util.dart';

const List<Color> kSeedColors = [
  Color(0xFF1F5FFF), // niebieski (domyślny)
  Color(0xFF0E9AA7),
  Color(0xFF1FA971),
  Color(0xFFE5484D),
  Color(0xFFF08A24),
  Color(0xFF8B5CF6),
];
const List<String> kSeedNames = [
  'Niebieski',
  'Morski',
  'Zielony',
  'Czerwony',
  'Pomarańczowy',
  'Fioletowy',
];

/// Zakładka wybrana w dolnym menu (współdzielona, by ostrzeżenia mogły
/// przenosić użytkownika do widoku odnawiania).
final ValueNotifier<int> shellTab = ValueNotifier<int>(0);

class AppState extends ChangeNotifier {
  SharedPreferences? _prefs;

  List<Vehicle> vehicles = [];
  List<Part> parts = [];
  List<ServiceRecord> services = [];
  List<FuelEntry> fuel = [];
  List<String> customCategories = [];
  List<String> customBrands = [];

  bool loaded = false;
  bool fromCache = false;
  String? syncError;
  final Map<String, bool> _pending = {};
  bool get hasPending => _pending.values.any((e) => e);

  ThemeMode themeMode = ThemeMode.system;
  int seedIndex = 0;
  ReminderSettings reminder = const ReminderSettings();
  int scheduledCount = 0;

  final List<StreamSubscription<dynamic>> _subs = [];
  Timer? _debounce;

  // ------------------------------------------------------------ start

  Future<void> init() async {
    final p = await SharedPreferences.getInstance();
    _prefs = p;
    themeMode = ThemeMode.values[(p.getInt('theme') ?? 2).clamp(0, 2).toInt()];
    seedIndex = (p.getInt('seed') ?? 0).clamp(0, kSeedColors.length - 1).toInt();
    reminder = ReminderSettings.fromPrefs(p);
    kmResolver = (v) => estimate(v).kmNow;

    final k = p.getString('family_key');
    if (k != null && validFamilyKey(k)) {
      familyKey = k;
      _listen();
    }
  }

  bool get connected => familyKey != null;

  /// Bieżący (szacowany) przebieg pojazdu na podstawie historii.
  KmEstimate estimate(Vehicle v) =>
      estimateKm(v, servicesOf(v.id), fuelOf(v.id));

  Future<void> _stopListening() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    _debounce?.cancel();
  }

  void _resetData() {
    vehicles = [];
    parts = [];
    services = [];
    fuel = [];
    customCategories = [];
    customBrands = [];
    loaded = false;
    fromCache = false;
    syncError = null;
    scheduledCount = 0;
    _pending.clear();
  }

  /// Łączy telefon z rodziną. Klucz jest najpierw sprawdzany w chmurze
  /// (reguły bazy muszą go znać) i dopiero potem zapisywany na telefonie.
  /// Zwraca komunikat błędu albo null, gdy się udało.
  Future<String?> connect(String raw) async {
    final k = raw.trim();
    if (!validFamilyKey(k)) {
      return 'Klucz ma 16–100 znaków: litery bez polskich znaków, cyfry, - lub _.';
    }
    final old = familyKey;
    familyKey = k;
    try {
      await familyCol('meta')
          .doc('lists')
          .get()
          .timeout(const Duration(seconds: 20));
    } on FirebaseException catch (e) {
      familyKey = old;
      if (e.code == 'permission-denied') {
        return 'Baza odmówiła dostępu — klucz jest nieprawidłowy albo nie '
            'został dodany do reguł Firebase.';
      }
      return 'Nie udało się połączyć (${e.code}). Sprawdź internet i spróbuj ponownie.';
    } catch (e) {
      familyKey = old;
      return 'Nie udało się połączyć. Sprawdź internet i spróbuj ponownie.';
    }
    await _stopListening();
    await _prefs?.setString('family_key', k);
    await _prefs?.remove('plan_sig');
    _resetData();
    _listen();
    notifyListeners();
    return null;
  }

  /// Odłącza telefon od rodziny (dane w chmurze zostają nietknięte).
  Future<void> disconnect() async {
    await _stopListening();
    await _prefs?.remove('family_key');
    await _prefs?.remove('plan_sig');
    familyKey = null;
    _resetData();
    try {
      await Notifier.plugin.cancelAll();
    } catch (_) {}
    notifyListeners();
  }

  static const List<String> _collections = [
    'vehicles',
    'parts',
    'services',
    'fuel',
    'meta',
  ];

  /// Pełna kopia zapasowa danych rodziny jako tekst JSON.
  Future<String> exportBackup() async {
    final out = <String, dynamic>{
      'app': 'AutoFlota',
      'format': 1,
      'exportedAt': DateTime.now().toIso8601String(),
    };
    for (final c in _collections) {
      final snap = await familyCol(c).get();
      out[c] = {for (final d in snap.docs) d.id: d.data()};
    }
    return jsonEncode(out, toEncodable: (o) => o.toString());
  }

  /// Wczytuje kopię zapasową (dopisuje / nadpisuje wpisy o tych samych id).
  Future<int> restoreBackup(String text) async {
    final decoded = jsonDecode(text);
    if (decoded is! Map || decoded['app'] != 'AutoFlota') {
      throw 'To nie jest kopia zapasowa AutoFlota.';
    }
    var n = 0;
    var inBatch = 0;
    var batch = FirebaseFirestore.instance.batch();
    for (final c in _collections) {
      final m = decoded[c];
      if (m is! Map) continue;
      for (final e in m.entries) {
        final id = e.key.toString();
        final data = e.value;
        if (data is! Map || id.contains('/') || id.isEmpty) continue;
        batch.set(familyCol(c).doc(id), Map<String, dynamic>.from(data));
        n++;
        inBatch++;
        if (inBatch >= 400) {
          await batch.commit().timeout(const Duration(seconds: 60));
          batch = FirebaseFirestore.instance.batch();
          inBatch = 0;
        }
      }
    }
    if (inBatch > 0) {
      await batch.commit().timeout(const Duration(seconds: 60));
    }
    return n;
  }

  /// Przenosi dane pod NOWY klucz rodziny i przełącza na niego ten telefon
  /// (np. po zgubieniu telefonu). Nowy klucz musi być wcześniej dodany do reguł.
  Future<String?> rotateKey(String raw) async {
    final nk = raw.trim();
    if (!validFamilyKey(nk)) {
      return 'Nowy klucz ma 16–100 znaków: litery bez polskich znaków, cyfry, - lub _.';
    }
    final old = familyKey;
    try {
      final json = await exportBackup();
      familyKey = nk;
      await restoreBackup(json);
    } catch (e) {
      familyKey = old;
      return 'Nie udało się przenieść danych: $e\n'
          'Sprawdź, czy nowy klucz jest dodany w regułach Firebase.';
    }
    await _stopListening();
    await _prefs?.setString('family_key', nk);
    await _prefs?.remove('plan_sig');
    _resetData();
    _listen();
    notifyListeners();
    return null;
  }

  void _listen() {
    _subs.add(familyCol('vehicles')
        .snapshots(includeMetadataChanges: true)
        .listen((s) {
      try {
        vehicles = s.docs.map((d) => Vehicle.fromMap(d.id, d.data())).toList()
          ..sort((a, b) => a.plate.compareTo(b.plate));
      } catch (e) {
        debugPrint('Błąd odczytu pojazdów: $e');
      }
      _pending['vehicles'] = s.metadata.hasPendingWrites;
      fromCache = s.metadata.isFromCache;
      loaded = true;
      syncError = null;
      _changed();
    }, onError: _onError));

    _subs.add(familyCol('parts')
        .snapshots(includeMetadataChanges: true)
        .listen((s) {
      try {
        parts = s.docs.map((d) => Part.fromMap(d.id, d.data())).toList();
      } catch (e) {
        debugPrint('Błąd odczytu części: $e');
      }
      _pending['parts'] = s.metadata.hasPendingWrites;
      notifyListeners();
    }, onError: _onError));

    _subs.add(familyCol('services')
        .snapshots(includeMetadataChanges: true)
        .listen((s) {
      try {
        services =
            s.docs.map((d) => ServiceRecord.fromMap(d.id, d.data())).toList()
              ..sort((a, b) => b.date.compareTo(a.date));
      } catch (e) {
        debugPrint('Błąd odczytu serwisów: $e');
      }
      _pending['services'] = s.metadata.hasPendingWrites;
      notifyListeners();
    }, onError: _onError));

    _subs.add(familyCol('fuel')
        .snapshots(includeMetadataChanges: true)
        .listen((s) {
      try {
        fuel = s.docs.map((d) => FuelEntry.fromMap(d.id, d.data())).toList()
          ..sort((a, b) => b.date.compareTo(a.date));
      } catch (e) {
        debugPrint('Błąd odczytu tankowań: $e');
      }
      _pending['fuel'] = s.metadata.hasPendingWrites;
      notifyListeners();
    }, onError: _onError));

    _subs.add(familyCol('meta').doc('lists').snapshots().listen((s) {
      final m = s.data() ?? <String, dynamic>{};
      customCategories = ((m['categories'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList();
      customBrands = ((m['brands'] as List?) ?? const [])
          .map((e) => e.toString())
          .toList();
      notifyListeners();
    }, onError: _onError));
  }

  void _onError(Object e) {
    syncError = e.toString();
    notifyListeners();
  }

  void _changed() {
    notifyListeners();
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 3), refreshNotifications);
  }

  Future<void> refreshNotifications({bool force = false}) async {
    if (!loaded) return;
    try {
      scheduledCount = await Notifier.reschedule(vehicles, reminder, force: force);
      notifyListeners();
    } catch (e) {
      debugPrint('Planowanie powiadomień: $e');
    }
  }

  // ------------------------------------------------------------ ustawienia

  void setTheme(ThemeMode m) {
    themeMode = m;
    _prefs?.setInt('theme', m.index);
    notifyListeners();
  }

  void setSeed(int i) {
    seedIndex = i;
    _prefs?.setInt('seed', i);
    notifyListeners();
  }

  void setReminder(ReminderSettings r) {
    reminder = r;
    final p = _prefs;
    if (p != null) r.save(p);
    _changed();
  }

  // ------------------------------------------------------------ listy wyboru

  List<String> get categories {
    final all = <String>[...kDefaultCategories];
    for (final c in customCategories) {
      if (!all.any((e) => e.toLowerCase() == c.toLowerCase())) all.add(c);
    }
    return all;
  }

  List<String> get brands {
    final all = <String>[...kDefaultBrands];
    for (final c in customBrands) {
      if (!all.any((e) => e.toLowerCase() == c.toLowerCase())) all.add(c);
    }
    all.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return all;
  }

  void ensureCategory(String name) {
    final n = name.trim();
    if (n.isEmpty || kSpecialCategories.contains(n)) return;
    if (categories.any((e) => e.toLowerCase() == n.toLowerCase())) return;
    customCategories = [...customCategories, n];
    notifyListeners();
    _w(familyCol('meta').doc('lists').set({
      'categories': FieldValue.arrayUnion([n])
    }, SetOptions(merge: true)));
  }

  void ensureBrand(String name) {
    final n = name.trim();
    if (n.isEmpty) return;
    if (brands.any((e) => e.toLowerCase() == n.toLowerCase())) return;
    customBrands = [...customBrands, n];
    notifyListeners();
    _w(familyCol('meta').doc('lists').set({
      'brands': FieldValue.arrayUnion([n])
    }, SetOptions(merge: true)));
  }

  // ------------------------------------------------------------ dostęp

  Vehicle? vehicleById(String? id) {
    if (id == null) return null;
    for (final v in vehicles) {
      if (v.id == id) return v;
    }
    return null;
  }

  ServiceRecord? serviceById(String? id) {
    if (id == null) return null;
    for (final s in services) {
      if (s.id == id) return s;
    }
    return null;
  }

  List<Part> partsOf(String vehicleId) =>
      parts.where((p) => p.vehicleId == vehicleId).toList();

  List<FuelEntry> fuelOf(String vehicleId) =>
      fuel.where((f) => f.vehicleId == vehicleId).toList();

  List<ServiceRecord> servicesOf(String vehicleId) =>
      services.where((s) => s.vehicleId == vehicleId).toList();

  String newId(String collection) => familyCol(collection).doc().id;

  // ------------------------------------------------------------ zapis
  // Zapisy NIE są oczekiwane (await) - Firestore zapisuje od razu lokalnie
  // i wysyła do chmury, gdy tylko jest internet. Dzięki temu aplikacja
  // działa też offline.

  void _w(Future<void> f) {
    f.catchError((Object e) {
      syncError = e.toString();
      notifyListeners();
    });
  }

  void addVehicle(Vehicle v) =>
      _w(familyCol('vehicles').doc(v.id).set(v.coreMap(forUpdate: false)));

  void updateVehicleFields(String id, Map<String, dynamic> fields) =>
      _w(familyCol('vehicles').doc(id).update(fields));

  void setIntervals(String vehicleId, List<ServiceInterval> list) =>
      updateVehicleFields(
          vehicleId, {'intervals': list.map((e) => e.toMap()).toList()});

  void deleteVehicle(String id) {
    final b = FirebaseFirestore.instance.batch();
    b.delete(familyCol('vehicles').doc(id));
    for (final p in parts.where((p) => p.vehicleId == id)) {
      b.delete(familyCol('parts').doc(p.id));
    }
    for (final s in services.where((s) => s.vehicleId == id)) {
      b.delete(familyCol('services').doc(s.id));
    }
    for (final f in fuel.where((f) => f.vehicleId == id)) {
      b.delete(familyCol('fuel').doc(f.id));
    }
    _w(b.commit());
  }

  void savePart(Part p) => _w(familyCol('parts').doc(p.id).set(p.toMap()));

  void deletePart(String id) => _w(familyCol('parts').doc(id).delete());

  void saveService(ServiceRecord s) =>
      _w(familyCol('services').doc(s.id).set(s.toMap()));

  void deleteService(String id) => _w(familyCol('services').doc(id).delete());

  void saveFuel(FuelEntry f) => _w(familyCol('fuel').doc(f.id).set(f.toMap()));

  void deleteFuel(String id) => _w(familyCol('fuel').doc(id).delete());

  /// Skutki zapisania serwisu: nowy przebieg, nowe terminy PT/UDT,
  /// aktualizacja interwałów oraz dopisanie nowych części do katalogu auta.
  void applyServiceEffects(Vehicle v, ServiceRecord s) {
    final upd = <String, dynamic>{};

    if (s.km != null && (v.odometer == null || s.km! > v.odometer!)) {
      upd['odometer'] = s.km;
      upd['odometerDate'] = s.date;
    }

    for (final it in s.items) {
      String? key;
      if (it.category == kCatInspection) key = 'inspection';
      if (it.category == kCatUdt) key = 'udt';
      if (key == null || !it.updateVehicle || it.expiry == null) continue;
      final nw = parseDate(it.expiry);
      final cur = v.docs[key]?.date;
      if (nw != null && (cur == null || nw.isAfter(cur))) {
        upd[key] =
            DocInfo(expiry: it.expiry!, info: v.docs[key]?.info ?? '').toMap();
      }
    }

    // interwały o nazwie równej kategorii wykonanej pozycji
    final sd = parseDate(s.date);
    var changed = false;
    final ivs = <ServiceInterval>[];
    for (final iv in v.intervals) {
      final hit = s.items
          .any((it) => it.category.toLowerCase() == iv.name.toLowerCase());
      if (hit && sd != null) {
        final last = parseDate(iv.lastDate);
        if (last == null || !sd.isBefore(last)) {
          ivs.add(ServiceInterval(
            id: iv.id,
            name: iv.name,
            km: iv.km,
            months: iv.months,
            lastKm: s.km ?? iv.lastKm,
            lastDate: s.date,
          ));
          changed = true;
          continue;
        }
      }
      ivs.add(iv);
    }
    if (changed) upd['intervals'] = ivs.map((e) => e.toMap()).toList();

    // nowe części -> katalog auta
    final existing = partsOf(v.id);
    for (final it in s.items) {
      if (!it.saveToCatalog) continue;
      if (kSpecialCategories.contains(it.category)) continue;
      if (it.brand.isEmpty && it.number.isEmpty) continue;
      final dup = existing.any((p) =>
          p.category.toLowerCase() == it.category.toLowerCase() &&
          p.brand.toLowerCase() == it.brand.toLowerCase() &&
          p.number.toLowerCase() == it.number.toLowerCase());
      if (!dup) {
        savePart(Part(
          id: newId('parts'),
          vehicleId: v.id,
          category: it.category,
          brand: it.brand,
          number: it.number,
        ));
      }
      ensureCategory(it.category);
      ensureBrand(it.brand);
    }

    if (upd.isNotEmpty) updateVehicleFields(v.id, upd);
  }

  // ------------------------------------------------------------ statystyki

  double costThisYear() {
    final y = DateTime.now().year;
    return services
        .where((s) => s.dateTime?.year == y)
        .fold(0.0, (sum, s) => sum + s.total);
  }

  double fuelCostThisYear() {
    final y = DateTime.now().year;
    return fuel
        .where((f) => f.dateTime?.year == y)
        .fold(0.0, (sum, f) => sum + f.total);
  }

  int servicesThisYear() {
    final y = DateTime.now().year;
    return services.where((s) => s.dateTime?.year == y).length;
  }
}

final AppState app = AppState();
