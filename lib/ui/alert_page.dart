import 'package:flutter/material.dart';

import '../alerts.dart';
import '../data.dart';
import '../deadlines.dart';
import '../native_bridge.dart';
import 'common.dart';
import 'theme.dart';

/// Pełnoekranowy alert o pilnych terminach (także nad ekranem blokady).
class AlertPage extends StatefulWidget {
  final List<Deadline> items;
  final bool launched; // uruchomiony z powiadomienia pełnoekranowego
  const AlertPage({super.key, required this.items, required this.launched});

  @override
  State<AlertPage> createState() => _AlertPageState();
}

class _AlertPageState extends State<AlertPage> {
  bool busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.launched) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future<void>.delayed(
            const Duration(milliseconds: 150), NativeBridge.alertReady);
      });
    }
  }

  Future<void> _ok() async {
    if (busy) return;
    setState(() => busy = true);
    await AlertCenter.ackToday();
    await NativeBridge.finishAlert();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _snooze() async {
    if (busy) return;
    setState(() => busy = true);
    await AlertCenter.snooze();
    await NativeBridge.finishAlert();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _open() async {
    if (busy) return;
    setState(() => busy = true);
    final ok = await NativeBridge.unlock();
    if (!ok) {
      if (mounted) setState(() => busy = false);
      return;
    }
    await NativeBridge.alertConsumed();
    await AlertCenter.ackToday();
    shellTab.value = 1;
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final red = p.overdue;
    final snoozeAt = AlertCenter.snoozeTime(app.reminder);
    final hh = snoozeAt.hour.toString().padLeft(2, '0');
    final mm = snoozeAt.minute.toString().padLeft(2, '0');
    final n = widget.items.length;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: p.bg,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
            child: Column(
              children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: red.withOpacity(0.15),
                    shape: BoxShape.circle,
                    border: Border.all(color: red.withOpacity(0.5), width: 2),
                  ),
                  child: Icon(Icons.warning_amber_rounded, color: red, size: 46),
                ),
                const SizedBox(height: 16),
                Text('Pilne terminy we flocie',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: p.text, fontSize: 24, fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text(
                  n == 1 ? '1 sprawa wymaga uwagi' : '$n spraw wymaga uwagi',
                  style: TextStyle(color: p.muted),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: ListView(
                    children: [
                      for (final d in widget.items) DeadlineCard(d: d),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 54)),
                    onPressed: busy ? null : _ok,
                    icon: const Icon(Icons.check),
                    label: const Text('OK, widzę', style: TextStyle(fontSize: 16)),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
                    onPressed: busy ? null : _snooze,
                    icon: const Icon(Icons.snooze),
                    label: Text('Przypomnij później ($hh:$mm)'),
                  ),
                ),
                TextButton(
                  onPressed: busy ? null : _open,
                  child: const Text('Otwórz aplikację'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
