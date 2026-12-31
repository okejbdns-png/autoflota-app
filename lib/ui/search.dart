import 'package:flutter/material.dart';

import '../data.dart';
import '../util.dart';
import 'common.dart';
import 'services.dart';
import 'theme.dart';
import 'vehicles.dart';

/// Wyniki wyszukiwania po samochodach, częściach i serwisach.
class SearchResults extends StatelessWidget {
  final String query;
  const SearchResults({super.key, required this.query});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final q = query.trim().toLowerCase();
    bool has(String text) => text.toLowerCase().contains(q);
    String plateOf(String vid) => app.vehicleById(vid)?.plate ?? '';

    final vs = app.vehicles
        .where((v) => has(
            '${v.plate} ${v.brand} ${v.model} ${v.vin} ${v.note} ${v.year ?? ''}'))
        .toList();
    final ps = app.parts
        .where((x) => has(
            '${x.category} ${x.brand} ${x.number} ${x.note} ${plateOf(x.vehicleId)}'))
        .toList();
    final ss = app.services.where((s) {
      final items =
          s.items.map((i) => '${i.category} ${i.brand} ${i.number}').join(' ');
      return has(
          '${s.place} ${s.placeInfo} ${s.note} ${fmtDate(s.dateTime)} $items ${plateOf(s.vehicleId)}');
    }).toList();

    if (vs.isEmpty && ps.isEmpty && ss.isEmpty) {
      return const EmptyState(
        icon: Icons.search_off,
        title: 'Brak wyników',
        text: 'Spróbuj wpisać inne słowo lub fragment numeru.',
      );
    }

    Widget row(IconData icon, String title, String sub, VoidCallback onTap,
        {String? trailing}) {
      return AppCard(
        onTap: onTap,
        child: ListTile(
          leading: Icon(icon, color: p.muted),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(sub),
          trailing: trailing == null ? null : Text(trailing),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (vs.isNotEmpty) SectionHeader('Pojazdy (${vs.length})'),
        for (final v in vs)
          row(
            Icons.directions_car_outlined,
            v.plate,
            v.fullName,
            () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => VehicleDetailPage(vehicleId: v.id))),
          ),
        if (ps.isNotEmpty) SectionHeader('Części (${ps.length})'),
        for (final x in ps)
          row(
            Icons.inventory_2_outlined,
            x.label.isEmpty ? x.category : x.label,
            '${x.category} · ${plateOf(x.vehicleId)}',
            () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => VehicleDetailPage(vehicleId: x.vehicleId))),
          ),
        if (ss.isNotEmpty) SectionHeader('Serwisy (${ss.length})'),
        for (final s in ss)
          row(
            Icons.build_outlined,
            '${fmtDate(s.dateTime)}${s.place.isEmpty ? '' : ' · ${s.place}'}',
            '${plateOf(s.vehicleId)} · ${s.items.map((e) => e.category).toSet().take(3).join(', ')}',
            () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => ServiceDetailPage(serviceId: s.id))),
            trailing: fmtMoney(s.total),
          ),
      ],
    );
  }
}
