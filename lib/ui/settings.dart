import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_config.dart';
import '../data.dart';
import '../firebase_setup.dart';
import '../native_bridge.dart';
import '../notifications.dart';
import '../updater.dart';
import '../util.dart';
import 'common.dart';
import 'connect.dart';
import 'theme.dart';
import 'update.dart';

String _q(String s) => '"${s.replaceAll('"', '""')}"';
String _n(double v) => v.toStringAsFixed(2).replaceAll('.', ',');

String _servicesCsv() {
  final b = StringBuffer(
      'Data;Auto;Przebieg km;Serwis;Kategoria;Część;Ilość;Cena jedn. zł;Wartość zł\n');
  for (final s in app.services.reversed) {
    final plate = app.vehicleById(s.vehicleId)?.plate ?? '';
    for (final it in s.items) {
      b.writeln([
        s.date,
        _q(plate),
        s.km ?? '',
        _q(s.place),
        _q(it.category),
        _q(it.label),
        it.qty,
        _n(it.price),
        _n(it.total),
      ].join(';'));
    }
  }
  return b.toString();
}

String _fuelCsv() {
  final b = StringBuffer(
      'Data;Auto;Przebieg km;Litry;Kwota zł;Cena za litr zł;Pełny bak;Stacja\n');
  for (final f in app.fuel.reversed) {
    final plate = app.vehicleById(f.vehicleId)?.plate ?? '';
    b.writeln([
      f.date,
      _q(plate),
      f.km ?? '',
      _n(f.liters),
      _n(f.total),
      _n(f.pricePerLiter),
      f.full ? 'tak' : 'nie',
      _q(f.station),
    ].join(';'));
  }
  return b.toString();
}

String _maskedKey() {
  final k = familyKey ?? '';
  if (k.length <= 4) return k;
  return '${'•' * 12}${k.substring(k.length - 4)}';
}

Future<void> _restoreDialog(BuildContext context) async {
  final c = TextEditingController();
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Przywróć z kopii'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
              'Wklej tekst kopii zapasowej. Wpisy o tych samych identyfikatorach '
              'zostaną nadpisane, pozostałe dane zostaną nietknięte.'),
          const SizedBox(height: 12),
          TextField(
            controller: c,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(hintText: '{"app":"AutoFlota",…'),
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Anuluj')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Przywróć')),
      ],
    ),
  );
  final text = c.text;
  c.dispose();
  if (go != true || !context.mounted) return;
  snack(context, 'Przywracanie danych…');
  try {
    final n = await app.restoreBackup(text);
    if (context.mounted) snack(context, 'Przywrócono $n wpisów.');
  } catch (e) {
    if (context.mounted) snack(context, 'Nie udało się przywrócić: $e');
  }
}

