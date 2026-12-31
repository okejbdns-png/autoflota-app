import 'package:flutter/material.dart';

import '../data.dart';
import '../fuel_logic.dart';
import '../models.dart';
import '../util.dart';
import 'common.dart';
import 'theme.dart';

// ================================================================ formularz

class FuelFormPage extends StatefulWidget {
  final String? vehicleId;
  final FuelEntry? entry;
  const FuelFormPage({super.key, this.vehicleId, this.entry});

  @override
  State<FuelFormPage> createState() => _FuelFormPageState();
}

class _FuelFormPageState extends State<FuelFormPage> {
  String? vehicleId;
  DateTime date = today();
  late final TextEditingController km, liters, total, station;
  bool full = true;
  String? error;

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    vehicleId = e?.vehicleId ?? widget.vehicleId;
    date = e?.dateTime ?? today();
    final v = app.vehicleById(vehicleId);
    km = TextEditingController(
        text: (e?.km ?? (v == null ? null : app.estimate(v).kmNow))?.toString() ??
            '');
    liters = TextEditingController(
        text: e == null ? '' : e.liters.toStringAsFixed(2).replaceAll('.', ','));
    total = TextEditingController(
        text: e == null ? '' : e.total.toStringAsFixed(2).replaceAll('.', ','));
    station = TextEditingController(text: e?.station ?? '');
    full = e?.full ?? true;
  }

  @override
  void dispose() {
    km.dispose();
    liters.dispose();
    total.dispose();
    station.dispose();
    super.dispose();
  }

  Future<void> _pickVehicle() async {
    final v = await pickVehicle(context);
    if (v == null) return;
    setState(() {
      vehicleId = v.id;
      final est = app.estimate(v).kmNow;
      if (km.text.isEmpty && est != null) km.text = est.toString();
    });
  }

  void _save() {
    final v = app.vehicleById(vehicleId);
    if (v == null) {
      setState(() => error = 'Wybierz auto.');
      return;
    }
    final l = parseMoney(liters.text);
    final t = parseMoney(total.text);
    if (l == null || l <= 0) {
      setState(() => error = 'Podaj liczbę litrów.');
      return;
    }
    if (t == null || t < 0) {
      setState(() => error = 'Podaj kwotę tankowania.');
      return;
    }
    final k = parseKm(km.text);
    app.saveFuel(FuelEntry(
      id: widget.entry?.id ?? app.newId('fuel'),
      vehicleId: v.id,
      date: fmtIso(date),
      km: k,
      liters: l,
      total: t,
      full: full,
      station: station.text.trim(),
    ));
    if (k != null && (v.odometer == null || k > v.odometer!)) {
      app.updateVehicleFields(
          v.id, {'odometer': k, 'odometerDate': fmtIso(date)});
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final v = app.vehicleById(vehicleId);
    final editing = widget.entry != null;
    final l = parseMoney(liters.text);
    final t = parseMoney(total.text);
    final ppl = (l != null && l > 0 && t != null) ? t / l : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edytuj tankowanie' : 'Nowe tankowanie'),
        actions: [
          if (editing)
            IconButton(
              tooltip: 'Usuń',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final ok = await confirmDialog(context, 'Usunąć tankowanie?',
                    'Wpis z ${fmtDate(widget.entry!.dateTime)} zostanie usunięty.');
                if (!ok || !context.mounted) return;
                app.deleteFuel(widget.entry!.id);
                Navigator.pop(context);
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PickField(
            label: 'Auto',
            value: v == null ? null : '${v.plate} · ${v.title}',
            hint: 'Wybierz auto',
            onTap: editing ? null : _pickVehicle,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: DatePickField(
                  label: 'Data',
                  value: date,
                  onChanged: (d) => setState(() => date = d ?? date),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: km,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Przebieg', suffixText: 'km'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: liters,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                      labelText: 'Litry', suffixText: 'l'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: total,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                      labelText: 'Kwota łączna', suffixText: 'zł'),
                ),
              ),
            ],
          ),
          if (ppl != null)
            Padding(
              padding: const EdgeInsets.only(top: 8, left: 4),
              child: Text('Cena za litr: ${fmtNum(ppl, 2)} zł',
                  style: TextStyle(color: p.muted)),
            ),
          const SizedBox(height: 10),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Do pełna (pełny bak)'),
            subtitle: const Text(
                'Spalanie liczymy od pełnego do pełnego baku — odznacz, jeśli tankowałeś część.'),
            value: full,
            onChanged: (x) => setState(() => full = x),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: station,
            textCapitalization: TextCapitalization.words,
            decoration:
                const InputDecoration(labelText: 'Stacja (opcjonalnie)'),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.check),
            label: const Text('Zapisz tankowanie'),
          ),
        ],
      ),
    );
  }
}

// ================================================================ karta w pojeździe

class FuelTab extends StatelessWidget {
  final Vehicle v;
  const FuelTab(this.v, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final list = app.fuelOf(v.id);
    if (list.isEmpty) {
      return const EmptyState(
        icon: Icons.local_gas_station_outlined,
        title: 'Brak tankowań',
        text:
            'Zapisuj tankowania, a aplikacja policzy średnie spalanie i koszt przejechanego kilometra.',
      );
    }
    final st = computeFuel(list);
    final cpk = costPerKm(v, app.servicesOf(v.id), list);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
      children: [
        Row(
          children: [
            Expanded(
              child: StatTile(
                icon: Icons.local_gas_station_outlined,
                label: 'Średnie spalanie',
                value: st.avg == null ? 'za mało danych' : '${fmtNum(st.avg!)} l/100 km',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatTile(
                icon: Icons.trending_flat,
                color: const Color(0xFF8B8FF8),
                label: 'Ostatnie',
                value: st.last == null ? '—' : '${fmtNum(st.last!)} l/100 km',
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: StatTile(
                icon: Icons.payments_outlined,
                label: 'Wydano na paliwo',
                value: fmtMoney0(st.totalCost),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatTile(
                icon: Icons.route_outlined,
                color: const Color(0xFF34D399),
                label: 'Koszt na km (całość)',
                value: cpk == null ? '—' : '${fmtNum(cpk, 2)} zł',
              ),
            ),
          ],
        ),
        const SectionHeader('Historia tankowań'),
        for (final e in list)
          AppCard(
            onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        FuelFormPage(vehicleId: v.id, entry: e))),
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5B83D).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.local_gas_station,
                      color: Color(0xFFF5B83D)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          '${fmtDate(e.dateTime)}${e.station.isEmpty ? '' : '  ·  ${e.station}'}',
                          style: TextStyle(
                              color: p.text, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(
                        [
                          '${fmtNum(e.liters, 2)} l',
                          '${fmtNum(e.pricePerLiter, 2)} zł/l',
                          if (e.km != null) fmtKm(e.km!),
                          if (!e.full) 'częściowe',
                        ].join('  ·  '),
                        style: TextStyle(color: p.muted, fontSize: 12.5),
                      ),
                      if (st.perEntry[e.id] != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Pill(
                            color: p.ok,
                            icon: Icons.speed,
                            text: '${fmtNum(st.perEntry[e.id]!)} l/100 km',
                          ),
                        ),
                    ],
                  ),
                ),
                Text(fmtMoney(e.total),
                    style: TextStyle(
                        color: p.text, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
      ],
    );
  }
}
