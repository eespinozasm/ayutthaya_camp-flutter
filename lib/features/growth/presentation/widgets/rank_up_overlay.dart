import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/services/ranking_service.dart';
import '../../../schedules/models/publico_clase.dart';
import '../growth_tiers.dart';

/// Celebración de subida de rango. Mostrar con [RankUpOverlay.mostrar];
/// el caller persiste el visto al cerrarse (en cualquier forma de cierre).
class RankUpOverlay extends StatefulWidget {
  final MuayThaiRank rango;
  final SexoAlumno? sexo;

  const RankUpOverlay({super.key, required this.rango, this.sexo});

  static Future<void> mostrar(
    BuildContext context,
    MuayThaiRank rango, {
    SexoAlumno? sexo,
  }) {
    return showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Subida de rango',
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (_, __, ___) => RankUpOverlay(rango: rango, sexo: sexo),
      transitionBuilder: (_, anim, __, child) =>
          FadeTransition(opacity: anim, child: child),
    );
  }

  @override
  State<RankUpOverlay> createState() => _RankUpOverlayState();
}

class _RankUpOverlayState extends State<RankUpOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

  late final Animation<double> _destello = CurvedAnimation(
    parent: _ctrl,
    curve: Curves.easeOutCubic,
  );

  late final Animation<double> _escalaTitulo = CurvedAnimation(
    parent: _ctrl,
    curve: const Interval(0.3, 1, curve: Curves.elasticOut),
  );

  @override
  void initState() {
    super.initState();
    HapticFeedback.heavyImpact();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tier = tierParaRango(widget.rango.index);
    return Material(
      color: Colors.black,
      child: SafeArea(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) => Stack(
            alignment: Alignment.center,
            children: [
              // Destello radial que se expande al entrar.
              Container(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 0.4 + _destello.value * 0.7,
                    colors: [
                      tier.color.withValues(alpha: 0.4 * _destello.value),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(child: Center(child: tier.ilustracion(height: 380, sexo: widget.sexo))),
                  Transform.scale(
                    scale: 0.6 + 0.4 * _escalaTitulo.value,
                    child: Column(
                      children: [
                        Icon(
                          Icons.arrow_upward_rounded,
                          color: tier.color,
                          size: 34,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.rango.nombre.toUpperCase(),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 40,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 5,
                            color: Colors.white,
                            shadows: [
                              Shadow(
                                color: tier.color.withValues(alpha: 0.95),
                                blurRadius: 24,
                              ),
                              Shadow(
                                color: tier.color.withValues(alpha: 0.5),
                                blurRadius: 60,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 36),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 32),
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: tier.color,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 36,
                          vertical: 14,
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text(
                        'Continuar mi camino',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
