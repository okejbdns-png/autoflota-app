import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../data.dart';
import '../deadlines.dart';
import '../models.dart';
import '../util.dart';
import 'common.dart';

// ---------------------------------------------------------------- odnawianie

Future<void> showRenewSheet(BuildContext context, Vehicle v, String docKey) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _RenewSheet(vehicle: v, docKey: docKey),
  );
}

class _RenewSheet extends StatefulWidget {
  final Vehicle vehicle;
  final String docKey;
  const _RenewSheet({required this.vehicle, required this.docKey});

  @override
  State<_RenewSheet> createState() => _RenewSheetState();
}

class _RenewSheetState extends State<_RenewSheet> {
  late DateTime date;
  late final TextEditingController info;

  @override
  void initState() {
    super.initState();
    final cur = widget.vehicle.docs[widget.docKey];
    final old = cur?.date;
    final base = (old != null && !old.isBefore(today())) ? old : today();
    date = addMonths(base, 12);
    info = TextEditingController(text: cur?.info ?? '');
  }

  @override
  void dispose() {
    info.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = kDocLabels[widget.docKey] ?? widget.docKey;
    final cur = widget.vehicle.docs[widget.docKey];
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 0, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(cur == null ? 'Dodaj $label' : 'Odnów $label',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              '${widget.vehicle.plate} · ${widget.vehicle.title}'
              '${cur != null ? '\nObecny termin: ${fmtDate(cur.date)}' : ''}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            DatePickField(
              label: 'Nowy termin ważności',
              value: date,
              onChanged: (d) => setState(() => date = d ?? date),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: info,
              textCapitalization: TextCapitalization.sentences,
              decoration:
                  InputDecoration(labelText: kDocInfoLabels[widget.docKey]),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (cur != null)
                  TextButton.icon(
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Usuń (brak)'),
                    onPressed: () async {
                      final ok = await confirmDialog(
                        context,
                        'Usunąć $label?',
                        'Auto zostanie oznaczone jako niemające tego dokumentu. '
                            'Powiadomienia o nim przestaną przychodzić.',
                      );
                      if (!ok || !context.mounted) return;
                      app.updateVehicleFields(
                          widget.vehicle.id, {widget.docKey: FieldValue.delete()});
                      Navigator.pop(context);
                    },
                  ),
                const Spacer(),
                FilledButton.icon(
                  icon: const Icon(Icons.check),
                  label: const Text('Zapisz'),
                  onPressed: () {
                    app.updateVehicleFields(widget.vehicle.id, {
                      widget.docKey:
                          DocInfo(expiry: fmtIso(date), info: info.text.trim())
                              .toMap(),
                    });
                    final messenger = ScaffoldMessenger.of(context);
                    Navigator.pop(context);
                    messenger.hideCurrentSnackBar();
                    messenger.showSnackBar(SnackBar(
                        content: Text(
                            '$label ważne do ${fmtDate(date)} — zapisano.')));
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- przebieg

Future<void> showOdometerDialog(BuildContext context, Vehicle v) async {
  final est = app.estimate(v);
  final c = TextEditingController(
      text: (est.kmNow ?? v.odometer)?.toString() ?? '');
  final info = <String>[];
  if (est.lastKm != null) {
    info.add('Ostatni odczyt: ${fmtKm(est.lastKm!)}'
        '${est.lastDate != null ? ' (${fmtDate(est.lastDate)})' : ''}');
  }
  if (est.perYear != null) {
    info.add('Średnio rocznie: ${fmtKm(est.perYear!)} — ${est.source}');
  } else {
    info.add('Uzupełnij „średni przebieg roczny” w danych auta, '
        'a aplikacja będzie sama szacować przebieg.');
  }
  final res = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(est.estimated ? 'Potwierdź przebieg' : 'Aktualny przebieg'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (est.estimated)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: Text(
                  'Poniżej jest przebieg szacowany. Popraw go, jeśli znasz '
                  'dokładny, albo zatwierdź.'),
            ),
          TextField(
            controller: c,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration:
                const InputDecoration(labelText: 'Przebieg', suffixText: 'km'),
          ),
          const SizedBox(height: 12),
          Text(info.join('\n'), style: Theme.of(ctx).textTheme.bodySmall),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Anuluj')),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, parseKm(c.text)),
          child: const Text('Zapisz'),
        ),
      ],
    ),
  );
  c.dispose();
  if (res != null) {
    app.updateVehicleFields(
        v.id, {'odometer': res, 'odometerDate': fmtIso(today())});
  }
}

// ---------------------------------------------------------------- interwał

Future<ServiceInterval?> showIntervalSheet(BuildContext context, Vehicle v,
    {ServiceInterval? interval}) {
  return showModalBottomSheet<ServiceInterval>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _IntervalSheet(vehicle: v, interval: interval),
  );
}

class _IntervalSheet extends StatefulWidget {
  final Vehicle vehicle;
  final ServiceInterval? interval;
  const _IntervalSheet({required this.vehicle, this.interval});

  @override
  State<_IntervalSheet> createState() => _IntervalSheetState();
}

class _IntervalSheetState extends State<_IntervalSheet> {
  String name = '';
  late final TextEditingController km, months, lastKm;
  DateTime? lastDate;
  String? error;

  @override
  void initState() {
    super.initState();
    final iv = widget.interval;
    name = iv?.name ?? '';
    km = TextEditingController(text: iv?.km?.toString() ?? '');
    months = TextEditingController(text: iv?.months?.toString() ?? '');
    lastKm = TextEditingController(
        text: (iv?.lastKm ?? currentKm(widget.vehicle))?.toString() ?? '');
    lastDate = iv != null ? parseDate(iv.lastDate) : today();
  }

  @override
  void dispose() {
    km.dispose();
    months.dispose();
    lastKm.dispose();
    super.dispose();
  }

  Future<void> _pickName() async {
    final r = await pickOrType(
      context,
      title: 'Czego dotyczy interwał?',
      options: app.categories,
      selected: name,
    );
    if (r == null) return;
    if (r.isNew) app.ensureCategory(r.value);
    setState(() => name = r.value);
  }

  void _save() {
    final k = parseKm(km.text);
    final m = int.tryParse(months.text.trim());
    if (name.isEmpty) {
      setState(() => error = 'Wybierz, czego dotyczy interwał.');
      return;
    }
    if (k == null && m == null) {
      setState(() => error = 'Podaj interwał w km i/lub w miesiącach.');
      return;
    }
    Navigator.pop(
      context,
      ServiceInterval(
        id: widget.interval?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        name: name,
        km: k,
        months: m,
        lastKm: parseKm(lastKm.text),
        lastDate: lastDate == null ? null : fmtIso(lastDate!),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          16, 0, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.interval == null ? 'Nowy interwał' : 'Edytuj interwał',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Np. wymiana oleju co 15 000 km lub co 12 miesięcy — '
              'co nastąpi pierwsze. Zapis serwisu z tą kategorią '
              'automatycznie zaktualizuje interwał.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            PickField(label: 'Dotyczy', value: name, onTap: _pickName),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: km,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Co ile km', suffixText: 'km'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: months,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Co ile miesięcy', suffixText: 'mies.'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('Ostatnie wykonanie',
                style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: lastKm,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Przebieg', suffixText: 'km'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DatePickField(
                    label: 'Data',
                    value: lastDate,
                    clearable: true,
                    emptyHint: 'Brak',
                    onChanged: (d) => setState(() => lastDate = d),
                  ),
                ),
              ],
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                icon: const Icon(Icons.check),
                label: const Text('Zapisz'),
                onPressed: _save,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
