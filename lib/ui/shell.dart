import 'package:flutter/material.dart';

import '../alerts.dart';
import '../data.dart';
import '../deadlines.dart';
import 'common.dart';
import 'fleet.dart';
import 'parts.dart';
import 'parts_page.dart';
import 'renew.dart';
import 'services.dart';
import 'services_page.dart';
import 'settings.dart';
import 'theme.dart';
import 'vehicles.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    app.addListener(_maybe);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybe());
  }

  @override
  void dispose() {
    app.removeListener(_maybe);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _maybe();
  }

  /// Duży alert o pilnych terminach (jeśli włączony i niepotwierdzony dziś).
  void _maybe() {
    if (app.loaded) AlertCenter.check();
  }

  Widget? _fab(BuildContext context, int index) {
    switch (index) {
      case 0:
        return FloatingActionButton.extended(
          icon: const Icon(Icons.add),
          label: const Text('Dodaj samochód'),
          onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const VehicleFormPage())),
        );
      case 2:
        return FloatingActionButton.extended(
          icon: const Icon(Icons.add),
          label: const Text('Dodaj część'),
          onPressed: () async {
            final v = await pickVehicle(context);
            if (v == null || !context.mounted) return;
            Navigator.push(context,
                MaterialPageRoute(builder: (_) => PartFormPage(vehicleId: v.id)));
          },
        );
      case 3:
        return FloatingActionButton.extended(
          icon: const Icon(Icons.add),
          label: const Text('Dodaj serwis'),
          onPressed: () async {
            final v = await pickVehicle(context);
            if (v == null || !context.mounted) return;
            Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => ServiceFormPage(vehicleId: v.id)));
          },
        );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) {
        final urgent = computeDeadlines(app.vehicles)
            .where((d) => d.sev == Severity.urgent || d.sev == Severity.overdue)
            .length;
        return ValueListenableBuilder<int>(
          valueListenable: shellTab,
          builder: (context, index, _) => Scaffold(
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  AppHeader(urgent: urgent),
                  Expanded(
                    child: IndexedStack(
                      index: index,
                      children: const [
                        FleetPage(),
                        RenewPage(),
                        PartsPage(),
                        ServicesPage(),
                        SettingsPage(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            floatingActionButton: _fab(context, index),
            bottomNavigationBar: NavigationBar(
              selectedIndex: index,
              onDestinationSelected: (i) => shellTab.value = i,
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.directions_car_outlined),
                  selectedIcon: Icon(Icons.directions_car),
                  label: 'Flota',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: urgent > 0,
                    label: Text('$urgent'),
                    child: const Icon(Icons.schedule),
                  ),
                  label: 'Terminy',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.inventory_2_outlined),
                  selectedIcon: Icon(Icons.inventory_2),
                  label: 'Części',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.build_outlined),
                  selectedIcon: Icon(Icons.build),
                  label: 'Serwis',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings),
                  label: 'Ustawienia',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ================================================================ nagłówek

class AppHeader extends StatelessWidget {
  final int urgent;
  const AppHeader({super.key, required this.urgent});

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final primary = Theme.of(context).colorScheme.primary;

    String status;
    Color sc;
    if (app.syncError != null) {
      status = 'Błąd synchronizacji';
      sc = p.overdue;
    } else if (!app.loaded) {
      status = 'Łączenie…';
      sc = p.muted;
    } else if (app.fromCache) {
      status = 'Offline';
      sc = p.soon;
    } else if (app.hasPending) {
      status = 'Zapisywanie…';
      sc = p.soon;
    } else {
      status = 'Online';
      sc = p.ok;
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      decoration: BoxDecoration(
        color: p.bg,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [primary, Color.lerp(primary, const Color(0xFF7C3AED), 0.55)!],
              ),
              boxShadow: [
                BoxShadow(
                    color: primary.withOpacity(0.35),
                    blurRadius: 12,
                    offset: const Offset(0, 4)),
              ],
            ),
            child: const Text('AF',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                    letterSpacing: 0.5)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text('AutoFlota',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: p.text,
                              fontSize: 20,
                              fontWeight: FontWeight.w900)),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: primary.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: primary.withOpacity(0.6)),
                      ),
                      child: Text('RODZINA',
                          style: TextStyle(
                              color: primary,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5)),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                GestureDetector(
                  onTap: () => snack(
                      context,
                      app.syncError != null
                          ? 'Błąd synchronizacji: ${app.syncError}'
                          : 'Status: $status'),
                  child: Row(
                    children: [
                      Icon(Icons.groups_outlined, size: 14, color: p.muted),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text('Flota Rodzinna',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: p.text,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 7,
                        height: 7,
                        decoration:
                            BoxDecoration(color: sc, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 4),
                      Text(status, style: TextStyle(color: sc, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _RoundBtn(
            icon: Icons.add,
            filled: true,
            tooltip: 'Dodaj',
            onTap: () => showAddMenu(context),
          ),
          const SizedBox(width: 8),
          _RoundBtn(
            icon: Icons.notifications_none,
            tooltip: 'Pilne terminy',
            badge: urgent,
            onTap: () => shellTab.value = 1,
          ),
          const SizedBox(width: 8),
          _RoundBtn(
            icon: p.dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            tooltip: 'Zmień motyw',
            onTap: () =>
                app.setTheme(p.dark ? ThemeMode.light : ThemeMode.dark),
          ),
        ],
      ),
    );
  }
}

class _RoundBtn extends StatelessWidget {
  final IconData icon;
  final bool filled;
  final int badge;
  final String tooltip;
  final VoidCallback onTap;
  const _RoundBtn({
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.filled = false,
    this.badge = 0,
  });

  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    final r = BorderRadius.circular(12);
    Widget ic = Icon(icon, size: 21, color: filled ? Colors.white : p.text);
    if (badge > 0) {
      ic = Badge(label: Text('$badge'), child: ic);
    }
    return Tooltip(
      message: tooltip,
      child: Material(
        color: filled ? primary : p.card,
        borderRadius: r,
        child: InkWell(
          borderRadius: r,
          onTap: onTap,
          child: Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: r,
              border: Border.all(color: filled ? primary : p.border),
            ),
            child: ic,
          ),
        ),
      ),
    );
  }
}
