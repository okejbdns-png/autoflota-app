import 'package:flutter/material.dart';

import '../data.dart';
import '../deadlines.dart';
import '../fuel_logic.dart';
import '../models.dart';
import '../util.dart';
import 'common.dart';
import 'dialogs.dart';
import 'fuel.dart';
import 'parts.dart';
import 'search.dart';
import 'services.dart';
import 'theme.dart';
import 'update.dart';
import 'vehicles.dart';

/// Menu "+" w nagłówku: szybkie dodawanie czegokolwiek.
Future<void> showAddMenu(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      Widget item(IconData icon, String title, String sub, Future<void> Function() go) {
        return ListTile(
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Theme.of(ctx).colorScheme.primary.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: Theme.of(ctx).colorScheme.primary),
          ),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(sub),
          onTap: () {
            Navigator.pop(ctx);
            go();
          },
        );
      }

      Future<void> withVehicle(Future<void> Function(Vehicle v) go) async {
        final v = await pickVehicle(context);
        if (v != null && context.mounted) await go(v);
      }

      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            item(Icons.directions_car_outlined, 'Dodaj samochód',
                'Rejestracja, VIN, OC, AC, przegląd, UDT', () async {
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const VehicleFormPage()));
            }),
            item(Icons.build_outlined, 'Dodaj serwis',
                'Części, robocizna, koszty', () async {
              await withVehicle((v) => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => ServiceFormPage(vehicleId: v.id))));
            }),
            item(Icons.inventory_2_outlined, 'Dodaj część',
                'Filtr, olej, klocki pasujące do auta', () async {
              await withVehicle((v) => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => PartFormPage(vehicleId: v.id))));
            }),
            item(Icons.local_gas_station_outlined, 'Dodaj tankowanie',
                'Litry, kwota, spalanie', () async {
              await withVehicle((v) => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => FuelFormPage(vehicleId: v.id))));
            }),
            const SizedBox(height: 8),
          ],
        ),
      );
    },
  );
}

class _Next {
  final String label;
  final String value;
  const _Next(this.label, this.value);
}

_Next _nextService(Vehicle v) {
  final list = computeDeadlines([v]).where((d) => d.kind == 'interval').toList();
  if (list.isEmpty) return const _Next('Następny serwis', 'Brak interwałów');
  final d = list.first;
  ServiceInterval? iv;
  for (final e in v.intervals) {
    if (e.id == d.key) iv = e;
  }
  String value;
  if (d.kmLeft != null && iv != null && iv.lastKm != null && iv.km != null) {
    value = fmtKm(iv.lastKm! + iv.km!);
  } else {
    value = fmtDate(d.date);
  }
  return _Next('Następny: ${d.title}', value);
}

// ================================================================ strona

class FleetPage extends StatefulWidget {
  const FleetPage({super.key});

  @override
  State<FleetPage> createState() => _FleetPageState();
}

class _FleetPageState extends State<FleetPage> {
  final _c = TextEditingController();
  String q = '';
  int filter = 0; // 0 wszystkie, 1 wymagają uwagi

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final p = Pal.of(context);
        if (!app.loaded && app.vehicles.isEmpty && app.syncError == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final all = computeDeadlines(app.vehicles);
        final urgent = all
            .where((d) => d.sev == Severity.urgent || d.sev == Severity.overdue)
            .toList();
        final attentionIds =
            all.where((d) => d.sev != Severity.ok).map((d) => d.vehicle.id).toSet();
        final shown = filter == 1
            ? app.vehicles.where((v) => attentionIds.contains(v.id)).toList()
            : app.vehicles;
        final searching = q.trim().isNotEmpty;

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
          children: [
            if (app.syncError != null)
              AppCard(
                color: Theme.of(context).colorScheme.errorContainer,
                padding: const EdgeInsets.all(14),
                child: Text(
                  'Problem z synchronizacją:\n${app.syncError}\n\n'
                  'Sprawdź reguły Firestore i internet (zob. INSTRUKCJA.md).',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onErrorContainer),
                ),
              ),
            const UpdateBanner(),
            if (urgent.isNotEmpty)
              AlertBanner(items: urgent, onTap: () => shellTab.value = 1),
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(Icons.directions_car_outlined,
                    color: Theme.of(context).colorScheme.primary, size: 26),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Pojazdy we flocie (${app.vehicles.length})',
                      style: TextStyle(
                          color: p.text,
                          fontSize: 22,
                          fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Darmowy system zarządzania autami rodziny z automatyczną synchronizacją online',
              style: TextStyle(color: p.muted, fontSize: 12.5),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: StatTile(
                    icon: Icons.warning_amber_rounded,
                    color: attentionIds.isEmpty ? p.ok : p.soon,
                    label: 'Wymagają uwagi',
                    value: '${attentionIds.length}',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(
                    icon: Icons.payments_outlined,
                    label: 'Koszty w roku',
                    value: fmtMoney0(app.costThisYear() + app.fuelCostThisYear()),
                    onTap: () => shellTab.value = 3,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _c,
              onChanged: (v) => setState(() => q = v),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Szukaj: tablica, marka, część, serwis…',
                suffixIcon: searching
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _c.clear();
                          setState(() => q = '');
                        })
                    : null,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoicePill(
                  label: 'Wszystkie (${app.vehicles.length})',
                  selected: filter == 0,
                  onTap: () => setState(() => filter = 0),
                ),
                ChoicePill(
                  icon: Icons.warning_amber_rounded,
                  label: 'Wymagają uwagi (${attentionIds.length})',
                  selected: filter == 1,
                  onTap: () => setState(() => filter = 1),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (searching)
              SearchResults(query: q)
            else if (app.vehicles.isEmpty)
              EmptyState(
                icon: Icons.garage_outlined,
                title: 'Twoja flota jest pusta',
                text:
                    'Dodaj pierwsze auto, a aplikacja będzie pilnować OC, AC, przeglądu i UDT.',
                action: FilledButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Dodaj samochód'),
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const VehicleFormPage())),
                ),
              )
            else if (shown.isEmpty)
              const EmptyState(
                icon: Icons.verified_outlined,
                title: 'Wszystko w porządku',
                text: 'Żaden pojazd nie wymaga teraz uwagi.',
              )
            else
              LayoutBuilder(builder: (context, c) {
                if (c.maxWidth < 700) {
                  return Column(
                    children: [
                      for (final v in shown)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: FleetCard(v),
                        ),
                    ],
                  );
                }
                final w = (c.maxWidth - 14) / 2;
                return Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    for (final v in shown) SizedBox(width: w, child: FleetCard(v)),
                  ],
                );
              }),
          ],
        );
      },
    );
  }
}

