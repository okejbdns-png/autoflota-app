import 'package:flutter/material.dart';

import '../data.dart';
import '../util.dart';
import 'common.dart';
import 'services.dart';
import 'stats.dart';
import 'theme.dart';

/// Zakładka "Serwis": historia wszystkich serwisów, koszty i wejście do statystyk.
class ServicesPage extends StatefulWidget {
  const ServicesPage({super.key});

  @override
  State<ServicesPage> createState() => _ServicesPageState();
}

class _ServicesPageState extends State<ServicesPage> {
  final _c = TextEditingController();
  String q = '';
  String? vehicleId;
  String? category;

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
        final ql = q.trim().toLowerCase();
        String plateOf(String id) => app.vehicleById(id)?.plate ?? '';

        final catCount = <String, int>{};
        for (final s in app.services) {
          if (vehicleId != null && s.vehicleId != vehicleId) continue;
          for (final c in s.items.map((i) => i.category).toSet()) {
            catCount[c] = (catCount[c] ?? 0) + 1;
          }
        }
        final catOptions = Map<String, int>.fromEntries(
            catCount.entries.toList()
              ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase())));

        final list = app.services.where((s) {
          if (vehicleId != null && s.vehicleId != vehicleId) return false;
          if (category != null && !s.items.any((i) => i.category == category)) {
            return false;
          }
          if (ql.isEmpty) return true;
          final items = s.items
              .map((i) => '${i.category} ${i.brand} ${i.number}')
              .join(' ');
          return '${s.place} ${s.placeInfo} ${s.note} ${fmtDate(s.dateTime)} $items ${plateOf(s.vehicleId)}'
              .toLowerCase()
              .contains(ql);
        }).toList();
        final sum = list.fold(0.0, (a, s) => a + s.total);

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
          children: [
            Row(
              children: [
                Icon(Icons.build_outlined,
                    color: Theme.of(context).colorScheme.primary, size: 26),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Historia serwisów',
                      style: TextStyle(
                          color: p.text,
                          fontSize: 22,
                          fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: StatTile(
                    icon: Icons.payments_outlined,
                    label: 'Suma (wg filtra)',
                    value: fmtMoney0(sum),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(
                    icon: Icons.bar_chart_rounded,
                    color: const Color(0xFF8B8FF8),
                    label: 'Statystyki kosztów',
                    value: 'Otwórz  ›',
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const StatsPage())),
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
                hintText: 'Szukaj: serwis, część, data, tablica…',
                suffixIcon: q.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _c.clear();
                          setState(() => q = '');
                        }),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                ChoicePill(
                  icon: Icons.filter_list,
                  label: category == null ? 'Kategoria: wszystkie' : category!,
                  selected: category != null,
                  onTap: () async {
                    final r = await pickFilter(
                      context,
                      title: 'Filtruj po kategorii',
                      options: catOptions,
                      selected: category,
                      allLabel: 'Wszystkie kategorie',
                    );
                    if (r != null) setState(() => category = r.value);
                  },
                ),
              ],
            ),
            if (app.vehicles.length > 1) ...[
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoicePill(
                      label: 'Wszystkie auta',
                      selected: vehicleId == null,
                      onTap: () => setState(() => vehicleId = null),
                    ),
                    for (final v in app.vehicles) ...[
                      const SizedBox(width: 8),
                      ChoicePill(
                        label: v.plate,
                        selected: vehicleId == v.id,
                        onTap: () => setState(() => vehicleId = v.id),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 30),
                child: EmptyState(
                  icon: Icons.build_outlined,
                  title: app.services.isEmpty ? 'Brak serwisów' : 'Brak wyników',
                  text: app.services.isEmpty
                      ? 'Dodaj pierwszy serwis przyciskiem poniżej.'
                      : 'Zmień wyszukiwaną frazę lub filtr auta.',
                ),
              )
            else
              for (final s in list) ServiceTile(s),
          ],
        );
      },
    );
  }
}