Future<void> _rotateDialog(BuildContext context) async {
  final c = TextEditingController(text: randomFamilyKey());
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Zmień klucz rodziny'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
                'Użyj tego po zgubieniu telefonu albo gdy klucz mógł wyciec.\n\n'
                '1. Skopiuj nowy klucz poniżej.\n'
                '2. W Firebase (Firestore → Reguły) dodaj go do listy obok starego '
                'i kliknij Opublikuj.\n'
                '3. Wróć tu i dotknij „Przenieś dane”.\n'
                '4. Wpisz nowy klucz na pozostałych telefonach.\n'
                '5. W regułach usuń stary klucz — zgubiony telefon straci dostęp.'),
            const SizedBox(height: 14),
            TextField(
              controller: c,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: 'Nowy klucz',
                suffixIcon: IconButton(
                  tooltip: 'Kopiuj',
                  icon: const Icon(Icons.copy),
                  onPressed: () =>
                      Clipboard.setData(ClipboardData(text: c.text.trim())),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Anuluj')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Przenieś dane')),
      ],
    ),
  );
  final nk = c.text;
  c.dispose();
  if (go != true || !context.mounted) return;
  snack(context, 'Przenoszenie danych…');
  final err = await app.rotateKey(nk);
  if (context.mounted) {
    snack(context, err ?? 'Gotowe. Ten telefon używa teraz nowego klucza.');
  }
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  static const _dayOptions = [60, 30, 21, 14, 10, 7, 6, 5, 4, 3, 2, 1, 0];
  static const _alertFromOptions = [30, 14, 7, 3, 1, 0];

  String _dayLabel(int d) => d == 0 ? 'W dniu terminu' : '$d dni przed';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final p = Pal.of(context);
        final t = Theme.of(context);
        final r = app.reminder;
        final time = TimeOfDay(hour: r.hour, minute: r.minute);

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            const SectionHeader('Wygląd'),
            AppCard(
              margin: EdgeInsets.zero,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                            value: ThemeMode.system,
                            icon: Icon(Icons.brightness_auto),
                            label: Text('Auto')),
                        ButtonSegment(
                            value: ThemeMode.light,
                            icon: Icon(Icons.light_mode_outlined),
                            label: Text('Jasny')),
                        ButtonSegment(
                            value: ThemeMode.dark,
                            icon: Icon(Icons.dark_mode_outlined),
                            label: Text('Ciemny')),
                      ],
                      selected: {app.themeMode},
                      onSelectionChanged: (s) => app.setTheme(s.first),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('Kolor akcentu',
                      style: TextStyle(color: p.muted, fontSize: 12.5)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < kSeedColors.length; i++)
                        Tooltip(
                          message: kSeedNames[i],
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => app.setSeed(i),
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: kSeedColors[i],
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: app.seedIndex == i
                                      ? p.text
                                      : Colors.transparent,
                                  width: 3,
                                ),
                              ),
                              child: app.seedIndex == i
                                  ? const Icon(Icons.check, color: Colors.white)
                                  : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            const SectionHeader('Powiadomienia o terminach'),
            AppCard(
              margin: EdgeInsets.zero,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Przychodzą automatycznie w tle, także przy zamkniętej aplikacji. '
                    'To ustawienie dotyczy tylko tego telefonu.',
                    style: TextStyle(color: p.muted, fontSize: 12.5),
                  ),
                  const SizedBox(height: 14),
                  ChoicePill(
                    icon: Icons.today,
                    label: 'Codziennie w ostatnim tygodniu (7→0 dni)',
                    selected: [7, 6, 5, 4, 3, 2, 1, 0].every(r.days.contains),
                    onTap: () {
                      const week = [7, 6, 5, 4, 3, 2, 1, 0];
                      final all = week.every(r.days.contains);
                      final next = [...r.days]..removeWhere(week.contains);
                      if (!all) next.addAll(week);
                      next.sort((a, b) => b.compareTo(a));
                      app.setReminder(r.copyWith(days: next));
                    },
                  ),
                  const SizedBox(height: 10),
                  Text('Albo wybierz dowolne dni przed terminem:',
                      style: TextStyle(color: p.muted, fontSize: 12.5)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final d in _dayOptions)
                        ChoicePill(
                          label: _dayLabel(d),
                          selected: r.days.contains(d),
                          onTap: () {
                            final next = [...r.days];
                            if (r.days.contains(d)) {
                              next.remove(d);
                            } else {
                              next.add(d);
                            }
                            next.sort((a, b) => b.compareTo(a));
                            app.setReminder(r.copyWith(days: next));
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.schedule),
                    title: const Text('Godzina powiadomień'),
                    subtitle: Text(
                        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}'),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: time,
                        helpText: 'Godzina powiadomień',
                        cancelText: 'Anuluj',
                        builder: (ctx, child) => MediaQuery(
                          data: MediaQuery.of(ctx)
                              .copyWith(alwaysUse24HourFormat: true),
                          child: child!,
                        ),
                      );
                      if (picked != null) {
                        app.setReminder(r.copyWith(
                            hour: picked.hour, minute: picked.minute));
                      }
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.notification_important_outlined),
                    title: const Text('Przypominaj codziennie po terminie'),
                    subtitle: const Text(
                        'Do 14 dni po upływie terminu, aż do odnowienia.'),
                    value: r.overdueDaily,
                    onChanged: (v) =>
                        app.setReminder(r.copyWith(overdueDaily: v)),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.notifications_active_outlined),
                    title: const Text('Wyślij testowe powiadomienie'),
                    subtitle: const Text(
                        'Przyjdzie za 10 sekund — zamknij aplikację, aby sprawdzić działanie w tle.'),
                    onTap: () async {
                      final ok = await Notifier.requestPermissions();
                      await Notifier.testIn10s();
                      if (!context.mounted) return;
                      snack(
                          context,
                          ok
                              ? 'Za 10 sekund pojawi się powiadomienie.'
                              : 'Zezwól aplikacji na powiadomienia w ustawieniach telefonu.');
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.refresh),
                    title: const Text('Zaplanuj powiadomienia ponownie'),
                    subtitle: Text('Zaplanowane alarmy: ${app.scheduledCount}'),
                    onTap: () async {
                      await app.refreshNotifications(force: true);
                      if (!context.mounted) return;
                      snack(context,
                          'Zaplanowano ${app.scheduledCount} powiadomień.');
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            AppCard(
              margin: EdgeInsets.zero,
              color: t.colorScheme.secondaryContainer,
              padding: const EdgeInsets.all(14),
              child: Text(
                'Jeśli powiadomienia nie przychodzą przy zamkniętej aplikacji '
                '(zwłaszcza Xiaomi, Samsung, Huawei, Oppo, Realme): w ustawieniach '
                'telefonu otwórz Aplikacje → AutoFlota → Bateria i wybierz '
                '„Bez ograniczeń”, a także włącz „Autostart”. Szczegóły dla Twojej '
                'marki telefonu: dontkillmyapp.com',
                style: TextStyle(
                    color: t.colorScheme.onSecondaryContainer, fontSize: 12.5),
              ),
            ),

            const SectionHeader('Duże alerty na ekranie'),
            AppCard(
              margin: EdgeInsets.zero,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Oprócz zwykłego powiadomienia pojawia się duży komunikat '
                    'z przyciskami „OK” i „Przypomnij później”. Po odblokowaniu '
                    'ekranu trudno go przeoczyć. Ustawienie dotyczy tylko tego telefonu.',
                    style: TextStyle(color: p.muted, fontSize: 12.5),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.crisis_alert),
                    title: const Text('Pokazuj duże alerty'),
                    subtitle: const Text(
                        'Wyłącz, aby zostały tylko zwykłe powiadomienia.'),
                    value: r.alertsEnabled,
                    onChanged: (v) => app.setReminder(r.copyWith(alertsEnabled: v)),
                  ),
                  if (r.alertsEnabled) ...[
                    const SizedBox(height: 4),
                    Text('Duży alert od (dni przed terminem):',
                        style: TextStyle(color: p.muted, fontSize: 12.5)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final d in _alertFromOptions)
                          ChoicePill(
                            label: d == 0 ? 'W dniu terminu' : '$d dni',
                            selected: r.alertFromDays == d,
                            onTap: () =>
                                app.setReminder(r.copyWith(alertFromDays: d)),
                          ),
                      ],
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.snooze),
                      title: const Text('„Przypomnij później” o godzinie'),
                      subtitle: Text(
                          '${r.snoozeHour.toString().padLeft(2, '0')}:${r.snoozeMinute.toString().padLeft(2, '0')} '
                          '(tego samego dnia)'),
                      onTap: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime:
                              TimeOfDay(hour: r.snoozeHour, minute: r.snoozeMinute),
                          helpText: 'Przypomnij później o',
                          cancelText: 'Anuluj',
                          builder: (ctx, child) => MediaQuery(
                            data: MediaQuery.of(ctx)
                                .copyWith(alwaysUse24HourFormat: true),
                            child: child!,
                          ),
                        );
                        if (picked != null) {
                          app.setReminder(r.copyWith(
                              snoozeHour: picked.hour,
                              snoozeMinute: picked.minute));
                        }
                      },
                    ),
                    FutureBuilder<bool>(
                      future: NativeBridge.canFullScreen(),
                      builder: (context, snap) {
                        final ok = snap.data ?? true;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(ok
                              ? Icons.lock_open_outlined
                              : Icons.lock_outline),
                          title: const Text('Alert na ekranie blokady'),
                          subtitle: Text(ok
                              ? 'Zezwolono — alert pojawi się nawet przy zablokowanym telefonie.'
                              : 'Android blokuje alerty na pełnym ekranie. Dotknij i zezwól aplikacji.'),
                          trailing: ok ? null : const Icon(Icons.chevron_right),
                          onTap: ok ? null : NativeBridge.fullScreenSettings,
                        );
                      },
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.play_circle_outline),
                      title: const Text('Testowy duży alert'),
                      subtitle: const Text(
                          'Za 10 sekund. Zablokuj ekran telefonu i poczekaj.'),
                      onTap: () async {
                        await Notifier.requestPermissions();
                        await Notifier.testAlertIn10s();
                        if (!context.mounted) return;
                        snack(context,
                            'Zablokuj ekran — za 10 sekund pojawi się alert.');
                      },
                    ),
                  ],
                ],
              ),
            ),

            const SectionHeader('Dane i eksport'),
            AppCard(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.table_view_outlined),
                    title: const Text('Kopiuj historię serwisów (CSV)'),
                    subtitle: const Text(
                        'Do schowka — wklej do Excela, Arkuszy Google lub maila.'),
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: _servicesCsv()));
                      snack(context,
                          'Skopiowano ${app.services.length} serwisów do schowka.');
                    },
                  ),
                  Divider(color: p.border),
                  ListTile(
                    leading: const Icon(Icons.local_gas_station_outlined),
                    title: const Text('Kopiuj tankowania (CSV)'),
                    subtitle: const Text('Do schowka, w formacie dla Excela.'),
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: _fuelCsv()));
                      snack(context,
                          'Skopiowano ${app.fuel.length} tankowań do schowka.');
                    },
                  ),
                ],
              ),
            ),

            const SectionHeader('Kopia zapasowa danych'),
            AppCard(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.backup_outlined),
                    title: const Text('Kopiuj pełną kopię zapasową'),
                    subtitle: const Text(
                        'Wszystkie auta, części, serwisy i tankowania jako tekst. '
                        'Wklej do notatki, maila lub Dysku — to Twoja niezależna kopia.'),
                    onTap: () async {
                      snack(context, 'Przygotowuję kopię…');
                      try {
                        final json = await app.exportBackup();
                        await Clipboard.setData(ClipboardData(text: json));
                        if (context.mounted) {
                          snack(context,
                              'Kopia skopiowana do schowka (${(json.length / 1024).round()} KB). Wklej ją w bezpieczne miejsce.');
                        }
                      } catch (e) {
                        if (context.mounted) snack(context, 'Błąd kopii: $e');
                      }
                    },
                  ),
                  Divider(color: p.border),
                  ListTile(
                    leading: const Icon(Icons.restore),
                    title: const Text('Przywróć z kopii zapasowej'),
                    subtitle: const Text('Wklej wcześniej skopiowany tekst kopii.'),
                    onTap: () => _restoreDialog(context),
                  ),
                ],
              ),
            ),

            const SectionHeader('Bezpieczeństwo i synchronizacja'),
            AppCard(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(app.syncError != null
                        ? Icons.cloud_off
                        : Icons.cloud_done_outlined),
                    title: Text(app.syncError != null
                        ? 'Błąd synchronizacji'
                        : app.hasPending
                            ? 'Zmiany czekają na wysłanie'
                            : app.fromCache
                                ? 'Offline — dane lokalne'
                                : 'Dane zsynchronizowane'),
                    subtitle: Text(app.syncError ??
                        'Synchronizacja jest automatyczna — nie trzeba niczego klikać. '
                            'Działa też offline; zmiany wyślą się po odzyskaniu internetu.'),
                  ),
                  Divider(color: p.border),
                  ListTile(
                    leading: const Icon(Icons.key_outlined),
                    title: const Text('Klucz rodziny'),
                    subtitle: Text('${_maskedKey()}\n'
                        'Dotknij, aby skopiować — przekaż go tylko domownikom.'),
                    isThreeLine: true,
                    onTap: () async {
                      await Clipboard.setData(
                          ClipboardData(text: familyKey ?? ''));
                      if (context.mounted) {
                        snack(context, 'Klucz skopiowany do schowka.');
                      }
                    },
                  ),
                  Divider(color: p.border),
                  ListTile(
                    leading: const Icon(Icons.autorenew),
                    title: const Text('Zmień klucz rodziny'),
                    subtitle: const Text(
                        'Po zgubieniu telefonu lub podejrzeniu wycieku. Dane zostaną przeniesione.'),
                    onTap: () => _rotateDialog(context),
                  ),
                  Divider(color: p.border),
                  ListTile(
                    leading: const Icon(Icons.link_off),
                    title: const Text('Odłącz ten telefon od rodziny'),
                    subtitle: const Text(
                        'Dane w chmurze zostają. Telefon poprosi o klucz przy następnym użyciu.'),
                    onTap: () async {
                      final ok = await confirmDialog(
                        context,
                        'Odłączyć telefon?',
                        'Dane w chmurze nie zostaną usunięte. Aby wrócić, '
                            'wpisz klucz rodziny jeszcze raz.',
                        yes: 'Odłącz',
                      );
                      if (ok) await app.disconnect();
                    },
                  ),
                ],
              ),
            ),

            const SectionHeader('Aplikacja'),
            AppCard(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.system_update_alt),
                    title: Text('Wersja $kVersionName (kompilacja $kBuildNumber)'),
                    subtitle: const Text('Dotknij, aby sprawdzić aktualizacje.'),
                    onTap: () async {
                      snack(context, 'Sprawdzam aktualizacje…');
                      final i = await Updater.checkAndNotify();
                      if (!context.mounted) return;
                      if (i == null) {
                        snack(context, 'Masz najnowszą wersję.');
                      } else {
                        runUpdate(context, i);
                      }
                    },
                  ),
                  Divider(color: p.border),
                  const ListTile(
                    leading: Icon(Icons.info_outline),
                    title: Text('AutoFlota'),
                    subtitle: Text(
                        'Darmowy, rodzinny system zarządzania flotą pojazdów.'),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
