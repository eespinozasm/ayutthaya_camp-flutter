import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import 'dash_components.dart';
import 'dash_style.dart';

/// Un destino de la barra inferior.
class DashNavEntry {
  final IconData icon;
  final String label;

  const DashNavEntry({required this.icon, required this.label});
}

/// Barra inferior flotante ("isla"): píldora suelta del borde con desenfoque
/// y, opcionalmente, un botón central (QR) que sobresale. Pensada para usarse
/// como `Scaffold.bottomNavigationBar` junto a `extendBody: true`, de modo que
/// el contenido pase por detrás.
class DashFloatingNav extends StatelessWidget {
  final List<DashNavEntry> items;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  /// Si no es null aparece el botón central y reparte los destinos a ambos
  /// lados (mitad izquierda, mitad derecha).
  final VoidCallback? onCenterTap;
  final IconData centerIcon;
  final String centerLabel;

  const DashFloatingNav({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelect,
    this.onCenterTap,
    this.centerIcon = Icons.qr_code_scanner_rounded,
    this.centerLabel = 'Escanear código QR',
  });

  static const double islandHeight = 70;
  static const double _fabSize = 62;
  static const double _fabOverhang = 24;

  /// Alto total que ocupa la barra (isla + margen inferior + saliente del
  /// botón central) para un inset inferior dado.
  static double totalHeight(double bottomInset, {bool withCenter = false}) =>
      islandHeight +
      _bottomMargin(bottomInset) +
      (withCenter ? _fabOverhang : 12);

  static double _bottomMargin(double bottomInset) =>
      math.max(bottomInset - 6, 14).toDouble();

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context).bottom;
    final margin = _bottomMargin(inset);
    final hasCenter = onCenterTap != null;

    final split = hasCenter ? (items.length / 2).ceil() : items.length;
    Widget slot(int i) => Expanded(
      child: DashNavItem(
        icon: items[i].icon,
        label: items[i].label,
        selected: i == selectedIndex,
        onTap: () => onSelect(i),
      ),
    );

    return SizedBox(
      height: totalHeight(inset, withCenter: hasCenter),
      child: Stack(
        clipBehavior: Clip.none,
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
            bottom: margin,
            height: islandHeight,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(islandHeight / 2),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(
                            0xFF1C1C1C,
                          ).withValues(alpha: 0.82),
                          borderRadius: BorderRadius.circular(islandHeight / 2),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.10),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.6),
                              blurRadius: 40,
                              offset: const Offset(0, 18),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Row(
                            children: [
                              for (var i = 0; i < split; i++) slot(i),
                              if (hasCenter) ...[
                                const SizedBox(width: _fabSize + 16),
                                for (var i = split; i < items.length; i++)
                                  slot(i),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (hasCenter)
                  Positioned(
                    top: -_fabOverhang + 2,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Semantics(
                        button: true,
                        label: centerLabel,
                        child: GestureDetector(
                          onTap: onCenterTap,
                          child: Container(
                            width: _fabSize,
                            height: _fabSize,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [Color(0xFFFF7A1A), Color(0xFFF0600A)],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: DashColors.bg.withValues(alpha: 0.9),
                                  spreadRadius: 5,
                                ),
                                BoxShadow(
                                  color: DashColors.orange.withValues(
                                    alpha: 0.5,
                                  ),
                                  blurRadius: 26,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Icon(
                              centerIcon,
                              size: 30,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
