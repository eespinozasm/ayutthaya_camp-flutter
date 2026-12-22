import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import 'coach_tour.dart';
import 'dash_components.dart';
import 'dash_style.dart';

/// Un ítem de la barra inferior: un destino (pestaña) o, si [onTap] no es
/// null, una acción (p. ej. abrir el escáner QR) que nunca queda seleccionada.
class DashNavEntry {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  /// `id` con que el recorrido guiado ilumina este ítem.
  final String? tourId;

  const DashNavEntry({
    required this.icon,
    required this.label,
    this.onTap,
    this.tourId,
  });
}

/// Barra inferior flotante ("isla"): píldora suelta del borde con desenfoque
/// y todos los ítems repartidos por igual. Pensada para usarse como
/// `Scaffold.bottomNavigationBar` junto a `extendBody: true`, de modo que el
/// contenido pase por detrás.
class DashFloatingNav extends StatelessWidget {
  final List<DashNavEntry> items;

  /// Índice entre los DESTINOS: las acciones no cuentan.
  final int selectedIndex;

  /// Recibe el índice del destino tocado (sin contar las acciones).
  final ValueChanged<int> onSelect;

  const DashFloatingNav({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelect,
  });

  static const double islandHeight = 70;
  static const double _topFade = 12;

  /// Alto total que ocupa la barra (isla + margen inferior + difuminado
  /// superior) para un inset inferior dado.
  static double totalHeight(double bottomInset) =>
      islandHeight + _bottomMargin(bottomInset) + _topFade;

  static double _bottomMargin(double bottomInset) =>
      math.max(bottomInset - 6, 14).toDouble();

  List<Widget> _slots() {
    final slots = <Widget>[];
    var destino = 0;
    for (final item in items) {
      final accion = item.onTap;
      final indice = accion == null ? destino++ : -1;
      final tourId = item.tourId;
      final boton = DashNavItem(
        icon: item.icon,
        label: item.label,
        selected: accion == null && indice == selectedIndex,
        onTap: accion ?? () => onSelect(indice),
      );
      slots.add(
        Expanded(
          child: tourId == null ? boton : TourTarget(id: tourId, child: boton),
        ),
      );
    }
    return slots;
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context).bottom;

    return SizedBox(
      height: totalHeight(inset),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      DashColors.bg.withValues(alpha: 0),
                      DashColors.bg.withValues(alpha: 0.92),
                    ],
                    stops: const [0, 0.55],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: _bottomMargin(inset),
            height: islandHeight,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(islandHeight / 2),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFF1C1C1C).withValues(alpha: 0.82),
                    borderRadius: BorderRadius.circular(islandHeight / 2),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.10),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(children: _slots()),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
