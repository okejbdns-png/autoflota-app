import 'package:flutter/material.dart';

import '../updater.dart';
import 'common.dart';
import 'theme.dart';

/// Uruchamia pobieranie i instalację nowej wersji.
Future<void> runUpdate(BuildContext context, UpdateInfo info) async {
  if (!await Updater.canInstall()) {
    if (!context.mounted) return;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Zezwól na instalację'),
        content: const Text(
            'Aby zaktualizować aplikację, Android musi pozwolić AutoFlota '
            'instalować aplikacje. Za chwilę otworzę ustawienia: włącz '
            '„Zezwalaj z tego źródła”, wróć do aplikacji i dotknij '
            '„Zaktualizuj” jeszcze raz.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Anuluj')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Otwórz ustawienia')),
        ],
      ),
    );
    if (go == true) await Updater.openInstallSettings();
    return;
  }

  if (!context.mounted) return;
  final progress = ValueNotifier<double?>(null);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => AlertDialog(
      title: const Text('Pobieranie aktualizacji'),
      content: ValueListenableBuilder<double?>(
        valueListenable: progress,
        builder: (_, v, __) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LinearProgressIndicator(value: v),
            const SizedBox(height: 10),
            Text(v == null ? 'Pobieranie…' : '${(v * 100).round()}%'),
          ],
        ),
      ),
    ),
  );
  try {
    await Updater.downloadAndInstall(info, (v) => progress.value = v);
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
  } catch (e) {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
      snack(context, 'Aktualizacja nie powiodła się: $e');
    }
  }
}

/// Baner "Dostępna nowa wersja" (pokazuje się tylko gdy jest aktualizacja).
class UpdateBanner extends StatelessWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UpdateInfo?>(
      valueListenable: Updater.pending,
      builder: (context, info, _) {
        if (info == null) return const SizedBox.shrink();
        final p = Pal.of(context);
        final primary = Theme.of(context).colorScheme.primary;
        return Container(
          margin: const EdgeInsets.only(top: 6, bottom: 4),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: primary.withOpacity(0.12),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: primary.withOpacity(0.5)),
          ),
          child: Row(
            children: [
              Icon(Icons.system_update, color: primary, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Dostępna nowa wersja',
                        style: TextStyle(
                            color: p.text, fontWeight: FontWeight.w800)),
                    Text(info.name,
                        style: TextStyle(color: p.muted, fontSize: 12.5)),
                  ],
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                onPressed: () => runUpdate(context, info),
                child: const Text('Zaktualizuj'),
              ),
            ],
          ),
        );
      },
    );
  }
}
