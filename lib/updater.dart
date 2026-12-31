import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app_config.dart';

class UpdateInfo {
  final int build;
  final String name;
  final String url;
  final String notes;
  const UpdateInfo({
    required this.build,
    required this.name,
    required this.url,
    required this.notes,
  });
}

/// Aktualizacje aplikacji: sprawdzanie najnowszego wydania na GitHubie,
/// pobranie pliku APK i uruchomienie systemowego instalatora.
/// Android zaakceptuje aktualizację tylko wtedy, gdy plik jest podpisany
/// tym samym kluczem co zainstalowana aplikacja.
class Updater {
  static const MethodChannel _ch = MethodChannel('autoflota/installer');

  /// Najnowsza dostępna wersja (null = brak nowszej / nie udało się sprawdzić).
  static final ValueNotifier<UpdateInfo?> pending = ValueNotifier(null);

  static Future<UpdateInfo?> check() async {
    if (kRepo.isEmpty) return null;
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    try {
      final req = await client
          .getUrl(Uri.parse('https://api.github.com/repos/$kRepo/releases/latest'));
      req.headers.set('Accept', 'application/vnd.github+json');
      req.headers.set('User-Agent', 'AutoFlota');
      final res = await req.close().timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) {
        await res.drain<void>();
        return null;
      }
      final body = await res.transform(utf8.decoder).join();
      final j = jsonDecode(body);
      if (j is! Map) return null;
      final tag = (j['tag_name'] ?? '').toString();
      final m = RegExp(r'(\d+)$').firstMatch(tag);
      final build = m == null ? 0 : int.parse(m.group(1)!);
      String? url;
      final assets = j['assets'];
      if (assets is List) {
        for (final a in assets) {
          if (a is Map && (a['name'] ?? '').toString().endsWith('.apk')) {
            url = a['browser_download_url']?.toString();
          }
        }
      }
      if (url == null || build <= kBuildNumber) return null;
      return UpdateInfo(
        build: build,
        name: (j['name'] ?? tag).toString(),
        url: url,
        notes: (j['body'] ?? '').toString(),
      );
    } catch (e) {
      debugPrint('Sprawdzanie aktualizacji: $e');
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static Future<UpdateInfo?> checkAndNotify() async {
    final i = await check();
    pending.value = i;
    return i;
  }

  static Future<bool> canInstall() async =>
      (await _ch.invokeMethod<bool>('canInstall')) ?? false;

  static Future<void> openInstallSettings() async {
    await _ch.invokeMethod<bool>('installSettings');
  }

  /// Pobiera APK (z postępem 0..1) i uruchamia instalator systemu.
  static Future<void> downloadAndInstall(
    UpdateInfo u,
    void Function(double?) onProgress,
  ) async {
    final dir = await _ch.invokeMethod<String>('cacheDir');
    if (dir == null) throw 'Brak dostępu do pamięci podręcznej.';
    final file = File('$dir/update.apk');
    if (await file.exists()) await file.delete();

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final req = await client.getUrl(Uri.parse(u.url));
      req.headers.set('User-Agent', 'AutoFlota');
      final res = await req.close();
      if (res.statusCode != 200) {
        throw 'Serwer zwrócił kod ${res.statusCode}.';
      }
      final total = res.contentLength;
      var got = 0;
      final sink = file.openWrite();
      try {
        await for (final chunk in res) {
          sink.add(chunk);
          got += chunk.length;
          onProgress(total > 0 ? got / total : null);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
    } finally {
      client.close(force: true);
    }
    await _ch.invokeMethod<bool>('install', {'path': file.path});
  }
}
