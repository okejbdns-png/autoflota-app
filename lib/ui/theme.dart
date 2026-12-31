import 'package:flutter/material.dart';

import '../deadlines.dart';

/// Paleta aplikacji (ciemny granat + niebieski akcent, jak we wzorze).
class Pal {
  final bool dark;
  const Pal(this.dark);

  static Pal of(BuildContext c) =>
      Pal(Theme.of(c).brightness == Brightness.dark);

  Color get bg => dark ? const Color(0xFF0A0F1E) : const Color(0xFFF1F4FA);
  Color get card => dark ? const Color(0xFF141C2D) : const Color(0xFFFFFFFF);
  Color get tile => dark ? const Color(0xFF0E1525) : const Color(0xFFEEF2F8);
  Color get border => dark ? const Color(0x1FFFFFFF) : const Color(0xFFDCE2EE);
  Color get text => dark ? const Color(0xFFF1F5FB) : const Color(0xFF0F1626);
  Color get muted => dark ? const Color(0xFF8A97B0) : const Color(0xFF5B6880);

  Color get ok => dark ? const Color(0xFF34D399) : const Color(0xFF0F9D6B);
  Color get soon => dark ? const Color(0xFFF5B83D) : const Color(0xFFB27600);
  Color get urgent => dark ? const Color(0xFFFF8A4C) : const Color(0xFFD1480B);
  Color get overdue => dark ? const Color(0xFFFF5468) : const Color(0xFFC62335);

  Color sev(Severity s) {
    switch (s) {
      case Severity.ok:
        return ok;
      case Severity.soon:
        return soon;
      case Severity.urgent:
        return urgent;
      case Severity.overdue:
        return overdue;
    }
  }
}

ThemeData buildTheme(Brightness b, Color accent) {
  final p = Pal(b == Brightness.dark);
  final base = ColorScheme.fromSeed(seedColor: accent, brightness: b);
  final scheme = base.copyWith(
    primary: accent,
    onPrimary: Colors.white,
    surface: p.bg,
    onSurface: p.text,
    onSurfaceVariant: p.muted,
    outline: p.muted.withOpacity(0.6),
    outlineVariant: p.border,
    surfaceContainerLowest: p.bg,
    surfaceContainerLow: p.card,
    surfaceContainer: p.card,
    surfaceContainerHigh: p.card,
    surfaceContainerHighest: p.tile,
    secondaryContainer:
        p.dark ? const Color(0xFF212B42) : const Color(0xFFE2E9F6),
    onSecondaryContainer: p.text,
    error: p.overdue,
    errorContainer:
        p.dark ? const Color(0xFF3A1019) : const Color(0xFFFDE4E7),
    onErrorContainer:
        p.dark ? const Color(0xFFFFB4BD) : const Color(0xFF8C1523),
  );

  OutlineInputBorder ob(Color c, [double w = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c, width: w),
      );

  final btnShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.bg,
    appBarTheme: AppBarTheme(
      backgroundColor: p.bg,
      foregroundColor: p.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
          color: p.text, fontSize: 20, fontWeight: FontWeight.w700),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.tile,
      border: ob(p.border),
      enabledBorder: ob(p.border),
      focusedBorder: ob(accent, 1.6),
      errorBorder: ob(p.overdue),
      focusedErrorBorder: ob(p.overdue, 1.6),
      disabledBorder: ob(p.border),
      labelStyle: TextStyle(color: p.muted),
      hintStyle: TextStyle(color: p.muted),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: btnShape,
        minimumSize: const Size(0, 46),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: btnShape,
        minimumSize: const Size(0, 46),
        side: BorderSide(color: p.border),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: accent.withOpacity(0.18),
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: s.contains(WidgetState.selected) ? accent : p.muted,
          )),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? accent : p.muted,
          )),
    ),
    dividerTheme: DividerThemeData(color: p.border, space: 1),
    popupMenuTheme: PopupMenuThemeData(
      color: p.card,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: p.border),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.card,
      modalBackgroundColor: p.card,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.dark ? const Color(0xFF263149) : const Color(0xFF1B2437),
      contentTextStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

// ---------------------------------------------------------------- elementy

/// Karta z delikatną ramką (zastępuje Material Card).
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry margin;
  final EdgeInsetsGeometry? padding;
  final Color? color;
  final Color? borderColor;
  final VoidCallback? onTap;
  final Clip clipBehavior;

  const AppCard({
    super.key,
    required this.child,
    this.margin = const EdgeInsets.symmetric(vertical: 4),
    this.padding,
    this.color,
    this.borderColor,
    this.onTap,
    this.clipBehavior = Clip.antiAlias,
  });

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final r = BorderRadius.circular(20);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: color ?? p.card,
        borderRadius: r,
        border: Border.all(color: borderColor ?? p.border),
      ),
      clipBehavior: clipBehavior,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: padding != null
              ? Padding(padding: padding!, child: child)
              : child,
        ),
      ),
    );
  }
}

/// Ciemny kafelek z ikoną, etykietą i wartością.
class StatTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? color;
  final VoidCallback? onTap;
  const StatTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final r = BorderRadius.circular(14);
    return Material(
      color: p.tile,
      borderRadius: r,
      child: InkWell(
        borderRadius: r,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(icon, size: 22, color: color ?? Theme.of(context).colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: p.muted)),
                    const SizedBox(height: 2),
                    Text(value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: p.text)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kolorowa plakietka (status terminu itp.).
class Pill extends StatelessWidget {
  final Color color;
  final String text;
  final IconData? icon;
  const Pill({super.key, required this.color, required this.text, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.13),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(text,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: color, fontWeight: FontWeight.w700, fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}

/// Przycisk filtra w kształcie pigułki.
class ChoicePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  const ChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    final fg = selected ? Colors.white : p.text;
    return Material(
      color: selected ? primary : p.tile,
      shape: StadiumBorder(
          side: BorderSide(color: selected ? primary : p.border)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: fg),
                const SizedBox(width: 6),
              ],
              Text(label,
                  style: TextStyle(
                      color: fg, fontWeight: FontWeight.w600, fontSize: 13)),
            ],
          ),
        ),
      ),
    );
  }
}
