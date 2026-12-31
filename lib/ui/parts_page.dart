import 'package:flutter/material.dart';

import '../data.dart';
import '../models.dart';
import 'common.dart';
import 'parts.dart';
import 'theme.dart';

/// Zakładka "Części": wszystkie części wszystkich aut, z wyszukiwarką i filtrem auta.
class PartsPage extends StatefulWidget {
  const PartsPage({super.key});

  @override
  State<PartsPage> createState() => _PartsPageState();
}

class _PartsPageState extends State<PartsPage> {
  final _c = TextEditingController();
  String q = '';
  String? vehicleId; // null = wszystkie
  String? category; // null = wszystkie kategorie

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

        // kategorie występujące w częściach (po filtrze auta) z licznikami
        final catCount = <String, int>{};
        for (final x in app.parts) {
          if (vehicleId != null && x.vehicleId != vehicleId) continue;
          catCount[x.category] = (catCount[x.category] ?? 0) + 1;
        }
        final catOptions = Map<String, int>.fromEntries(
            catCount.entries.toList()
              ..sort((a, b) => a.key.toLowerCase().compareTo(b.key.toLowerCase())));
        if (category != null && !catCount.containsKey(category)) {
          // wybrana kategoria nie istnieje dla tego auta - pokaż wszystkie
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && category != null && !catCount.containsKey(category)) {
              setState(() => category = null);
            }
          });
        }

        final list = app.parts.where((x) {
          if (vehicleId != null && x.vehicleId != vehicleId) return false;
          if (category != null && x.category != category) return false;
          if (ql.isEmpty) return true;
          return '${x.category} ${x.brand} ${x.number} ${x.note} ${plateOf(x.vehicleId)}'
              .toLowerCase()
              .contains(ql);
        }).toList()
          ..sort((a, b) {
            final c = plateOf(a.vehicleId).compareTo(plateOf(b.vehicleId));
            if (c != 0) return c;
            final k = a.category.toLowerCase().compareTo(b.category.toLowerCase());
            return k != 0 ? k : a.label.toLowerCase().compareTo(b.label.toLowerCase());
          });

        final children = <Widget>[
          Row(
            children: [
              Icon(Icons.inventory_2_outlined,
                  color: Theme.of(context).colorScheme.primary, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Katalog części (${app.parts.length})',
                    style: TextStyle(
                        color: p.text, fontSize: 22, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('Filtry, oleje, klocki i reszta — przypisane do konkretnych aut.',
              style: TextStyle(color: p.muted, fontSize: 12.5)),
          const SizedBox(height: 14),
          TextField(
            controller: _c,
            onChanged: (v) => setState(() => q = v),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Szukaj: kategoria, marka, numer…',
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
              if (category != null) ...[
                const SizedBox(width: 8),
                Text('${list.length} wyników',
                    style: TextStyle(color: p.muted, fontSize: 12.5)),
              ],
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
        ];

        if (list.isEmpty) {
          children.add(const SizedBox(height: 30));
          children.add(EmptyState(
            icon: Icons.inventory_2_outlined,
            title: app.parts.isEmpty ? 'Brak części' : 'Brak wyników',
            text: app.parts.isEmpty
                ? 'Dodaj część przyciskiem poniżej: auto → kategoria → marka → numer.'
                : 'Zmień wyszukiwaną frazę lub filtr auta.',
          ));
        } else {
          String? lastVehicle;
          for (final x in list) {
            if (x.vehicleId != lastVehicle) {
              final v = app.vehicleById(x.vehicleId);
              children.add(Padding(
                padding: const EdgeInsets.fromLTRB(0, 18, 0, 8),
                child: Row(
                  children: [
                    PlateBadge(v?.plate ?? '?', size: 13),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(v?.title ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: p.muted, fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ));
              lastVehicle = x.vehicleId;
            }
            children.add(AppCard(
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          PartFormPage(vehicleId: x.vehicleId, part: x))),
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(x.category.toUpperCase(),
                            style: TextStyle(
                                color: p.muted,
                                fontSize: 11,
                                letterSpacing: 0.6,
                                fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        PartLabel(brand: x.brand, number: x.number, size: 16),
                        if (x.note.isNotEmpty)
                          Text(x.note,
                              style: TextStyle(color: p.muted, fontSize: 12.5)),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: p.muted),
                ],
              ),
            ));
          }
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
          children: children,
        );
      },
    );
  }
}
