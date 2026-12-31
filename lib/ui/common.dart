import 'package:flutter/material.dart';

import '../data.dart';
import '../deadlines.dart';
import '../models.dart';
import '../util.dart';
import 'theme.dart';

// ---------------------------------------------------------------- pomocnicze

Color sevColor(BuildContext c, Severity s) => Pal.of(c).sev(s);

void snack(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

Future<bool> confirmDialog(
  BuildContext context,
  String title,
  String text, {
  String yes = 'Usuń',
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(text),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Anuluj')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true), child: Text(yes)),
      ],
    ),
  );
  return r ?? false;
}

IconData docIcon(String key) {
  switch (key) {
    case 'oc':
      return Icons.shield_outlined;
    case 'ac':
      return Icons.verified_user_outlined;
    case 'inspection':
      return Icons.event_available_outlined;
    case 'udt':
      return Icons.engineering_outlined;
  }
  return Icons.build_outlined;
}

Color docColor(String key) {
  switch (key) {
    case 'oc':
      return const Color(0xFF4C8DFF);
    case 'ac':
      return const Color(0xFFA78BFA);
    case 'inspection':
      return const Color(0xFF34D399);
    case 'udt':
      return const Color(0xFFFFA24C);
  }
  return const Color(0xFF94A3B8);
}

IconData sevIcon(Severity s) {
  switch (s) {
    case Severity.ok:
      return Icons.check_circle_outline;
    case Severity.soon:
    case Severity.urgent:
      return Icons.schedule;
    case Severity.overdue:
      return Icons.warning_amber_rounded;
  }
}

/// Tekst plakietki dokumentu: "Do 2027-04-10" / "12 dni (…)" / "Po terminie …".
String docPillText(Deadline d) {
  final date = fmtDate(d.date);
  final left = d.daysLeft ?? 0;
  switch (d.sev) {
    case Severity.ok:
      return 'Do $date';
    case Severity.overdue:
      return 'Po terminie ${-left} ${-left == 1 ? 'dzień' : 'dni'} ($date)';
    case Severity.soon:
    case Severity.urgent:
      if (left == 0) return 'Dziś ($date)';
      if (left == 1) return '1 dzień ($date)';
      return '$left dni ($date)';
  }
}

// ---------------------------------------------------------------- drobne

class StatusChip extends StatelessWidget {
  final Severity sev;
  final String text;
  const StatusChip({super.key, required this.sev, required this.text});

  @override
  Widget build(BuildContext context) =>
      Pill(color: sevColor(context, sev), text: text, icon: sevIcon(sev));
}

/// Tablica rejestracyjna z niebieskim paskiem UE.
class PlateBadge extends StatelessWidget {
  final String plate;
  final double size;
  const PlateBadge(this.plate, {super.key, this.size = 16});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFF1B2437), width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            color: const Color(0xFF1D4ED8),
            padding: EdgeInsets.symmetric(horizontal: size * 0.32, vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.star, size: size * 0.5, color: const Color(0xFFFFD43B)),
                Text('PL',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: size * 0.55,
                        height: 1.1,
                        fontWeight: FontWeight.w800)),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: size * 0.6, vertical: 3),
            child: Text(
              plate.isEmpty ? '—' : plate,
              style: TextStyle(
                color: const Color(0xFF0B1220),
                fontSize: size,
                fontFamily: 'monospace',
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionHeader(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(text.toUpperCase(),
                style: TextStyle(
                    color: p.muted,
                    fontSize: 12,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w800)),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;
  final Widget? action;
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: p.card,
                shape: BoxShape.circle,
                border: Border.all(color: p.border),
              ),
              child: Icon(icon, size: 40, color: p.muted),
            ),
            const SizedBox(height: 16),
            Text(title,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: p.text, fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(text,
                textAlign: TextAlign.center,
                style: TextStyle(color: p.muted, height: 1.35)),
            if (action != null) ...[const SizedBox(height: 18), action!],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- karty

/// Karta pojedynczego terminu (dokument lub interwał serwisowy).
class DeadlineCard extends StatelessWidget {
  final Deadline d;
  final bool showVehicle;
  final VoidCallback? onTap;
  final Widget? action;
  const DeadlineCard({
    super.key,
    required this.d,
    this.showVehicle = true,
    this.onTap,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final c = p.sev(d.sev);
    final hot = d.sev == Severity.overdue || d.sev == Severity.urgent;
    final icon = d.kind == 'doc' ? docIcon(d.key) : Icons.build_outlined;
    final col = d.kind == 'doc'
        ? docColor(d.key)
        : Theme.of(context).colorScheme.primary;
    return AppCard(
      onTap: onTap,
      borderColor: hot ? c.withOpacity(0.5) : null,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: col.withOpacity(0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: col),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d.title,
                    style: TextStyle(
                        color: p.text,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)),
                if (showVehicle)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '${d.vehicle.plate}${d.vehicle.title.isEmpty ? '' : '  ·  ${d.vehicle.title}'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.muted, fontSize: 12.5),
                    ),
                  ),
                const SizedBox(height: 8),
                Pill(
                  color: c,
                  icon: sevIcon(d.sev),
                  text: d.kind == 'doc' ? docPillText(d) : d.whenText,
                ),
                const SizedBox(height: 6),
                Text(d.detail, style: TextStyle(color: p.muted, fontSize: 12)),
              ],
            ),
          ),
          if (action != null) ...[const SizedBox(width: 8), action!],
        ],
      ),
    );
  }
}

