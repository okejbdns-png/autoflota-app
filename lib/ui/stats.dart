import 'package:flutter/material.dart';

import '../data.dart';
import '../fuel_logic.dart';
import '../models.dart';
import '../util.dart';
import 'common.dart';
import 'theme.dart';

class StatsPage extends StatefulWidget {
  const StatsPage({super.key});

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  String? vehicleId; // null = cała flota
  bool allTime = false;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final p = Pal.of(context);
        final primary = Theme.of(context).colorScheme.primary;
        const fuelColor = Color(0xFFF5B83D);
        final now = DateTime.now();
        final months = [
          for (var i = 11; i >= 0; i--) DateTime(now.year, now.month - i, 1)
        ];
        final cutoff = allTime ? null : months.first;

        bool inScope(String vid) => vehicleId == null || vid == vehicleId;
        bool inPeriod(DateTime? d) =>
            d != null && (cutoff == null || !d.isBefore(cutoff));

        final sv = app.services.where((s) => inScope(s.vehicleId)).toList();
        final fu = app.fuel.where((f) => inScope(f.vehicleId)).toList();
        final svP = sv.where((s) => inPeriod(s.dateTime)).toList();
        final fuP = fu.where((f) => inPeriod(f.dateTime)).toList();
        final svTotal = svP.fold(0.0, (a, s) => a + s.total);
        final fuTotal = fuP.fold(0.0, (a, f) => a + f.total);
        final total = svTotal + fuTotal;

        // wykres miesięczny (zawsze ostatnie 12 miesięcy)
        final svM = List<double>.filled(12, 0);
        final fuM = List<double>.filled(12, 0);
        int idx(DateTime d) =>
            (d.year - months.first.year) * 12 + d.month - months.first.month;
        for (final s in sv) {
          final d = s.dateTime;
          if (d == null) continue;
          final i = idx(d);
          if (i >= 0 && i < 12) svM[i] += s.total;
        }
        for (final f in fu) {
          final d = f.dateTime;
          if (d == null) continue;
          final i = idx(d);
          if (i >= 0 && i < 12) fuM[i] += f.total;
        }
        var maxV = 1.0;
        for (var i = 0; i < 12; i++) {
          if (svM[i] + fuM[i] > maxV) maxV = svM[i] + fuM[i];
        }
        const chartH = 130.0;

        // podział na kategorie
        final cat = <String, double>{};
        for (final s in svP) {
          for (final it in s.items) {
            cat[it.category] = (cat[it.category] ?? 0) + it.total;
          }
        }
        if (fuTotal > 0) cat['Paliwo'] = fuTotal;
        final cats = cat.entries.where((e) => e.value > 0).toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        final topCats = cats.take(8).toList();
        final maxCat = topCats.isEmpty ? 1.0 : topCats.first.value;

