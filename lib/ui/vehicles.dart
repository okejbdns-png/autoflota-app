import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data.dart';
import '../deadlines.dart';
import '../models.dart';
import '../util.dart';
import 'common.dart';
import 'dialogs.dart';
import 'parts.dart';
import 'fuel.dart';
import 'theme.dart';
import '../fuel_logic.dart';
import 'services.dart';

// ================================================================ formularz

class VehicleFormPage extends StatefulWidget {
  final Vehicle? vehicle;
  const VehicleFormPage({super.key, this.vehicle});

  @override
  State<VehicleFormPage> createState() => _VehicleFormPageState();
}

class _VehicleFormPageState extends State<VehicleFormPage> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController plate, brand, model, year, vin, odo, kmYear, note;
  final Map<String, DateTime?> dates = {};
  final Map<String, TextEditingController> infos = {};

  @override
  void initState() {
    super.initState();
    final v = widget.vehicle;
    plate = TextEditingController(text: v?.plate ?? '');
    brand = TextEditingController(text: v?.brand ?? '');
    model = TextEditingController(text: v?.model ?? '');
    year = TextEditingController(text: v?.year?.toString() ?? '');
    vin = TextEditingController(text: v?.vin ?? '');
    odo = TextEditingController(text: v?.odometer?.toString() ?? '');
    kmYear = TextEditingController(text: v?.kmPerYear?.toString() ?? '');
    note = TextEditingController(text: v?.note ?? '');
    for (final k in kDocKeys) {
      dates[k] = v?.docs[k]?.date;
      infos[k] = TextEditingController(text: v?.docs[k]?.info ?? '');
    }
  }

  @override
  void dispose() {
    for (final c in [plate, brand, model, year, vin, odo, kmYear, note]) {
      c.dispose();
    }
    for (final c in infos.values) {
      c.dispose();
    }
    super.dispose();
  }

  String _kmYearHelp() {
    final v = widget.vehicle;
    if (v != null && kmYear.text.trim().isEmpty) {
      final e = app.estimate(v);
      if (e.perYear != null) {
        return 'Puste = liczone automatycznie. Obecnie ok. ${fmtKm(e.perYear!)}/rok (${e.source}).';
      }
    }
    return 'Dzięki temu aplikacja sama szacuje przebieg między odczytami. '
        'Puste = liczone z historii lub rocznika.';
  }

  void _calcFromYear() {
    final y = int.tryParse(year.text.trim());
    final o = parseKm(odo.text);
    if (y == null || o == null) {
      snack(context,
          'Podaj rok produkcji i aktualny przebieg, aby obliczyć średnią roczną.');
      return;
    }
    final age = DateTime.now().year - y;
    final years = age < 1 ? 1 : age;
    final raw = (o / years).round();
    final r = (raw / 500).round() * 500;
    setState(() => kmYear.text = r.toString());
    snack(context,
        '${fmtKm(o)} przez $years lat = ${fmtKm(raw)} rocznie → zaokrąglono do ${fmtKm(r)}.');
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final docs = <String, DocInfo>{};
    for (final k in kDocKeys) {
      final d = dates[k];
      if (d != null) {
        docs[k] = DocInfo(expiry: fmtIso(d), info: infos[k]!.text.trim());
      }
    }
    final editing = widget.vehicle != null;
    final id = widget.vehicle?.id ?? app.newId('vehicles');
    final newOdo = parseKm(odo.text);
    String? odoDate = widget.vehicle?.odometerDate;
    if (newOdo == null) {
      odoDate = null;
    } else if (newOdo != widget.vehicle?.odometer || odoDate == null) {
      odoDate = fmtIso(today());
    }
    final v = Vehicle(
      id: id,
      plate: plate.text.trim().toUpperCase(),
      brand: brand.text.trim(),
      model: model.text.trim(),
      year: int.tryParse(year.text.trim()),
      vin: vin.text.trim().toUpperCase(),
      odometer: newOdo,
      kmPerYear: parseKm(kmYear.text),
      odometerDate: odoDate,
      note: note.text.trim(),
      docs: docs,
      intervals: widget.vehicle?.intervals ?? const [],
    );
    if (editing) {
      app.updateVehicleFields(id, v.coreMap(forUpdate: true));
    } else {
      app.addVehicle(v);
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.vehicle != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edytuj pojazd' : 'Nowy pojazd'),
        actions: [
          TextButton(onPressed: _save, child: const Text('Zapisz')),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: plate,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Numer rejestracyjny *'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Wpisz numer rejestracyjny' : null,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: brand,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Marka *'),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Wpisz markę' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: model,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Model'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: year,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Rok produkcji'),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      final y = int.tryParse(v.trim());
                      if (y == null || y < 1900 || y > 2100) return 'Błędny rok';
                      return null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: odo,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Przebieg', suffixText: 'km'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: kmYear,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Średni przebieg roczny',
                suffixText: 'km/rok',
                helperText: _kmYearHelp(),
                helperMaxLines: 3,
                suffixIcon: IconButton(
                  tooltip: 'Oblicz z rocznika i przebiegu',
                  icon: const Icon(Icons.calculate_outlined),
                  onPressed: _calcFromYear,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: vin,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Numer VIN'),
            ),
            const SizedBox(height: 20),
            Text('Terminy dokumentów',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Zostaw datę pustą, jeśli auto nie posiada danego dokumentu '
              '(np. brak AC) — wtedy nie będzie przypomnień.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            for (final k in kDocKeys)
              AppCard(
                margin: const EdgeInsets.symmetric(vertical: 6),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      DatePickField(
                        label: '${kDocLabels[k]} — ważne do',
                        value: dates[k],
                        clearable: true,
                        onChanged: (d) => setState(() => dates[k] = d),
                      ),
                      if (dates[k] != null) ...[
                        const SizedBox(height: 10),
                        TextField(
                          controller: infos[k],
                          textCapitalization: TextCapitalization.sentences,
                          decoration:
                              InputDecoration(labelText: kDocInfoLabels[k]),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            TextFormField(
              controller: note,
              minLines: 2,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Uwagi'),
            ),
            if (editing)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  'Interwały serwisowe edytujesz na karcie „Terminy” pojazdu.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.check),
              label: const Text('Zapisz pojazd'),
            ),
          ],
        ),
      ),
    );
  }
}

