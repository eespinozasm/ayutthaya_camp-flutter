import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'admin_home_logic.dart';

/// Héroe naranja "HOY · EN VIVO": asistencias del día sobre la capacidad,
/// anillo de ocupación y una fila de vidrio con clases, nuevos alumnos e
/// ingresos.
class AdminHomeHero extends StatelessWidget {
  final AdminHomeData data;

  const AdminHomeHero({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final pct = ocupacionPorcentaje(data.asistenciasHoy, data.capacidadHoy);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFF7A1A), Color(0xFFE85A0A), Color(0xFFA8400C)],
          stops: [0, 0.52, 1],
        ),
        boxShadow: [
          BoxShadow(
            color: DashColors.orange.withValues(alpha: 0.24),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _StripesPainter(Colors.black.withValues(alpha: 0.10)),
              ),
            ),
            Positioned(
              right: -60,
              top: -44,
              child: Opacity(
                opacity: 0.14,
                child: ClipOval(
                  child: Image.asset(
                    'assets/images/canvas.jpeg',
                    width: 230,
                    height: 230,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _LivePill(text: 'HOY · EN VIVO'),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text.rich(
                                TextSpan(
                                  text: '${data.asistenciasHoy}',
                                  style: dashDisplay(
                                    size: 78,
                                    height: 0.86,
                                  ).copyWith(shadows: _bigShadow),
                                  children: [
                                    TextSpan(
                                      text: '/${data.capacidadHoy}',
                                      style: dashDisplay(
                                        size: 30,
                                        weight: FontWeight.w700,
                                        color: Colors.white.withValues(
                                          alpha: 0.7,
                                        ),
                                        height: 0.86,
                                      ),
                                    ),
                                  ],
                                ),
                                maxLines: 1,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'asistencias hoy',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withValues(alpha: 0.88),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      _OccupancyRing(percent: pct, fraction: data.ocupacion),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _GlassStats(data: data),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final _bigShadow = [
  Shadow(
    color: Colors.black.withValues(alpha: 0.25),
    blurRadius: 18,
    offset: const Offset(0, 4),
  ),
];

class _LivePill extends StatelessWidget {
  final String text;

  const _LivePill({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.32),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.white.withValues(alpha: 0.3),
                  spreadRadius: 3,
                ),
              ],
            ),
          ),
          const SizedBox(width: 9),
          Text(
            text,
            style: dashDisplay(
              size: 12.5,
              weight: FontWeight.w700,
              letterSpacing: 2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Anillo de 92 px con el porcentaje de ocupación al centro.
class _OccupancyRing extends StatelessWidget {
  final int percent;
  final double fraction;

  const _OccupancyRing({required this.percent, required this.fraction});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 92,
      height: 92,
      child: CustomPaint(
        painter: _RingPainter(fraction),
        child: Center(
          child: SizedBox(
            width: 66,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '$percent%',
                    style: dashDisplay(size: 28, height: 1),
                  ),
                ),
                const SizedBox(height: 1),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'OCUPACIÓN',
                    style: dashDisplay(
                      size: 10.5,
                      weight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.85),
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double fraction;

  _RingPainter(this.fraction);

  static const _grosor = 9.0;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radio = size.width / 2;

    // Pista oscura completa + disco interior.
    canvas.drawCircle(
      center,
      radio,
      Paint()..color = Colors.black.withValues(alpha: 0.26),
    );

    // Progreso en blanco, desde arriba en sentido horario.
    final f = fraction.isNaN ? 0.0 : fraction.clamp(0.0, 1.0);
    if (f > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radio - _grosor / 2),
        -math.pi / 2,
        2 * math.pi * f,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _grosor
          ..color = Colors.white,
      );
    }

    canvas.drawCircle(
      center,
      radio - _grosor,
      Paint()..color = const Color(0xFFC94E08),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.fraction != fraction;
}

/// Fila de vidrio con tres datos separados por una línea fina.
class _GlassStats extends StatelessWidget {
  final AdminHomeData data;

  const _GlassStats({required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.28),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          _Stat(
            value: '${data.clasesCompletadas}/${data.clasesTotales}',
            label: 'clases',
          ),
          const _StatDivider(),
          _Stat(value: '${data.nuevosAlumnos}', label: 'nuevos alumnos'),
          const _StatDivider(),
          _Stat(
            value: formatClpCorto(data.ingresos),
            label: 'ingresos del mes',
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;

  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value, style: dashDisplay(size: 25)),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 34,
      color: Colors.white.withValues(alpha: 0.2),
    );
  }
}

/// Rayas diagonales sutiles (guiño a las franjas del tigre).
class _StripesPainter extends CustomPainter {
  final Color color;

  _StripesPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final diag = math.sqrt(size.width * size.width + size.height * size.height);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(0.38);
    for (var x = -diag; x < diag; x += 34) {
      canvas.drawRect(Rect.fromLTWH(x, -diag, 12, diag * 2), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StripesPainter old) => old.color != color;
}