// ================================================================ karta

class FleetCard extends StatelessWidget {
  final Vehicle v;
  const FleetCard(this.v, {super.key});

  void _open(BuildContext context) => Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => VehicleDetailPage(vehicleId: v.id)));

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final dls = computeDeadlines([v]);
    var worst = Severity.ok;
    for (final d in dls) {
      worst = worstOf(worst, d.sev);
    }
    final hot = worst == Severity.overdue || worst == Severity.urgent;
    final next = _nextService(v);
    final km = app.estimate(v);
    final fuel = computeFuel(app.fuelOf(v.id));
    final vin = v.vin.isEmpty
        ? null
        : (v.vin.length > 12 ? '${v.vin.substring(0, 12)}…' : v.vin);

    return AppCard(
      margin: EdgeInsets.zero,
      borderColor: hot ? p.sev(worst).withOpacity(0.45) : null,
      padding: const EdgeInsets.all(16),
      onTap: () => _open(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PlateBadge(v.plate, size: 17),
              const Spacer(),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert, color: p.muted),
                onSelected: (s) async {
                  if (s == 'edit') {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => VehicleFormPage(vehicle: v)));
                  } else if (s == 'service') {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => ServiceFormPage(vehicleId: v.id)));
                  } else if (s == 'fuel') {
                    Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => FuelFormPage(vehicleId: v.id)));
                  } else if (s == 'delete') {
                    final ok = await confirmDialog(
                      context,
                      'Usunąć pojazd?',
                      'Zostaną usunięte także jego części, serwisy i tankowania '
                          '(u wszystkich członków rodziny). Tej operacji nie można cofnąć.',
                    );
                    if (ok) app.deleteVehicle(v.id);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edytuj pojazd')),
                  PopupMenuItem(value: 'service', child: Text('Dodaj serwis')),
                  PopupMenuItem(value: 'fuel', child: Text('Dodaj tankowanie')),
                  PopupMenuItem(value: 'delete', child: Text('Usuń pojazd')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(v.title.isEmpty ? v.plate : v.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: p.text, fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(
            [
              if (v.year != null) '${v.year} r.',
              if (vin != null) 'VIN: $vin',
              if (fuel.avg != null) '${fmtNum(fuel.avg!)} l/100 km',
            ].join('  •  '),
            style: TextStyle(color: p.muted, fontSize: 12.5),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  icon: Icons.speed,
                  label: km.estimated ? 'Szacowany przebieg' : 'Aktualny przebieg',
                  value: km.kmNow == null
                      ? 'Wpisz'
                      : '${km.estimated ? '≈ ' : ''}${fmtKm(km.kmNow!)}',
                  onTap: () => showOdometerDialog(context, v),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatTile(
                  icon: Icons.build_outlined,
                  color: const Color(0xFF8B8FF8),
                  label: next.label,
                  value: next.value,
                  onTap: () => _open(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final k in kDocKeys) _DocRow(v, k),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonal(
                  onPressed: () => _open(context),
                  child: const Text('Karta auta i części  ›'),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton.icon(
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => ServiceFormPage(vehicleId: v.id))),
                icon: const Icon(Icons.build_outlined, size: 18),
                label: const Text('Serwis'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DocRow extends StatelessWidget {
  final Vehicle v;
  final String k;
  const _DocRow(this.v, this.k);

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final d = docDeadline(v, k);
    if (d == null) {
      return InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => showRenewSheet(context, v, k),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
          child: Row(
            children: [
              Text(kDocLong[k]!, style: TextStyle(color: p.muted, fontSize: 13)),
              const Spacer(),
              Text('Nie dotyczy (brak)',
                  style: TextStyle(color: p.muted, fontSize: 13)),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => showRenewSheet(context, v, k),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                Icon(docIcon(k), size: 20, color: docColor(k)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(kDocLong[k]!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: p.text,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5)),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Pill(
                    color: p.sev(d.sev),
                    icon: sevIcon(d.sev),
                    text: docPillText(d),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