String _sprawy(int n) {
  final m10 = n % 10;
  final m100 = n % 100;
  if (n == 1) return 'pilną lub przeterminowaną sprawę';
  if (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14)) {
    return 'pilne lub przeterminowane sprawy';
  }
  return 'pilnych lub przeterminowanych spraw';
}

/// Czerwony baner ostrzegawczy z przyciskiem przejścia do odnawiania.
class AlertBanner extends StatelessWidget {
  final List<Deadline> items;
  final VoidCallback? onTap;
  const AlertBanner({super.key, required this.items, this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final red = p.overdue;
    final names =
        items.take(3).map((d) => '${d.vehicle.plate} (${d.title})').join(', ');
    final more = items.length > 3 ? ' i ${items.length - 3} więcej' : '';
    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: red.withOpacity(p.dark ? 0.10 : 0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: red.withOpacity(0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: red.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.warning_amber_rounded, color: red),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        'Uwaga! Wykryto ${items.length} ${_sprawy(items.length)} we flocie',
                        style: TextStyle(
                            color: red,
                            fontWeight: FontWeight.w800,
                            fontSize: 15)),
                    const SizedBox(height: 3),
                    Text('Dotyczy: $names$more',
                        style: TextStyle(
                            color: p.dark
                                ? const Color(0xFFFFB4BD)
                                : const Color(0xFF8C1523),
                            fontSize: 12.5)),
                  ],
                ),
              ),
            ],
          ),
          if (onTap != null) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: red),
                onPressed: onTap,
                icon: const Icon(Icons.arrow_forward, size: 18),
                label: const Text('Centrum Odnowień'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- pola

class PickField extends StatelessWidget {
  final String label;
  final String? value;
  final String hint;
  final VoidCallback? onTap;
  final IconData icon;
  const PickField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.hint = 'Wybierz…',
    this.icon = Icons.arrow_drop_down,
  });

  @override
  Widget build(BuildContext context) {
    final has = value != null && value!.isNotEmpty;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: Icon(icon),
          enabled: onTap != null,
        ),
        child: Text(
          has ? value! : hint,
          style: has
              ? null
              : TextStyle(color: Theme.of(context).colorScheme.outline),
        ),
      ),
    );
  }
}

Future<DateTime?> pickDate(
  BuildContext context, {
  DateTime? initial,
  DateTime? first,
  DateTime? last,
}) {
  return showDatePicker(
    context: context,
    initialDate: initial ?? today(),
    firstDate: first ?? DateTime(1990),
    lastDate: last ?? DateTime(2100),
    helpText: 'Wybierz datę',
    cancelText: 'Anuluj',
    confirmText: 'OK',
  );
}

class DatePickField extends StatelessWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final bool clearable;
  final String emptyHint;
  const DatePickField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.clearable = false,
    this.emptyHint = 'Brak (nie dotyczy)',
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        final d = await pickDate(context, initial: value);
        if (d != null) onChanged(d);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: clearable && value != null
              ? IconButton(
                  icon: const Icon(Icons.clear),
                  tooltip: 'Wyczyść',
                  onPressed: () => onChanged(null))
              : const Icon(Icons.calendar_month),
        ),
        child: Text(
          value == null ? emptyHint : fmtDate(value),
          style: value == null
              ? TextStyle(color: Theme.of(context).colorScheme.outline)
              : null,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- wybierajki

class PickResult {
  final String value;
  final bool isNew;
  const PickResult(this.value, this.isNew);
}

/// Lista do wyboru z wyszukiwaniem i możliwością dopisania własnej pozycji.
Future<PickResult?> pickOrType(
  BuildContext context, {
  required String title,
  required List<String> options,
  String? selected,
  List<String> highlighted = const [],
}) {
  return showModalBottomSheet<PickResult>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _PickSheet(
      title: title,
      options: options,
      selected: selected,
      highlighted: highlighted,
    ),
  );
}

