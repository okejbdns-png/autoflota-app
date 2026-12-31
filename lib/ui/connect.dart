import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data.dart';
import '../firebase_setup.dart';
import 'common.dart';
import 'theme.dart';

String randomFamilyKey() {
  const chars =
      'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';
  final r = Random.secure();
  return List.generate(36, (_) => chars[r.nextInt(chars.length)]).join();
}

/// Pierwsze uruchomienie: jednorazowe wpisanie klucza rodziny (bez logowania).
class ConnectPage extends StatefulWidget {
  const ConnectPage({super.key});

  @override
  State<ConnectPage> createState() => _ConnectPageState();
}

class _ConnectPageState extends State<ConnectPage> {
  final _c = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final d = await Clipboard.getData(Clipboard.kTextPlain);
    if (d?.text != null) setState(() => _c.text = d!.text!.trim());
  }

  Future<void> _connect() async {
    setState(() {
      busy = true;
      error = null;
    });
    final err = await app.connect(_c.text);
    if (!mounted) return;
    setState(() {
      busy = false;
      error = err;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 24),
            Center(
              child: Container(
                width: 76,
                height: 76,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      primary,
                      Color.lerp(primary, const Color(0xFF7C3AED), 0.55)!,
                    ],
                  ),
                ),
                child: const Text('AF',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w900)),
              ),
            ),
            const SizedBox(height: 20),
            Text('Połącz z rodziną',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: p.text, fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
              'Wpisz klucz rodziny — to jednorazowe „hasło”, dzięki któremu '
              'telefon widzi wspólne dane. Nie ma logowania ani kont.',
              textAlign: TextAlign.center,
              style: TextStyle(color: p.muted, height: 1.4),
            ),
            const SizedBox(height: 28),
            TextField(
              controller: _c,
              autocorrect: false,
              enableSuggestions: false,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Klucz rodziny',
                suffixIcon: IconButton(
                  tooltip: 'Wklej ze schowka',
                  icon: const Icon(Icons.content_paste),
                  onPressed: _paste,
                ),
              ),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: busy ? null : _connect,
              icon: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.link),
              label: Text(busy ? 'Łączenie…' : 'Połącz'),
            ),
            const SizedBox(height: 32),
            AppCard(
              margin: EdgeInsets.zero,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Skąd wziąć klucz?',
                      style: TextStyle(
                          color: p.text, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(
                    'Masz już dane w aplikacji? Użyj tego samego klucza, '
                    'który był w pliku family_key.txt, albo skopiuj go na '
                    'działającym telefonie: Ustawienia → Klucz rodziny → Kopiuj.',
                    style: TextStyle(color: p.muted, fontSize: 12.5, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  Text('Zaczynasz od zera?',
                      style: TextStyle(
                          color: p.text, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(
                    'Wygeneruj nowy losowy klucz, a następnie dodaj go w '
                    'regułach Firebase (instrukcja w pliku INSTRUKCJA.md), '
                    'zanim klikniesz „Połącz”.',
                    style: TextStyle(color: p.muted, fontSize: 12.5, height: 1.4),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _c.text = randomFamilyKey()),
                    icon: const Icon(Icons.casino_outlined),
                    label: const Text('Wygeneruj nowy klucz'),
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
