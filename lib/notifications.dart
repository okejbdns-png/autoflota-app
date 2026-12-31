import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:workmanager/workmanager.dart';

import 'alerts.dart';
import 'firebase_setup.dart';
import 'models.dart';
import 'util.dart';

/// Pojedyncze zaplanowane powiadomienie.
class PlannedNotif {
  final int id;
  final tz.TZDateTime when;
  final String title;
  final String body;
  final bool alert; // duży alert (powiadomienie pełnoekranowe + przyciski)
  const PlannedNotif(this.id, this.when, this.title, this.body,
      [this.alert = false]);
}

const int _testId = 999999999;
const int _snoozeId = 999999998;
const int _maxScheduled = 450; // Android pozwala na ok. 500 alarmów na aplikację
const int _horizonDays = 120;

/// Buduje listę powiadomień na najbliższe miesiące na podstawie terminów.
List<PlannedNotif> buildPlan(List<Vehicle> vehicles, ReminderSettings s) {
  final now = tz.TZDateTime.now(tz.local);
  final horizon = now.add(const Duration(days: _horizonDays));
  final out = <PlannedNotif>[];
  final offsets = s.days.toSet().toList()..sort();

  void add(Vehicle v, String key, String title, DateTime due) {
    final name = v.title.isEmpty ? v.plate : v.title;
    final dueTxt = fmtDate(due);

    for (final off in offsets) {
      final day = DateTime(due.year, due.month, due.day - off);
      final when =
          tz.TZDateTime(tz.local, day.year, day.month, day.day, s.hour, s.minute);
      if (when.isBefore(now) || when.isAfter(horizon)) continue;
      final String phrase;
      if (off == 0) {
        phrase = 'termin upływa DZISIAJ';
      } else if (off == 1) {
        phrase = 'termin upływa jutro';
      } else {
        phrase = 'termin upływa za $off dni';
      }
      out.add(PlannedNotif(
        stableId('${v.id}|$key|$off'),
        when,
        '${v.plate} · $title',
        '$name — $phrase ($dueTxt)',
        s.alertsEnabled && off <= s.alertFromDays,
      ));
    }

    if (s.overdueDaily) {
      for (var k = 1; k <= 14; k++) {
        final day = DateTime(due.year, due.month, due.day + k);
        final when = tz.TZDateTime(
            tz.local, day.year, day.month, day.day, s.hour, s.minute);
        if (when.isBefore(now) || when.isAfter(horizon)) continue;
        final phrase =
            k == 1 ? 'termin minął wczoraj' : 'termin minął $k dni temu';
        out.add(PlannedNotif(
          stableId('${v.id}|$key|-$k'),
          when,
          '⚠ ${v.plate} · $title',
          '$name — $phrase ($dueTxt). Odnów w aplikacji!',
          s.alertsEnabled,
        ));
      }
    }
  }

  for (final v in vehicles) {
    for (final e in v.docs.entries) {
      final dt = e.value.date;
      if (dt != null) add(v, e.key, kDocLabels[e.key] ?? e.key, dt);
    }
    for (final iv in v.intervals) {
      if (iv.months != null && iv.lastDate != null) {
        final ld = parseDate(iv.lastDate);
        if (ld != null) add(v, 'iv_${iv.id}', iv.name, addMonths(ld, iv.months!));
      }
    }
  }

  out.sort((a, b) => a.when.compareTo(b.when));
  if (out.length > _maxScheduled) return out.sublist(0, _maxScheduled);
  return out;
}

class Notifier {
  static final FlutterLocalNotificationsPlugin plugin =
      FlutterLocalNotificationsPlugin();
  static bool _inited = false;