        return Scaffold(
          appBar: AppBar(title: const Text('Statystyki kosztów')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoicePill(
                      label: 'Cała flota',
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
              const SizedBox(height: 10),
              Row(
                children: [
                  ChoicePill(
                    label: 'Ostatnie 12 miesięcy',
                    selected: !allTime,
                    onTap: () => setState(() => allTime = false),
                  ),
                  const SizedBox(width: 8),
                  ChoicePill(
                    label: 'Całość',
                    selected: allTime,
                    onTap: () => setState(() => allTime = true),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      icon: Icons.payments_outlined,
                      label: 'Razem',
                      value: fmtMoney0(total),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatTile(
                      icon: Icons.build_outlined,
                      label: 'Serwisy (${svP.length})',
                      value: fmtMoney0(svTotal),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      icon: Icons.local_gas_station_outlined,
                      color: fuelColor,
                      label: 'Paliwo (${fuP.length})',
                      value: fmtMoney0(fuTotal),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatTile(
                      icon: Icons.calendar_month_outlined,
                      color: const Color(0xFF8B8FF8),
                      label: 'Średnio / miesiąc',
                      value: fmtMoney0(total / (allTime ? _spanMonths(sv, fu) : 12)),
                    ),
                  ),
                ],
              ),
              const SectionHeader('Koszty miesięczne'),
              AppCard(
                margin: EdgeInsets.zero,
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
                child: Column(
                  children: [
                    SizedBox(
                      height: chartH,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (var i = 0; i < 12; i++)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 2.5),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    Container(
                                      height: fuM[i] / maxV * chartH,
                                      decoration: BoxDecoration(
                                        color: fuelColor,
                                        borderRadius: BorderRadius.vertical(
                                            top: const Radius.circular(4),
                                            bottom: Radius.circular(
                                                svM[i] > 0 ? 0 : 4)),
                                      ),
                                    ),
                                    Container(
                                      height: svM[i] / maxV * chartH,
                                      decoration: BoxDecoration(
                                        color: primary,
                                        borderRadius: BorderRadius.vertical(
                                            top: Radius.circular(
                                                fuM[i] > 0 ? 0 : 4),
                                            bottom: const Radius.circular(4)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        for (final m in months)
                          Expanded(
                            child: Center(
                              child: Text(kMonthShort[m.month - 1],
                                  style: TextStyle(
                                      color: p.muted, fontSize: 9.5)),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _Legend(primary, 'Serwisy'),
                        const SizedBox(width: 18),
                        const _Legend(fuelColor, 'Paliwo'),
                        const SizedBox(width: 18),
                        Text('Najwyższy: ${fmtMoney0(maxV == 1.0 ? 0 : maxV)}',
                            style: TextStyle(color: p.muted, fontSize: 12)),
                      ],
                    ),
                  ],
                ),
              ),
              const SectionHeader('Na co wydajemy'),
              if (topCats.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text('Brak kosztów w wybranym zakresie.',
                      style: TextStyle(color: p.muted)),
                )
              else
                AppCard(
                  margin: EdgeInsets.zero,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      for (final e in topCats)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(e.key,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            color: p.text,
                                            fontWeight: FontWeight.w700)),
                                  ),
                                  Text(
                                      '${fmtMoney0(e.value)}  ·  ${(e.value / total * 100).round()}%',
                                      style: TextStyle(
                                          color: p.muted, fontSize: 12.5)),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: e.value / maxCat,
                                  minHeight: 8,
                                  backgroundColor: p.tile,
                                  color: e.key == 'Paliwo' ? fuelColor : primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              if (vehicleId == null && app.vehicles.length > 1) ...[
                const SectionHeader('Koszty według aut'),
                for (final v in app.vehicles) _vehicleRow(context, v, svP, fuP),
              ],
            ],
          ),
        );
      },
    );
  }

  int _spanMonths(List<ServiceRecord> sv, List<FuelEntry> fu) {
    DateTime? first;
    for (final s in sv) {
      final d = s.dateTime;
      if (d != null && (first == null || d.isBefore(first))) first = d;
    }
    for (final f in fu) {
      final d = f.dateTime;
      if (d != null && (first == null || d.isBefore(first))) first = d;
    }
    if (first == null) return 1;
    final now = DateTime.now();
    final m = (now.year - first.year) * 12 + now.month - first.month + 1;
    return m < 1 ? 1 : m;
  }

  Widget _vehicleRow(BuildContext context, Vehicle v, List<ServiceRecord> svP,
      List<FuelEntry> fuP) {
    final p = Pal.of(context);
    final cost = svP
            .where((s) => s.vehicleId == v.id)
            .fold(0.0, (a, s) => a + s.total) +
        fuP
            .where((f) => f.vehicleId == v.id)
            .fold(0.0, (a, f) => a + f.total);
    final cpk = costPerKm(v, app.servicesOf(v.id), app.fuelOf(v.id));
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          PlateBadge(v.plate, size: 13),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              cpk == null ? 'koszt/km: —' : 'koszt/km: ${fmtNum(cpk, 2)} zł',
              style: TextStyle(color: p.muted, fontSize: 12.5),
            ),
          ),
          Text(fmtMoney0(cost),
              style: TextStyle(color: p.text, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String text;
  const _Legend(this.color, this.text);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration:
              BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
        ),
        const SizedBox(width: 6),
        Text(text,
            style: TextStyle(color: Pal.of(context).muted, fontSize: 12)),
      ],
    );
  }
}
