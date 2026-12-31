import 'package:flutter/services.dart';

/// Wywołania natywnego kodu Androida (alerty na ekranie blokady).
/// Wszystkie metody są bezpieczne: brak odpowiedzi natywnej = wartość domyślna.
class NativeBridge {
  static const MethodChannel _ch = MethodChannel('autoflota/installer');

  static Future<bool> _bool(String m, [Object? args]) async {
    try {
      return (await _ch.invokeMethod<bool>(m, args)) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Czy aplikację uruchomiono (lub wyświetlono) przez alert pełnoekranowy.
  static Future<bool> alertLaunch() => _bool('alertLaunch');

  /// Zdejmuje czarną zasłonę, gdy ekran alertu jest już gotowy.
  static Future<void> alertReady() => _bool('alertReady');

  /// Zamyka aplikację, jeśli została otwarta tylko po to, by pokazać alert.
  static Future<void> finishAlert() => _bool('finishAlert');

  /// Kończy tryb alertu bez zamykania (użytkownik przechodzi do aplikacji).
  static Future<void> alertConsumed() => _bool('alertConsumed');

  /// Prosi o odblokowanie telefonu (na ekranie blokady).
  static Future<bool> unlock() async {
    try {
      return (await _ch.invokeMethod<bool>('unlock')) ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Czy Android pozwala na alerty na pełnym ekranie (Android 14+ wymaga zgody).
  static Future<bool> canFullScreen() async {
    try {
      return (await _ch.invokeMethod<bool>('canFullScreen')) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> fullScreenSettings() => _bool('fullScreenSettings');
}
