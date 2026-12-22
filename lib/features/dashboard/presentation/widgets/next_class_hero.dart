import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../bookings/models/booking.dart';
import '../../domain/dashboard_logic.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';

/// Tarjeta principal del inicio: la clase que toca (hoy o la próxima) con su
/// acción de confirmación, o una invitación a agendar si no hay ninguna.
class NextClassHero extends StatefulWidget {
  /// Clase a mostrar. Null = no hay ninguna agendada.
  final Booking? booking;
  final bool esHoy;
  final bool esPrimeraClaseDelDia;

  /// El alumno aún no tiene clases asistidas ni agendadas.
  final bool primeraVez;
  final VoidCallback onConfirm;
  final VoidCallback onAgendar;

  const NextClassHero({
    super.key,
    required this.booking,
    required this.esHoy,
    required this.esPrimeraClaseDelDia,
    required this.primeraVez,
    required this.onConfirm,
    required this.onAgendar,
  });

  @override
  State<NextClassHero> createState() => _NextClassHeroState();
}

class _NextClassHeroState extends State<NextClassHero> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // Refresca la cuenta regresiva y el estado de la ventana de confirmación.
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.booking;
    return b == null ? _buildVacio() : _buildClase(b);
  }

  // ---------------------------------------------------------------------------
  // Con clase
  // ---------------------------------------------------------------------------
  Widget _buildClase(Booking b) {
    final now = DateTime.now();
    final inicio = b.classStartDateTime;
    final pill = widget.esHoy
        ? (inicio.isAfter(now)
              ? 'HOY · EN ${cuentaRegresiva(inicio.difference(now))}'
              : 'HOY · AHORA')
        : 'PRÓXIMA · ${etiquetaFecha(b.classDate, now)}';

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
              right: -46,
              top: -30,
              child: Opacity(
                opacity: 0.16,
                child: ClipOval(
                  child: Image.asset(
                    'assets/images/canvas.jpeg',
                    width: 230,
                    height: 230,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Pill(text: pill),
                  const SizedBox(height: 12),
                  Text.rich(
                    TextSpan(
                      text: horaCorta(b.scheduleTime),
                      style: dashDisplay(size: 68, height: 0.86),
                      children: [
                        TextSpan(
                          text: '  HRS',
                          style: dashDisplay(
                            size: 20,
                            weight: FontWeight.w700,
                            color: Colors.white.withValues(alpha: 0.85),
                            letterSpacing: 1.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Flexible(
                        child: Text(
                          b.scheduleType.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: dashDisplay(
                            size: 22,
                            weight: FontWeight.w700,
                            letterSpacing: 0.9,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          b.instructor,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.white.withValues(alpha: 0.88),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _buildAccion(b),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccion(Booking b) {
    if (!widget.esHoy) {
      return const _GlassRow(
        icon: Icons.event_available_rounded,
        text: 'Podrás confirmar tu asistencia ese día',
      );
    }

    final esPrimera = widget.esPrimeraClaseDelDia;
    final confirmada = b.userConfirmedAttendance;
    final puedeConfirmar = b.canConfirmAttendance(
      esPrimeraClaseDelDia: esPrimera,
    );
    final antesDeVentana =
        !confirmada &&
        b.status == BookingStatus.confirmed &&
        !puedeConfirmar &&
        !b.missedConfirmationWindow(esPrimeraClaseDelDia: esPrimera);

    if (puedeConfirmar) {
      return SizedBox(
        width: double.infinity,
        height: 42,
        child: ElevatedButton.icon(
          onPressed: widget.onConfirm,
          icon: const Icon(Icons.check_rounded, size: 20),
          label: const Text(
            'Confirmar asistencia',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: const Color(0xFFD94E05),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      );
    }

    if (antesDeVentana) {
      final abre = b.confirmationOpensAt();
      final hora =
          '${abre.hour.toString().padLeft(2, '0')}:${abre.minute.toString().padLeft(2, '0')}';
      return _GlassRow(
        icon: Icons.lock_outline_rounded,
        text: 'Disponible desde las $hora',
      );
    }

    return _GlassRow(
      icon: confirmada
          ? Icons.check_circle_rounded
          : Icons.info_outline_rounded,
      text: b.getConfirmationStatusText(esPrimeraClaseDelDia: esPrimera),
    );
  }

  // ---------------------------------------------------------------------------
  // Sin clases
  // ---------------------------------------------------------------------------
  Widget _buildVacio() {
    final titulo = widget.primeraVez
        ? [
            const TextSpan(text: 'TU CAMINO '),
            TextSpan(
              text: 'COMIENZA',
              style: TextStyle(color: DashColors.orange),
            ),
            const TextSpan(text: '\nCON LA PRIMERA CLASE'),
          ]
        : [
            const TextSpan(text: 'AGENDA TU\n'),
            TextSpan(
              text: 'PRÓXIMA CLASE',
              style: TextStyle(color: DashColors.orange),
            ),
          ];
    final sub = widget.primeraVez
        ? 'Reserva tu lugar y empieza a subir de rango.'
        : 'Cada clase te acerca al siguiente rango.';

    return CustomPaint(
      foregroundPainter: _DashedBorderPainter(
        DashColors.orange.withValues(alpha: 0.55),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1E1E1E), Color(0xFF141414)],
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _StripesPainter(
                    DashColors.orange.withValues(alpha: 0.05),
                  ),
                ),
              ),
              Positioned(
                right: -46,
                top: -30,
                child: Opacity(
                  opacity: 0.10,
                  child: ClipOval(
                    child: Image.asset(
                      'assets/images/canvas.jpeg',
                      width: 230,
                      height: 230,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Pill(text: 'SIN PRÓXIMA CLASE', tint: true),
                    const SizedBox(height: 12),
                    Text.rich(
                      TextSpan(
                        children: titulo,
                        style: dashDisplay(size: 32, height: 1),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      sub,
                      style: TextStyle(fontSize: 14, color: DashColors.muted),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: ElevatedButton.icon(
                        onPressed: widget.onAgendar,
                        icon: const Icon(Icons.add_rounded, size: 22),
                        label: Text(
                          'AGENDAR CLASE',
                          style: dashDisplay(
                            size: 17,
                            weight: FontWeight.w800,
                            letterSpacing: 2.2,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: DashColors.orange,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shadowColor: DashColors.orange,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                    ),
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

class _Pill extends StatelessWidget {
  final String text;
  final bool tint;

  const _Pill({required this.text, this.tint = false});

  @override
  Widget build(BuildContext context) {
    final fg = tint ? DashColors.orangeSoft : Colors.white;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
      decoration: BoxDecoration(
        color: tint
            ? DashColors.orange.withValues(alpha: 0.14)
            : Colors.black.withValues(alpha: 0.32),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: tint ? DashColors.orange : Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: (tint ? DashColors.orange : Colors.white).withValues(
                    alpha: 0.28,
                  ),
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
              color: fg,
              letterSpacing: 2,
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _GlassRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.30),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 19, color: Colors.white),
          const SizedBox(width: 9),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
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

class _DashedBorderPainter extends CustomPainter {
  final Color color;

  _DashedBorderPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(26)),
      );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = color;
    for (final metric in path.computeMetrics()) {
      var d = 0.0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
        d += 10;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) => old.color != color;
}
