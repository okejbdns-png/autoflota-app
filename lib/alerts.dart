import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';
import 'deadlines.dart';
import 'models.dart';
import 'native_bridge.dart';
import 'notifications.dart';
import 'ui/alert_page.dart';
import 'util.dart';

final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>();

/// Terminy, o których ma przypominać duży alert.
List<Deadline> alertItems(List<Vehicle> vehicles, ReminderSettings s) {
  return computeDeadlines(vehicles).where((d) {
    if (d.sev == Severity.overdue) return true;
    if (d.daysLeft != null && d.daysLeft! <= s.alertFromDays) return true;
    if (d.kmLeft != null && d.kmLeft! <= 500) return true;
    return false;
  }).toList();
}

/// Duży alert na ekranie: "OK" (do końca dnia) albo "Przypomnij później"
/// (o wybranej godzinie tego samego dnia).
class AlertCenter {
  static bool _open = false;

  /// Wymusza pokazanie alertu mimo potwierdzenia (np. po dotknięciu powiadomienia).
  static bool forceNext = false;

  static String alertPayload() => jsonEncode({'t': 'alert'});

  static DateTime snoozeTime(ReminderSettings s) {
    final now = DateTime.now();
    var t = DateTime(now.year, now.month, now.day, s.snoozeHour, s.snoozeMinute);
    if (!t.isAfter(now.add(const Duration(minutes: 1)))) {
      t = now.add(const Duration(hours: 1));
    }
    return t;
  }

  static Future<void> ackToday() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('alert_ack', fmtIso(today()));
    await p.remove('alert_snooze');
  }

  /// Odkłada alert na wybraną godzinę i planuje kolejne powiadomienie.
  static Future<DateTime> snooze() async {
    final p = await SharedPreferences.getInstance();
    await p.reload();
    final when = snoozeTime(ReminderSettings.fromPrefs(p));
    await p.setInt('alert_snooze', when.millisecondsSinceEpoch);
    await Notifier.scheduleSnooze(when);
    return when;
  }

  /// Sprawdza, czy trzeba pokazać duży alert (start aplikacji, powrót do niej,
  /// dotknięcie powiadomienia, uruchomienie z ekranu blokady).
  static Future<void> check() async {
    if (_open || !app.connected) return;
    final launch = await NativeBridge.alertLaunch();
    final s = app.reminder;
    final items = alertItems(app.vehicles, s);
    final force = launch || forceNext;
    forceNext = false;

    if (!s.alertsEnabled || items.isEmpty) {
      if (launch) {
        await NativeBridge.alertReady();
        await NativeBridge.finishAlert();
      }
      return;
    }
    if (!force) {
      final p = await SharedPreferences.getInstance();
      await p.reload();
      if (p.getString('alert_ack') == fmtIso(today())) return;
      if (DateTime.now().millisecondsSinceEpoch < (p.getInt('alert_snooze') ?? 0)) {
        return;
      }
    }
    final nav = navKey.currentState;
    if (nav == null) return;
    _open = true;
    try {
      await nav.push<void>(MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => AlertPage(items: items, launched: launch),
      ));
    } finally {
      _open = false;
    }
  }
}