  static Future<void> init() async {
    if (_inited) return;
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Europe/Warsaw'));
    await plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
      ),
      onDidReceiveNotificationResponse: _onResponse,
      onDidReceiveBackgroundNotificationResponse: notificationBackground,
    );
    _inited = true;
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android => plugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  static Future<bool> requestPermissions() async {
    final ok = await _android?.requestNotificationsPermission();
    return ok ?? false;
  }

  static Future<bool> canExact() async =>
      (await _android?.canScheduleExactNotifications()) ?? false;

  static Future<void> requestExact() async {
    await _android?.requestExactAlarmsPermission();
  }

  static NotificationDetails _details(String body, {bool alert = false}) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          alert ? 'alerty' : 'terminy',
          alert ? 'Pilne alerty (duży ekran)' : 'Terminy i przypomnienia',
          channelDescription: alert
              ? 'Duże alerty o pilnych terminach, także na ekranie blokady'
              : 'Przypomnienia o OC, AC, przeglądach, UDT i serwisach',
          importance: alert ? Importance.max : Importance.high,
          priority: Priority.high,
          icon: 'ic_notification',
          category: AndroidNotificationCategory.reminder,
          fullScreenIntent: alert,
          actions: alert
              ? const <AndroidNotificationAction>[
                  AndroidNotificationAction('ok', 'OK'),
                  AndroidNotificationAction('snooze', 'Przypomnij później'),
                ]
              : null,
          styleInformation: BigTextStyleInformation(body),
        ),
      );

  static Future<AndroidScheduleMode> _mode() async => await canExact()
      ? AndroidScheduleMode.exactAllowWhileIdle
      : AndroidScheduleMode.inexactAllowWhileIdle;

  static Future<int> pendingCount() async {
    await init();
    final p = await plugin.pendingNotificationRequests();
    return p.where((e) => e.id != _testId && e.id != _snoozeId).length;
  }

  /// Testowe powiadomienie po 10 sekundach (sprawdza cały mechanizm alarmów).
  static Future<void> testIn10s() async {
    await init();
    const body =
        'Powiadomienia działają. Terminy będą przychodzić nawet przy zamkniętej aplikacji.';
    await plugin.zonedSchedule(
      _testId,
      'AutoFlota — test',
      body,
      tz.TZDateTime.now(tz.local).add(const Duration(seconds: 10)),
      _details(body),
      androidScheduleMode: await _mode(),
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  /// Testowy duży alert po 10 sekundach (zablokuj ekran i poczekaj).
  static Future<void> testAlertIn10s() async {
    await init();
    const body = 'To jest test dużego alertu. Na ekranie blokady powinien '
        'pojawić się pełnoekranowy komunikat.';
    await plugin.zonedSchedule(
      _testId,
      '⚠ AutoFlota — test alertu',
      body,
      tz.TZDateTime.now(tz.local).add(const Duration(seconds: 10)),
      _details(body, alert: true),
      androidScheduleMode: await _mode(),
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: AlertCenter.alertPayload(),
    );
  }

  /// Ponowny alert tego samego dnia ("Przypomnij później").
  static Future<void> scheduleSnooze(DateTime when) async {
    await init();
    const body = 'Masz pilne terminy do sprawdzenia w AutoFlota.';
    await plugin.zonedSchedule(
      _snoozeId,
      '⏰ AutoFlota — przypomnienie',
      body,
      tz.TZDateTime.from(when, tz.local),
      _details(body, alert: true),
      androidScheduleMode: await _mode(),
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: AlertCenter.alertPayload(),
    );
  }

  static String _signature(List<PlannedNotif> plan) {
    final b = StringBuffer();
    for (final n in plan) {
      b.write('${n.id}|${n.when.millisecondsSinceEpoch}|${n.title}|${n.body}|${n.alert};');
    }
    return stableId(b.toString()).toString();
  }

  /// Dopasowuje alarmy systemowe do aktualnych danych. Zwraca liczbę alarmów.
  static Future<int> reschedule(
    List<Vehicle> vehicles,
    ReminderSettings s, {
    bool force = false,
  }) async {
    await init();
    final plan = buildPlan(vehicles, s);
    final planIds = plan.map((e) => e.id).toSet();
    final pending = await plugin.pendingNotificationRequests();
    final pendingIds = pending.map((e) => e.id).toSet();

    // usuń alarmy, których już nie ma w planie (np. odnowiony termin)
    for (final id in pendingIds) {
      if (id != _testId && id != _snoozeId && !planIds.contains(id)) {
        await plugin.cancel(id);
      }
    }

    final sig = _signature(plan);
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final same = prefs.getString('plan_sig') == sig &&
        planIds.every(pendingIds.contains);
    if (same && !force) return plan.length;

    final mode = await _mode();
    for (final n in plan) {
      await plugin.zonedSchedule(
        n.id,
        n.title,
        n.body,
        n.when,
        _details(n.body, alert: n.alert),
        androidScheduleMode: mode,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: n.alert ? AlertCenter.alertPayload() : null,
      );
    }
    await prefs.setString('plan_sig', sig);
    return plan.length;
  }
}

// ------------------------------------------------------------ reakcje na powiadomienia

/// Dotknięcie powiadomienia lub jego przycisku (aplikacja na pierwszym planie).
void _onResponse(NotificationResponse r) {
  if (r.actionId == 'ok') {
    AlertCenter.ackToday();
  } else if (r.actionId == 'snooze') {
    AlertCenter.snooze();
  } else if ((r.payload ?? '').contains('"t":"alert"')) {
    AlertCenter.forceNext = true;
    AlertCenter.check();
  }
}

/// Przyciski "OK" / "Przypomnij później" użyte, gdy aplikacja jest zamknięta.
@pragma('vm:entry-point')
void notificationBackground(NotificationResponse r) async {
  try {
    DartPluginRegistrant.ensureInitialized();
    await Notifier.init();
    if (r.actionId == 'ok') {
      await AlertCenter.ackToday();
    } else if (r.actionId == 'snooze') {
      await AlertCenter.snooze();
    }
  } catch (e) {
    debugPrint('Akcja powiadomienia: $e');
  }
}

// ------------------------------------------------------------ zadanie w tle

/// Co kilka godzin system budzi aplikację w tle: pobiera świeże dane
/// z chmury i aktualizuje alarmy (np. gdy ktoś z rodziny odnowił OC).
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      DartPluginRegistrant.ensureInitialized();
      WidgetsFlutterBinding.ensureInitialized();
      await ensureFirebase();
      await Notifier.init();
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final settings = ReminderSettings.fromPrefs(prefs);
      final key = prefs.getString('family_key');
      if (key == null || !validFamilyKey(key)) return true; // telefon niepołączony
      familyKey = key;
      final snap = await familyCol('vehicles').get();
      final vehicles =
          snap.docs.map((d) => Vehicle.fromMap(d.id, d.data())).toList();
      await Notifier.reschedule(vehicles, settings);
      return true;
    } catch (e) {
      debugPrint('Zadanie w tle: $e');
      return false;
    }
  });
}

Future<void> registerBackgroundSync() async {
  await Workmanager().initialize(callbackDispatcher, isInDebugMode: false);
  await Workmanager().registerPeriodicTask(
    'autoflota-sync',
    'sync',
    frequency: const Duration(hours: 3),
    constraints: Constraints(networkType: NetworkType.connected),
  );
}
