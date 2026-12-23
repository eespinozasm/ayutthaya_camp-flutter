import 'package:flutter/material.dart';

import '../../../../core/config/feature_flags.dart';
import '../../../../core/ui/dash_nav.dart';
import '../../../../core/ui/dash_style.dart';
import '../../../onboarding/onboarding_host.dart';
import '../../../onboarding/onboarding_tours.dart';
import 'dashboard_page.dart';
import 'agendar_page.dart';
import 'mis_clases_page.dart';
import 'pagos_page.dart';
import 'qr_checkin_page.dart';

class _NavTab {
  final String id;
  final IconData icon;
  final String label;
  final String? tourId;
  final WidgetBuilder pageBuilder;

  const _NavTab({
    required this.id,
    required this.icon,
    required this.label,
    this.tourId,
    required this.pageBuilder,
  });
}

class MainNavBar extends StatefulWidget {
  const MainNavBar({super.key});

  @override
  State<MainNavBar> createState() => _MainNavBarState();
}

class _MainNavBarState extends State<MainNavBar> {
  int _selectedIndex = 0;

  // Los tabs ocultos por feature flag no se eliminan del código: al poner
  // su flag en true vuelven a aparecer y los índices se recalculan solos
  // porque siempre se trabaja sobre la lista filtrada.
  List<_NavTab> _visibleTabs() {
    return [
      if (FeatureFlags.showInicioTab)
        _NavTab(
          id: 'inicio',
          icon: Icons.home_rounded,
          label: 'Inicio',
          pageBuilder: (_) => DashboardPage(
            onNavigateToPagos: () => _selectTabById('pagos'),
            onNavigateToAgendar: () => _selectTabById('agendar'),
            onNavigateToMisClases: () => _selectTabById('mis_clases'),
          ),
        ),
      if (FeatureFlags.showAgendarTab)
        _NavTab(
          id: 'agendar',
          icon: Icons.calendar_month_rounded,
          label: 'Agendar',
          tourId: TourIds.agendar,
          pageBuilder: (_) => const AgendarPage(),
        ),
      if (FeatureFlags.showMisClasesTab)
        _NavTab(
          id: 'mis_clases',
          icon: Icons.fitness_center,
          label: 'Mis Clases',
          tourId: TourIds.misClases,
          pageBuilder: (_) => const MisClasesPage(),
        ),
      if (FeatureFlags.showPagosTab)
        _NavTab(
          id: 'pagos',
          icon: Icons.payments_rounded,
          label: 'Pagos',
          tourId: TourIds.pagos,
          pageBuilder: (_) => const PagosPage(),
        ),
    ];
  }

  void _selectTabById(String id) {
    final tabs = _visibleTabs();
    final index = tabs.indexWhere((tab) => tab.id == id);
    if (index == -1) return; // Tab oculto por feature flag: no navegar.
    setState(() {
      _selectedIndex = index;
    });
  }

  Future<void> _onQRPressed() async {
    // QRCheckInPage escanea el QR del gimnasio y registra la asistencia
    // (antes se abría el escáner "pelado" y el resultado solo mostraba un
    // snackbar, sin registrar nada).
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const QRCheckInPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _visibleTabs();
    final selectedIndex = _selectedIndex.clamp(0, tabs.length - 1);
    final currentPage = tabs[selectedIndex].pageBuilder(context);

    final items = [
      for (final tab in tabs)
        DashNavEntry(icon: tab.icon, label: tab.label, tourId: tab.tourId),
    ];
    // En web no hay check-in QR (ver FeatureFlags). El escáner no es una
    // pestaña sino una acción: va al centro de la fila.
    if (FeatureFlags.enableQrCheckIn) {
      items.insert(
        (tabs.length / 2).ceil(),
        DashNavEntry(
          icon: Icons.qr_code_scanner_rounded,
          label: 'Escanear',
          tourId: TourIds.escanear,
          onTap: _onQRPressed,
        ),
      );
    }

    return OnboardingHost(
      tour: OnboardingTour.alumno,
      irAlInicio: () => _selectTabById('inicio'),
      child: Scaffold(
        backgroundColor: DashColors.bg,
        // El contenido pasa por detrás de la isla flotante.
        extendBody: true,
        body: currentPage,
        bottomNavigationBar: DashFloatingNav(
          items: items,
          selectedIndex: selectedIndex,
          onSelect: (index) => setState(() => _selectedIndex = index),
        ),
      ),
    );
  }
}
