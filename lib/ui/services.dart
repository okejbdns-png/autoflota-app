import 'package:flutter/material.dart';

import '../data.dart';
import '../models.dart';
import '../util.dart';
import 'common.dart';
import 'theme.dart';

/// Podpis pozycji serwisu: marka (plakietka) + numer (czcionka stała).
Widget _itemSubtitle(BuildContext context, ServiceItem it) {
  final p = Pal.of(context);
  final lines = <Widget>[];
  if (it.category == kCatLabor) {
    if (it.number.isNotEmpty) lines.add(Text(it.number));
  } else if (it.brand.isNotEmpty || it.number.isNotEmpty) {
    lines.add(PartLabel(brand: it.brand, number: it.number, size: 14));
  }
  if (it.expiry != null) {
    lines.add(Text('nowy termin: ${fmtDate(parseDate(it.expiry))}'));
  }
  lines.add(Text('${it.qty} × ${fmtMoney(it.price)}',
      style: TextStyle(color: p.muted)));
  return Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < lines.length; i++)
          Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 4), child: lines[i]),
      ],
    ),
  );
}

// ================================================================ formularz serwisu

class ServiceFormPage extends StatefulWidget {
  final String? vehicleId;
  final ServiceRecord? service;
  final ServiceRecord? template; // kopia istniejącego serwisu jako nowy wpis
  const ServiceFormPage(
      {super.key, this.vehicleId, this.service, this.template});

  @override
  State<ServiceFormPage> createState() => _ServiceFormPageState();
}

class _ServiceFormPageState extends State<ServiceFormPage> {
  String? vehicleId;
  DateTime date = today();
  late final TextEditingController km, place, placeInfo, note;
  List<ServiceItem> items = [];
  String? error;

  @override
  void initState() {
    super.initState();
    final s = widget.service ?? widget.template;
    vehicleId = s?.vehicleId ?? widget.vehicleId;
    date = widget.service?.dateTime ?? today();
    final v = app.vehicleById(vehicleId);
    km = TextEditingController(
        text: (widget.service?.km ?? (v == null ? null : app.estimate(v).kmNow))
            ?.toString() ??
            '');
    place = TextEditingController(text: s?.place ?? '');
    placeInfo = TextEditingController(text: s?.placeInfo ?? '');
    note = TextEditingController(text: s?.note ?? '');
    items = [...?s?.items];
  }

  @override
  void dispose() {
    km.dispose();
    place.dispose();
    placeInfo.dispose();
    note.dispose();
    super.dispose();
  }

  double get total => items.fold(0.0, (s, e) => s + e.total);

  Future<void> _pickVehicle() async {
    final v = await pickVehicle(context);
    if (v == null) return;
    setState(() {
      vehicleId = v.id;
      final est = app.estimate(v).kmNow;
      if (km.text.isEmpty && est != null) km.text = est.toString();
    });
  }

  Future<void> _addItem() async {
    final v = app.vehicleById(vehicleId);
    if (v == null) {
      setState(() => error = 'Najpierw wybierz auto.');
      return;
    }
    final it = await Navigator.push<ServiceItem>(
      context,
      MaterialPageRoute(
          builder: (_) => ServiceItemPage(vehicle: v, serviceDate: date)),
    );
    if (it != null) setState(() => items.add(it));
  }

  Future<void> _editItem(int i) async {
    final v = app.vehicleById(vehicleId);
    if (v == null) return;
    final it = await Navigator.push<ServiceItem>(
      context,
      MaterialPageRoute(
          builder: (_) =>
              ServiceItemPage(vehicle: v, serviceDate: date, item: items[i])),
    );
    if (it != null) setState(() => items[i] = it);
  }