class _PickSheet extends StatefulWidget {
  final String title;
  final List<String> options;
  final String? selected;
  final List<String> highlighted;
  const _PickSheet({
    required this.title,
    required this.options,
    required this.selected,
    required this.highlighted,
  });

  @override
  State<_PickSheet> createState() => _PickSheetState();
}

class _PickSheetState extends State<_PickSheet> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    final ql = q.trim().toLowerCase();
    final filtered =
        widget.options.where((o) => o.toLowerCase().contains(ql)).toList();
    final exact = widget.options.any((o) => o.toLowerCase() == ql);
    final primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: h * 0.78,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(widget.title,
                    style: Theme.of(context).textTheme.titleLarge),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Szukaj lub wpisz własną…',
                ),
                onChanged: (v) => setState(() => q = v),
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  if (ql.isNotEmpty && !exact)
                    ListTile(
                      leading: Icon(Icons.add_circle, color: primary),
                      title: Text('Dodaj własną: „${q.trim()}”'),
                      onTap: () =>
                          Navigator.pop(context, PickResult(q.trim(), true)),
                    ),
                  for (final o in filtered)
                    ListTile(
                      title: Text(o),
                      leading: widget.highlighted.contains(o)
                          ? Icon(Icons.circle, size: 10, color: primary)
                          : const SizedBox(width: 10),
                      trailing:
                          o == widget.selected ? const Icon(Icons.check) : null,
                      onTap: () => Navigator.pop(context, PickResult(o, false)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wybór pojazdu z listy (jeśli jest jeden - zwraca go od razu).
Future<Vehicle?> pickVehicle(BuildContext context) async {
  if (app.vehicles.isEmpty) {
    snack(context, 'Najpierw dodaj pojazd.');
    return null;
  }
  if (app.vehicles.length == 1) return app.vehicles.first;
  return showModalBottomSheet<Vehicle>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('Wybierz auto',
                style: Theme.of(ctx).textTheme.titleLarge),
          ),
          for (final v in app.vehicles)
            ListTile(
              leading: PlateBadge(v.plate, size: 12),
              title: Text(v.title.isEmpty ? v.plate : v.title,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: v.year == null ? null : Text('${v.year} r.'),
              onTap: () => Navigator.pop(ctx, v),
            ),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------- część: marka i numer

/// Marka jako kolorowa plakietka, numer osobno czcionką o stałej szerokości
/// - dzięki temu jedno nie zlewa się z drugim.
class PartLabel extends StatelessWidget {
  final String brand;
  final String number;
  final double size;
  const PartLabel({
    super.key,
    required this.brand,
    required this.number,
    this.size = 15,
  });

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    final brandText = Color.lerp(primary, Colors.white, p.dark ? 0.5 : 0.0)!;
    if (brand.isEmpty && number.isEmpty) {
      return Text('(bez numeru)', style: TextStyle(color: p.muted, fontSize: size));
    }
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 4,
      children: [
        if (brand.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: primary.withOpacity(0.16),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: primary.withOpacity(0.5)),
            ),
            child: Text(brand,
                style: TextStyle(
                    color: brandText,
                    fontWeight: FontWeight.w800,
                    fontSize: size - 1.5)),
          ),
        if (number.isNotEmpty)
          Text(number,
              style: TextStyle(
                  color: p.text,
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w600,
                  fontSize: size,
                  letterSpacing: 0.5)),
      ],
    );
  }
}

// ---------------------------------------------------------------- filtr z listy

class FilterPick {
  final String? value; // null = "wszystkie"
  const FilterPick(this.value);
}

/// Lista opcji filtra z licznikami; zwraca null, gdy użytkownik zamknął okno.
Future<FilterPick?> pickFilter(
  BuildContext context, {
  required String title,
  required Map<String, int> options,
  String? selected,
  String allLabel = 'Wszystkie',
}) {
  return showModalBottomSheet<FilterPick>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final h = MediaQuery.of(ctx).size.height;
      final primary = Theme.of(ctx).colorScheme.primary;
      return SizedBox(
        height: h * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(title, style: Theme.of(ctx).textTheme.titleLarge),
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  ListTile(
                    leading: Icon(Icons.clear_all, color: primary),
                    title: Text(allLabel,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    trailing: selected == null ? const Icon(Icons.check) : null,
                    onTap: () => Navigator.pop(ctx, const FilterPick(null)),
                  ),
                  for (final e in options.entries)
                    ListTile(
                      title: Text(e.key),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${e.value}',
                              style: TextStyle(
                                  color: Pal.of(ctx).muted,
                                  fontWeight: FontWeight.w700)),
                          if (e.key == selected) ...[
                            const SizedBox(width: 10),
                            const Icon(Icons.check),
                          ],
                        ],
                      ),
                      onTap: () => Navigator.pop(ctx, FilterPick(e.key)),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}
