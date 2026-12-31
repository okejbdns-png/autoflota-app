import 'package:flutter/material.dart';

import '../data.dart';
import '../deadlines.dart';
import '../util.dart';
import 'common.dart';
import 'dialogs.dart';
import 'theme.dart';
import 'vehicles.dart';

/// Zakładka "Terminy" — Centrum Odnowień.
class RenewPage extends StatefulWidget {
  const RenewPage({super.key});

  @override
  State<RenewPage> createState() => _RenewPageState();
}

class _RenewPageState extends State<RenewPage> {
  int filter = 0; // 0 = wymagają uwagi (do 30 dni), 1 = przeterminowane, 2 = wszystkie

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final p = Pal.of(context);
        final all = computeDeadlines(app.vehicles);
        final attention = all.where((d) => d.sev != Severity.ok).length;
        final overdue = all.where((d) => d.sev == Severity.overdue).length;
        final list = all.where((d) {
          if (filter == 1) return d.sev == Severity.overdue;
          if (filter == 0) return d.sev != Severity.ok;
          return true;
        }).toList();

        final groups = <String, List<Deadline>>{};
        String groupOf(Deadline d) {
          switch (d.sev) {
            case Severity.overdue:
              return 'Po terminie';
            case Severity.urgent:
              return 'Do 7 dni';
            case Severity.soon:
              return 'Do 30 dni';
            case Severity.ok:
              return 'Później';
          }
        }

        for (final d in list) {
          groups.putIfAbsent(groupOf(d), () => []).add(d);
        }
        const order = ['Po terminie', 'Do 7 dni', 'Do 30 dni', 'Później'];

        final children = <Widget>[
          Row(
            children: [
              Icon(Icons.schedule,
                  color: Theme.of(context).colorScheme.primary, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Centrum Odnowień',
                    style: TextStyle(
                        color: p.text, fontSize: 22, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('OC, AC, przeglądy, UDT i interwały serwisowe — od najpilniejszych.',
              style: TextStyle(color: p.muted, fontSize: 12.5)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoicePill(
                label: 'Wymagają uwagi ($attention)',
                selected: filter == 0,
                onTap: () => setState(() => filter = 0),
              ),
              ChoicePill(
                label: 'Przeterminowane ($overdue)',
                selected: filter == 1,
                onTap: () => setState(() => filter = 1),
              ),
              ChoicePill(
                label: 'Wszystkie (${all.length})',
                selected: filter == 2,
                onTap: () => setState(() => filter = 2),
              ),
            ],
          ),
        ];

        if (list.isEmpty) {
          children.add(const SizedBox(height: 30));
          children.add(EmptyState(
            icon: Icons.verified_outlined,
            title: filter == 2 ? 'Brak terminów' : 'Nic do odnowienia',
            text: filter == 2
                ? 'Dodaj daty OC, AC, przeglądu lub UDT w danych pojazdu.'
                : 'Żaden termin nie wymaga teraz uwagi. Zmień filtr, aby zobaczyć wszystkie.',
          ));
        } else {
          for (final g in order) {
            final items = groups[g];
            if (items == null) continue;
            children.add(SectionHeader('$g (${items.length})'));
            for (final d in items) {
              children.add(DeadlineCard(
                d: d,
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => VehicleDetailPage(vehicleId: d.vehicle.id))),
                action: d.kind == 'doc'
                    ? FilledButton(
                        style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 14)),
                        onPressed: () => showRenewSheet(context, d.vehicle, d.key),
                        child: const Text('Odnów'),
                      )
                    : FilledButton.tonal(
                        style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 14)),
                        onPressed: () {
                          final v = d.vehicle;
                          app.setIntervals(v.id, [
                            for (final e in v.intervals)
                              e.id == d.key
                                  ? e.copyWith(
                                      lastKm: currentKm(v),
                                      lastDate: fmtIso(today()))
                                  : e
                          ]);
                          snack(context,
                              '${d.title}: oznaczono jako wykonane dzisiaj.');
                        },
                        child: const Text('Wykonano'),
                      ),
              ));
            }
          }
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: children,
        );
      },
    );
  }
}