  void _save() {
    final v = app.vehicleById(vehicleId);
    if (v == null) {
      setState(() => error = 'Wybierz auto.');
      return;
    }
    if (items.isEmpty) {
      setState(() => error = 'Dodaj co najmniej jedną pozycję (część lub robociznę).');
      return;
    }
    final rec = ServiceRecord(
      id: widget.service?.id ?? app.newId('services'),
      vehicleId: v.id,
      date: fmtIso(date),
      km: parseKm(km.text),
      place: place.text.trim(),
      placeInfo: placeInfo.text.trim(),
      note: note.text.trim(),
      items: items,
    );
    app.saveService(rec);
    app.applyServiceEffects(v, rec);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final v = app.vehicleById(vehicleId);
    final editing = widget.service != null;
    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Edytuj serwis' : 'Nowy serwis')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Koszt usługi', style: t.textTheme.bodySmall),
                    Text(fmtMoney(total),
                        style: t.textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.check),
                label: const Text('Zapisz serwis'),
              ),
            ],
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PickField(
            label: '1. Auto',
            value: v == null ? null : '${v.plate} · ${v.title}',
            hint: 'Wybierz auto',
            onTap: editing ? null : _pickVehicle,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: DatePickField(
                  label: 'Data serwisu',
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
          TextField(
            controller: place,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
                labelText: '2. Serwis (nazwa / mechanik)'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: placeInfo,
            decoration: const InputDecoration(
                labelText: 'Adres / telefon serwisu (opcjonalnie)'),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: Text('3. Wykonane prace i części',
                    style: t.textTheme.titleMedium),
              ),
              FilledButton.tonalIcon(
                onPressed: _addItem,
                icon: const Icon(Icons.add),
                label: const Text('Dodaj'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'Dotknij „Dodaj”: wybierz kategorię (olej, filtr, robocizna, '
                'przegląd, UDT…), potem część z listy pasującej do auta i wpisz cenę.',
                style: t.textTheme.bodyMedium
                    ?.copyWith(color: t.colorScheme.onSurfaceVariant),
              ),
            ),
          for (var i = 0; i < items.length; i++)
            AppCard(
              margin: const EdgeInsets.symmetric(vertical: 4),
              child: ListTile(
                onTap: () => _editItem(i),
                title: Text(items[i].category,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: _itemSubtitle(context, items[i]),
                isThreeLine: true,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(fmtMoney(items[i].total),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    IconButton(
                      tooltip: 'Usuń pozycję',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => items.removeAt(i)),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          TextField(
            controller: note,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Uwagi do serwisu'),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(error!, style: TextStyle(color: t.colorScheme.error)),
            ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

// ================================================================ pozycja serwisu

/// Kategoria -> (dla części) lista części pasujących do auta w formie "Marka Numer".
class ServiceItemPage extends StatefulWidget {
  final Vehicle vehicle;
  final DateTime serviceDate;
  final ServiceItem? item;
  const ServiceItemPage({
    super.key,
    required this.vehicle,
    required this.serviceDate,
    this.item,
  });

  @override
  State<ServiceItemPage> createState() => _ServiceItemPageState();
}

class _ServiceItemPageState extends State<ServiceItemPage> {
  static const String _newPart = '__new';
  static const String _noPart = '__none';

  String category = '';
  String choice = _noPart; // id części z katalogu / _newPart / _noPart
  String brand = '';
  late final TextEditingController number, qty, price;
  DateTime? expiry;
  bool updateVehicle = true;
  bool saveToCatalog = true;
  String? error;

  bool get isLabor => category == kCatLabor;
  bool get isDoc => category == kCatInspection || category == kCatUdt;
  bool get isPart => category.isNotEmpty && !isLabor && !isDoc;

  List<Part> get catalog => app
      .partsOf(widget.vehicle.id)
      .where((p) => p.category.toLowerCase() == category.toLowerCase())
      .toList();

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    number = TextEditingController(text: it?.number ?? '');
    qty = TextEditingController(text: (it?.qty ?? 1).toString());
    price = TextEditingController(
        text: it == null || it.price == 0
            ? ''
            : it.price.toStringAsFixed(2).replaceAll('.', ','));
    if (it != null) {
      category = it.category;
      brand = it.brand;
      expiry = parseDate(it.expiry);
      updateVehicle = it.updateVehicle;
      if (isPart) {
        final match = catalog.where((p) =>
            p.brand.toLowerCase() == it.brand.toLowerCase() &&
            p.number.toLowerCase() == it.number.toLowerCase());
        if (match.isNotEmpty) {
          choice = match.first.id;
        } else if (it.brand.isNotEmpty || it.number.isNotEmpty) {
          choice = _newPart;
          saveToCatalog = false;
        }
      }
    }
  }

  @override
  void dispose() {
    number.dispose();
    qty.dispose();
    price.dispose();
    super.dispose();
  }

  Future<void> _pickCategory() async {
    final used = app
        .partsOf(widget.vehicle.id)
        .map((p) => p.category)
        .toSet()
        .toList();
    final cats = [...kSpecialCategories, ...app.categories];
    final r = await pickOrType(
      context,
      title: 'Kategoria pozycji',
      options: cats,
      selected: category,
      highlighted: used,
    );
    if (r == null) return;
    setState(() {
      category = r.value;
      brand = '';
      number.clear();
      choice = _noPart;
      expiry = null;
      if (isDoc) {
        expiry = addMonths(widget.serviceDate, 12);
      }
      if (isPart) {
        final c = catalog;
        choice = c.isEmpty ? _newPart : c.first.id;
        saveToCatalog = true;
      }
    });
    if (r.isNew) app.ensureCategory(r.value);
  }

  Future<void> _pickBrand() async {
    final r = await pickOrType(
      context,
      title: 'Marka części',
      options: app.brands,
      selected: brand,
    );
    if (r != null) setState(() => brand = r.value);
  }

  void _save() {
    if (category.isEmpty) {
      setState(() => error = 'Wybierz kategorię.');
      return;
    }
    final q = int.tryParse(qty.text.trim()) ?? 1;
    final p = parseMoney(price.text) ?? 0;
    if (q < 1) {
      setState(() => error = 'Ilość musi być co najmniej 1.');
      return;
    }

    String b = '';
    String n = '';
    var toCatalog = false;
    if (isLabor) {
      n = number.text.trim();
    } else if (isPart) {
      if (choice == _newPart) {
        b = brand;
        n = number.text.trim();
        if (b.isEmpty && n.isEmpty) {
          setState(() => error = 'Podaj markę i/lub numer części.');
          return;
        }
        toCatalog = saveToCatalog;
      } else if (choice != _noPart) {
        final part = app.parts.where((e) => e.id == choice);
        if (part.isNotEmpty) {
          b = part.first.brand;
          n = part.first.number;
        }
      }
    } else if (isDoc && expiry == null) {
      setState(() => error = 'Wybierz nowy termin ważności.');
      return;
    }

    Navigator.pop(
      context,
      ServiceItem(
        category: category,
        brand: b,
        number: n,
        qty: q,
        price: p,
        expiry: isDoc && expiry != null ? fmtIso(expiry!) : null,
        updateVehicle: updateVehicle,
        saveToCatalog: toCatalog,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final cur = category == kCatInspection
        ? widget.vehicle.docs['inspection']?.date
        : category == kCatUdt
            ? widget.vehicle.docs['udt']?.date
            : null;
    final unit = parseMoney(price.text) ?? 0;
    final q = int.tryParse(qty.text.trim()) ?? 1;

    return Scaffold(
      appBar: AppBar(title: Text(widget.item == null ? 'Nowa pozycja' : 'Edytuj pozycję')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PickField(
            label: 'Kategoria',
            value: category,
            hint: 'Wybierz (olej, filtr, robocizna, przegląd…)',
            onTap: _pickCategory,
          ),
          const SizedBox(height: 16),

          if (isLabor)
            TextField(
              controller: number,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                  labelText: 'Opis robocizny (opcjonalnie)'),
            ),

          if (isDoc) ...[
            DatePickField(
              label: 'Nowy termin ważności',
              value: expiry,
              onChanged: (d) => setState(() => expiry = d),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Zaktualizuj termin w danych auta'),
              subtitle: Text(cur == null
                  ? 'Auto nie ma jeszcze wpisanego tego terminu.'
                  : 'Obecnie w danych auta: ${fmtDate(cur)}'
                      '${expiry != null && !expiry!.isAfter(cur) ? '\n(nowy termin nie jest późniejszy — nie zostanie zmieniony)' : ''}'),
              value: updateVehicle,
              onChanged: (v) => setState(() => updateVehicle = v),
            ),
          ],

          if (isPart) ...[
            Text('Części pasujące do auta (${widget.vehicle.plate})',
                style: t.textTheme.titleSmall),
            const SizedBox(height: 4),
            for (final p in catalog)
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                value: p.id,
                groupValue: choice,
                title: PartLabel(brand: p.brand, number: p.number),
                subtitle: p.note.isEmpty ? null : Text(p.note),
                onChanged: (v) => setState(() => choice = v!),
              ),
            RadioListTile<String>(
              contentPadding: EdgeInsets.zero,
              value: _newPart,
              groupValue: choice,
              title: const Text('Inna część — dopisz'),
              subtitle: catalog.isEmpty
                  ? const Text('Brak zapisanych części w tej kategorii')
                  : null,
              onChanged: (v) => setState(() => choice = v!),
            ),
            if (choice == _newPart) ...[
              const SizedBox(height: 8),
              PickField(
                label: 'Marka',
                value: brand,
                hint: 'Wybierz z listy lub wpisz własną',
                onTap: _pickBrand,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: number,
                textCapitalization: TextCapitalization.characters,
                decoration:
                    const InputDecoration(labelText: 'Numer / model części'),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Zapisz w częściach tego auta'),
                value: saveToCatalog,
                onChanged: (v) => setState(() => saveToCatalog = v),
              ),
            ],
            RadioListTile<String>(
              contentPadding: EdgeInsets.zero,
              value: _noPart,
              groupValue: choice,
              title: const Text('Tylko kategoria (bez wskazania części)'),
              onChanged: (v) => setState(() => choice = v!),
            ),
          ],

          if (category.isNotEmpty) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                if (isPart)
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: qty,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(labelText: 'Ilość'),
                    ),
                  ),
                if (isPart) const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: price,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: isPart ? 'Cena za sztukę' : 'Cena',
                      suffixText: 'zł',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Pozycja razem: ${fmtMoney((isPart ? q : 1) * unit)}',
              style: t.textTheme.titleMedium,
            ),
          ],

          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(error!, style: TextStyle(color: t.colorScheme.error)),
            ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.check),
            label: const Text('Dodaj do serwisu'),
          ),
        ],
      ),
    );
  }
}