// ================================================================ szczegóły

class VehicleDetailPage extends StatefulWidget {
  final String vehicleId;
  const VehicleDetailPage({super.key, required this.vehicleId});

  @override
  State<VehicleDetailPage> createState() => _VehicleDetailPageState();
}

class _VehicleDetailPageState extends State<VehicleDetailPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 4, vsync: this)
      ..addListener(() {
        if (mounted) setState(() {});
      });
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Widget _fab(Vehicle v) {
    switch (_tab.index) {
      case 0:
        return FloatingActionButton.extended(
          icon: const Icon(Icons.add),
          label: const Text('Dodaj interwał'),
          onPressed: () async {
            final iv = await showIntervalSheet(context, v);
            if (iv != null) app.setIntervals(v.id, [...v.intervals, iv]);
          },
        );
      case 1:
        return FloatingActionButton.extended(
          icon: const Icon(Icons.add),
          label: const Text('Dodaj część'),
          onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => PartFormPage(vehicleId: v.id))),
        );
      case 2:
        return FloatingActionButton.extended(
          icon: const Icon(Icons.add),
          label: const Text('Dodaj serwis'),
          onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => ServiceFormPage(vehicleId: v.id))),
        );
      default:
        return FloatingActionButton.extended(
          icon: const Icon(Icons.add),
          label: const Text('Dodaj tankowanie'),
          onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => FuelFormPage(vehicleId: v.id))),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final v = app.vehicleById(widget.vehicleId);
        if (v == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.delete_outline,
              title: 'Pojazd nie istnieje',
              text: 'Został usunięty (być może na innym telefonie).',
            ),
          );
        }
        return Scaffold(
          appBar: AppBar(
            title: Text(v.title.isEmpty ? v.plate : v.title),
            actions: [
              IconButton(
                tooltip: 'Edytuj',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => VehicleFormPage(vehicle: v))),
              ),
              PopupMenuButton<String>(
                onSelected: (s) async {
                  if (s == 'delete') {
                    final ok = await confirmDialog(
                      context,
                      'Usunąć pojazd?',
                      'Zostaną usunięte także jego części, serwisy i tankowania '
                          '(u wszystkich członków rodziny). Tej operacji nie można cofnąć.',
                    );
                    if (!ok || !context.mounted) return;
                    app.deleteVehicle(v.id);
                    Navigator.pop(context);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'delete', child: Text('Usuń pojazd')),
                ],
              ),
            ],
            bottom: TabBar(
              controller: _tab,
              tabs: const [
                Tab(icon: Icon(Icons.event_note_outlined), text: 'Terminy'),
                Tab(icon: Icon(Icons.inventory_2_outlined), text: 'Części'),
                Tab(icon: Icon(Icons.build_outlined), text: 'Serwisy'),
                Tab(icon: Icon(Icons.local_gas_station_outlined), text: 'Paliwo'),
              ],
            ),
          ),
          floatingActionButton: _fab(v),
          body: TabBarView(
            controller: _tab,
            children: [
              _DeadlinesTab(v),
              _PartsTab(v),
              _ServicesTab(v),
              FuelTab(v),
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------- terminy

class _DeadlinesTab extends StatelessWidget {
  final Vehicle v;
  const _DeadlinesTab(this.v);

  String _ivDesc(ServiceInterval iv) {
    final p = <String>[];
    if (iv.km != null) p.add('co ${fmtKm(iv.km!)}');
    if (iv.months != null) p.add('co ${iv.months} mies.');
    return p.join(' / ');
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final urgent = computeDeadlines([v])
        .where((d) => d.sev == Severity.urgent || d.sev == Severity.overdue)
        .toList();
    final cpk = costPerKm(v, app.servicesOf(v.id), app.fuelOf(v.id));
    final km = app.estimate(v);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
      children: [
        AppCard(
          margin: EdgeInsets.zero,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  PlateBadge(v.plate, size: 17),
                  const Spacer(),
                  if (v.year != null)
                    Text('${v.year} r.',
                        style: TextStyle(color: p.muted, fontWeight: FontWeight.w600)),
                ],
              ),
              if (v.vin.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text('VIN: ${v.vin}',
                          style: TextStyle(color: p.muted, fontSize: 13)),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Kopiuj VIN',
                      icon: Icon(Icons.copy, size: 18, color: p.muted),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: v.vin));
                        snack(context, 'Skopiowano VIN');
                      },
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      icon: Icons.speed,
                      label: km.estimated
                          ? 'Szacowany przebieg'
                          : 'Aktualny przebieg',
                      value: km.kmNow == null
                          ? 'Wpisz'
                          : '${km.estimated ? '≈ ' : ''}${fmtKm(km.kmNow!)}',
                      onTap: () => showOdometerDialog(context, v),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: StatTile(
                      icon: Icons.route_outlined,
                      color: const Color(0xFF34D399),
                      label: 'Koszt na km',
                      value: cpk == null ? '—' : '${fmtNum(cpk, 2)} zł',
                    ),
                  ),
                ],
              ),
              if (v.note.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(v.note, style: TextStyle(color: p.muted)),
              ],
            ],
          ),
        ),
        if (urgent.isNotEmpty) AlertBanner(items: urgent),
        const SectionHeader('Dokumenty i przeglądy'),
        for (final k in kDocKeys) ...[
          if (docDeadline(v, k) != null)
            DeadlineCard(
              d: docDeadline(v, k)!,
              showVehicle: false,
              onTap: () => showRenewSheet(context, v, k),
              action: FilledButton.tonal(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                onPressed: () => showRenewSheet(context, v, k),
                child: const Text('Odnów'),
              ),
            )
          else
            AppCard(
              onTap: () => showRenewSheet(context, v, k),
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: p.tile,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(docIcon(k), color: p.muted),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(kDocLong[k]!,
                            style: TextStyle(
                                color: p.text, fontWeight: FontWeight.w800)),
                        Text('Brak — auto nie posiada. Dotknij, aby dodać.',
                            style: TextStyle(color: p.muted, fontSize: 12.5)),
                      ],
                    ),
                  ),
                  Icon(Icons.add_circle_outline, color: p.muted),
                ],
              ),
            ),
        ],
        const SectionHeader('Interwały serwisowe'),
        if (v.intervals.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Text(
              'Brak interwałów. Dodaj np. wymianę oleju co 15 000 km lub co 12 miesięcy.',
              style: TextStyle(color: p.muted),
            ),
          ),
        for (final iv in v.intervals) _intervalCard(context, iv),
      ],
    );
  }

  Widget _intervalCard(BuildContext context, ServiceInterval iv) {
    final p = Pal.of(context);
    final d = intervalDeadline(v, iv);
    final sev = d?.sev ?? Severity.ok;
    final c = p.sev(sev);
    final hot = sev == Severity.overdue || sev == Severity.urgent;
    return AppCard(
      borderColor: hot ? c.withOpacity(0.5) : null,
      onTap: () async {
        final upd = await showIntervalSheet(context, v, interval: iv);
        if (upd == null) return;
        app.setIntervals(
            v.id, [for (final e in v.intervals) e.id == iv.id ? upd : e]);
      },
      padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withOpacity(0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.build_outlined,
                color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(iv.name,
                    style: TextStyle(
                        color: p.text, fontSize: 16, fontWeight: FontWeight.w800)),
                Text(_ivDesc(iv),
                    style: TextStyle(color: p.muted, fontSize: 12.5)),
                const SizedBox(height: 8),
                if (d != null) ...[
                  Pill(color: c, icon: sevIcon(sev), text: d.whenText),
                  const SizedBox(height: 6),
                  Text(d.detail, style: TextStyle(color: p.muted, fontSize: 12)),
                ] else
                  Text(
                    'Uzupełnij ostatnie wykonanie (data / przebieg), aby liczyć termin.',
                    style: TextStyle(color: p.muted, fontSize: 12.5),
                  ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, color: p.muted),
            onSelected: (s) async {
              if (s == 'done') {
                app.setIntervals(v.id, [
                  for (final e in v.intervals)
                    e.id == iv.id
                        ? e.copyWith(lastKm: currentKm(v), lastDate: fmtIso(today()))
                        : e
                ]);
                snack(context, 'Oznaczono jako wykonane dzisiaj.');
              } else if (s == 'delete') {
                final ok =
                    await confirmDialog(context, 'Usunąć interwał?', iv.name);
                if (ok) {
                  app.setIntervals(
                      v.id, v.intervals.where((e) => e.id != iv.id).toList());
                }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'done', child: Text('Wykonano dzisiaj')),
              PopupMenuItem(value: 'delete', child: Text('Usuń')),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- części

class _PartsTab extends StatelessWidget {
  final Vehicle v;
  const _PartsTab(this.v);

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final ps = app.partsOf(v.id)
      ..sort((a, b) {
        final c = a.category.toLowerCase().compareTo(b.category.toLowerCase());
        return c != 0 ? c : a.label.toLowerCase().compareTo(b.label.toLowerCase());
      });
    if (ps.isEmpty) {
      return const EmptyState(
        icon: Icons.inventory_2_outlined,
        title: 'Brak zapisanych części',
        text: 'Zapisz tu filtry, olej, klocki itd. pasujące do tego auta — '
            'przy dodawaniu serwisu wybierzesz je jednym dotknięciem.',
      );
    }
    final children = <Widget>[];
    String? last;
    for (final x in ps) {
      if (x.category != last) {
        children.add(SectionHeader(x.category));
        last = x.category;
      }
      children.add(AppCard(
        onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => PartFormPage(vehicleId: v.id, part: x))),
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: p.tile,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.inventory_2_outlined, color: p.muted, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PartLabel(brand: x.brand, number: x.number),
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
    return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 110), children: children);
  }
}

// ---------------------------------------------------------------- serwisy

class _ServicesTab extends StatelessWidget {
  final Vehicle v;
  const _ServicesTab(this.v);

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final list = app.servicesOf(v.id);
    if (list.isEmpty) {
      return const EmptyState(
        icon: Icons.build_outlined,
        title: 'Brak serwisów',
        text: 'Dodaj pierwszy serwis — zapiszesz części, robociznę i koszty.',
      );
    }
    final sum = list.fold(0.0, (s, e) => s + e.total);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
      children: [
        Row(
          children: [
            Expanded(
              child: StatTile(
                icon: Icons.payments_outlined,
                label: 'Wydano na serwisy',
                value: fmtMoney0(sum),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatTile(
                icon: Icons.history,
                color: const Color(0xFF8B8FF8),
                label: 'Liczba serwisów',
                value: '${list.length}',
              ),
            ),
          ],
        ),
        const SectionHeader('Historia'),
        for (final s in list) ServiceTile(s, showVehicle: false),
      ],
    );
  }
}
