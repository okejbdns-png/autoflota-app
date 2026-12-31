import 'package:flutter/material.dart';

import '../data.dart';
import '../models.dart';
import 'common.dart';

/// Dodawanie / edycja części pasującej do auta:
/// auto -> kategoria (lista lub własna) -> marka (lista lub własna) -> numer -> uwagi
class PartFormPage extends StatefulWidget {
  final String? vehicleId;
  final Part? part;
  const PartFormPage({super.key, this.vehicleId, this.part});

  @override
  State<PartFormPage> createState() => _PartFormPageState();
}

class _PartFormPageState extends State<PartFormPage> {
  String? vehicleId;
  String category = '';
  String brand = '';
  late final TextEditingController number, note;
  String? error;

  @override
  void initState() {
    super.initState();
    final p = widget.part;
    vehicleId = p?.vehicleId ?? widget.vehicleId;
    category = p?.category ?? '';
    brand = p?.brand ?? '';
    number = TextEditingController(text: p?.number ?? '');
    note = TextEditingController(text: p?.note ?? '');
  }

  @override
  void dispose() {
    number.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> _pickVehicle() async {
    final v = await pickVehicle(context);
    if (v != null) setState(() => vehicleId = v.id);
  }

  Future<void> _pickCategory() async {
    final r = await pickOrType(
      context,
      title: 'Kategoria części',
      options: app.categories,
      selected: category,
    );
    if (r != null) setState(() => category = r.value);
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
    if (vehicleId == null) {
      setState(() => error = 'Wybierz auto.');
      return;
    }
    if (category.isEmpty) {
      setState(() => error = 'Wybierz kategorię części.');
      return;
    }
    if (brand.isEmpty && number.text.trim().isEmpty) {
      setState(() => error = 'Podaj markę i/lub numer części.');
      return;
    }
    final p = Part(
      id: widget.part?.id ?? app.newId('parts'),
      vehicleId: vehicleId!,
      category: category,
      brand: brand,
      number: number.text.trim(),
      note: note.text.trim(),
    );
    app.ensureCategory(category);
    app.ensureBrand(brand);
    app.savePart(p);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final v = app.vehicleById(vehicleId);
    final editing = widget.part != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edytuj część' : 'Nowa część'),
        actions: [
          if (editing)
            IconButton(
              tooltip: 'Usuń',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                final ok = await confirmDialog(
                    context, 'Usunąć część?', widget.part!.label);
                if (!ok || !context.mounted) return;
                app.deletePart(widget.part!.id);
                Navigator.pop(context);
              },
            ),
        ],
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
          PickField(
            label: '2. Kategoria (np. filtr oleju, olej)',
            value: category,
            hint: 'Wybierz z listy lub wpisz własną',
            onTap: _pickCategory,
          ),
          const SizedBox(height: 14),
          PickField(
            label: '3. Marka części',
            value: brand,
            hint: 'Wybierz z listy lub wpisz własną',
            onTap: _pickBrand,
          ),
          const SizedBox(height: 14),
          TextField(
            controller: number,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: '4. Numer / model części',
              hintText: 'np. HU 7008 z',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: note,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: '5. Uwagi'),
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
            label: const Text('Zapisz część'),
          ),
        ],
      ),
    );
  }
}