// ================================================================ szczegóły

class ServiceDetailPage extends StatelessWidget {
  final String serviceId;
  const ServiceDetailPage({super.key, required this.serviceId});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final s = app.serviceById(serviceId);
        final t = Theme.of(context);
        if (s == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.delete_outline,
              title: 'Serwis nie istnieje',
              text: 'Został usunięty.',
            ),
          );
        }
        final v = app.vehicleById(s.vehicleId);
        return Scaffold(
          appBar: AppBar(
            title: Text(fmtDate(s.dateTime)),
            actions: [
              IconButton(
                tooltip: 'Powtórz jako nowy serwis',
                icon: const Icon(Icons.copy_all_outlined),
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => ServiceFormPage(
                            vehicleId: s.vehicleId, template: s))),
              ),
              IconButton(
                tooltip: 'Edytuj',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => ServiceFormPage(
                            vehicleId: s.vehicleId, service: s))),
              ),
              IconButton(
                tooltip: 'Usuń',
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  final ok = await confirmDialog(
                      context, 'Usunąć serwis?', 'Wpis z ${fmtDate(s.dateTime)} zostanie usunięty.');
                  if (!ok || !context.mounted) return;
                  app.deleteService(s.id);
                  Navigator.pop(context);
                },
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (v != null)
                Row(children: [
                  PlateBadge(v.plate),
                  const SizedBox(width: 12),
                  Expanded(child: Text(v.title, style: t.textTheme.titleMedium)),
                ]),
              const SizedBox(height: 12),
              if (s.km != null)
                ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.speed),
                    title: Text(fmtKm(s.km!))),
              if (s.place.isNotEmpty || s.placeInfo.isNotEmpty)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.store_outlined),
                  title: Text(s.place.isEmpty ? 'Serwis' : s.place),
                  subtitle: s.placeInfo.isEmpty ? null : Text(s.placeInfo),
                ),
              const SectionHeader('Pozycje'),
              for (final it in s.items)
                AppCard(
                  child: ListTile(
                    title: Text(it.category,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: _itemSubtitle(context, it),
                    trailing: Text(fmtMoney(it.total),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              const Divider(height: 28),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Razem', style: t.textTheme.titleMedium),
                  Text(fmtMoney(s.total),
                      style: t.textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800)),
                ],
              ),
              if (s.note.isNotEmpty) ...[
                const SectionHeader('Uwagi'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(s.note),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}


// ================================================================ kafelek na listach

class ServiceTile extends StatelessWidget {
  final ServiceRecord s;
  final bool showVehicle;
  const ServiceTile(this.s, {super.key, this.showVehicle = true});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final v = app.vehicleById(s.vehicleId);
    final cats = s.items.map((e) => e.category).toSet().toList();
    return AppCard(
      onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => ServiceDetailPage(serviceId: s.id))),
      padding: const EdgeInsets.all(14),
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
                Text(
                    '${fmtDate(s.dateTime)}${s.place.isEmpty ? '' : '  ·  ${s.place}'}',
                    style: TextStyle(
                        color: p.text, fontSize: 15, fontWeight: FontWeight.w800)),
                if (showVehicle && v != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                        '${v.plate}${v.title.isEmpty ? '' : '  ·  ${v.title}'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.muted, fontSize: 12.5)),
                  ),
                const SizedBox(height: 6),
                Text(
                  [
                    if (s.km != null) fmtKm(s.km!),
                    cats.take(3).join(', ') + (cats.length > 3 ? '…' : ''),
                  ].where((e) => e.isNotEmpty).join('  ·  '),
                  style: TextStyle(color: p.muted, fontSize: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(fmtMoney(s.total),
              style: TextStyle(color: p.text, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}
