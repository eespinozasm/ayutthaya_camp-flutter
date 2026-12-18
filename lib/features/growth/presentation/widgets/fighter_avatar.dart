import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../growth_tiers.dart';

/// Avatar protagonista de Mi Camino: ilustración recortada del tier con
/// rebote de guardia (squash & stretch anclado a los pies), sombra elíptica
/// inversa, balanceo lateral, aura fija detrás (gradiente radial + pulso),
/// brasas ascendentes y arco de progreso en la base.
///
/// Todo son Transform/opacity sobre la imagen: lo resuelve la GPU. El widget
/// se desmonta al cambiar de tab (MainNavBar reconstruye la página), así que
/// los controllers mueren solos; en background Flutter pausa los tickers.
class FighterAvatar extends StatefulWidget {
  final GrowthTier tier;

  /// Progreso hacia la próxima división, 0..1.
  final double progreso;
  final double height;

  const FighterAvatar({
    super.key,
    required this.tier,
    required this.progreso,
    this.height = 340,
  });

  @override
  State<FighterAvatar> createState() => _FighterAvatarState();
}

class _FighterAvatarState extends State<FighterAvatar>
    with TickerProviderStateMixin {
  /// Altura normalizada en el apex del salto (1.0 = amplitud base del tier).
  static const _apex = 1.12;

  late final AnimationController _rebote = AnimationController(
    vsync: this,
    duration: widget.tier.periodoRebote,
  )..repeat();

  late final AnimationController _balanceo = AnimationController(
    vsync: this,
    duration: widget.tier.periodoBalanceo,
  )..repeat(reverse: true);

  // Fases del ciclo validado en el mockup:
  // contacto (squash) → impulso → apex (stretch→neutro) → caída → contacto.
  late final Animation<double> _altura = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(begin: 0.0, end: -1.0)
          .chain(CurveTween(curve: Curves.easeOut)),
      weight: 38,
    ),
    TweenSequenceItem(
      tween: Tween(begin: -1.0, end: -_apex)
          .chain(CurveTween(curve: Curves.easeInOut)),
      weight: 14,
    ),
    TweenSequenceItem(
      tween: Tween(begin: -_apex, end: 0.0)
          .chain(CurveTween(curve: Curves.easeIn)),
      weight: 36,
    ),
    TweenSequenceItem(tween: ConstantTween(0.0), weight: 12),
  ]).animate(_rebote);

  late final Animation<double> _escalaY = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0.965, end: 1.025), weight: 38),
    TweenSequenceItem(tween: Tween(begin: 1.025, end: 1.0), weight: 14),
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.99), weight: 36),
    TweenSequenceItem(tween: Tween(begin: 0.99, end: 0.965), weight: 12),
  ]).animate(_rebote);

  @override
  void didUpdateWidget(FighterAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tier != widget.tier) {
      _rebote.duration = widget.tier.periodoRebote;
      _balanceo.duration = widget.tier.periodoBalanceo;
      _rebote.repeat();
      _balanceo.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _rebote.dispose();
    _balanceo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tier = widget.tier;
    final alto = widget.height;
    final anchoEscena = alto * 0.95;

    return SizedBox(
      height: alto + 40,
      width: anchoEscena,
      child: AnimatedBuilder(
        animation: Listenable.merge([_rebote, _balanceo]),
        builder: (context, _) {
          final yNorm = -_altura.value; // 0 (suelo) .. _apex
          final dy = _altura.value * tier.amplitudRebote;
          final escalaY = _escalaY.value;
          final escalaX = 1 + (1 - escalaY); // volumen ~constante
          final balanceoRad =
              (_balanceo.value * 2 - 1) * tier.gradosBalanceo * math.pi / 180;
          // Pulso lento del aura a partir del balanceo (sin 3er controller).
          final pulso = 0.85 + 0.3 * _balanceo.value;

          return Stack(
            alignment: Alignment.bottomCenter,
            clipBehavior: Clip.none,
            children: [
              // Aura fija detrás (no rebota con el personaje).
              Positioned(
                bottom: 10,
                child: Opacity(
                  opacity: (0.55 * pulso).clamp(0.0, 1.0),
                  child: Container(
                    width: anchoEscena * 0.88,
                    height: alto * 0.92,
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(0, 0.25),
                        radius: 0.62,
                        colors: [
                          tier.color.withValues(alpha: 0.55),
                          tier.color.withValues(alpha: 0.20),
                          tier.color.withValues(alpha: 0.0),
                        ],
                        stops: const [0.0, 0.45, 1.0],
                      ),
                    ),
                  ),
                ),
              ),

              // Brasas ascendentes.
              Positioned.fill(
                child: CustomPaint(
                  painter: _EmbersPainter(
                    color: tier.color,
                    cantidad: tier.brasas,
                    t: _rebote.value,
                    tLento: _balanceo.value,
                  ),
                ),
              ),

              // Arco de progreso + sombra elíptica en la base.
              Positioned(
                bottom: 0,
                child: CustomPaint(
                  size: Size(anchoEscena * 0.56, 34),
                  painter: _BasePainter(
                    color: tier.color,
                    progreso: widget.progreso,
                    // La sombra se achica al subir y crece al caer.
                    escalaSombra: 1 - 0.20 * (yNorm / _apex),
                  ),
                ),
              ),

              // Luchador: balanceo > rebote > squash&stretch (origen: pies).
              Positioned(
                bottom: 14,
                child: Transform.rotate(
                  angle: balanceoRad,
                  alignment: Alignment.bottomCenter,
                  child: Transform.translate(
                    offset: Offset(0, dy),
                    child: Transform.scale(
                      scaleX: escalaX,
                      scaleY: escalaY,
                      alignment: Alignment.bottomCenter,
                      child: _ilustracion(tier, alto),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _ilustracion(GrowthTier tier, double alto) {
    final imagen = Image.asset(
      tier.asset,
      height: alto,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );
    if (!tier.overlayDorado) return imagen;
    // Yod Muay sin ilustración propia: la del tier 3 teñida de dorado.
    return ColorFiltered(
      colorFilter: ColorFilter.mode(
        tier.color.withValues(alpha: 0.35),
        BlendMode.srcATop,
      ),
      child: imagen,
    );
  }
}

/// Sombra elíptica + arco de progreso hacia la próxima división.
class _BasePainter extends CustomPainter {
  final Color color;
  final double progreso;
  final double escalaSombra;

  _BasePainter({
    required this.color,
    required this.progreso,
    required this.escalaSombra,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final centro = Offset(size.width / 2, size.height / 2);

    final sombra = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.black.withValues(alpha: 0.5 * escalaSombra),
          Colors.black.withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromCenter(
          center: centro,
          width: size.width * escalaSombra,
          height: size.height * escalaSombra,
        ),
      );
    canvas.drawOval(
      Rect.fromCenter(
        center: centro,
        width: size.width * escalaSombra,
        height: size.height * escalaSombra,
      ),
      sombra,
    );

    // Arco elíptico de progreso alrededor de la base (empieza a la
    // izquierda y avanza por el frente).
    final rectArco = Rect.fromCenter(
      center: centro,
      width: size.width * 1.12,
      height: size.height * 1.12,
    );
    final fondoArco = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = color.withValues(alpha: 0.18);
    canvas.drawOval(rectArco, fondoArco);

    if (progreso > 0) {
      final arco = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round
        ..color = color;
      canvas.drawArc(
        rectArco,
        math.pi * 0.75,
        math.pi * 2 * progreso.clamp(0.0, 1.0),
        false,
        arco,
      );
    }
  }

  @override
  bool shouldRepaint(_BasePainter old) =>
      old.escalaSombra != escalaSombra ||
      old.progreso != progreso ||
      old.color != color;
}

/// Brasas con posición/fase pseudoaleatorias deterministas (seed fija):
/// sin estado mutable, se recalculan de t en cada frame.
class _EmbersPainter extends CustomPainter {
  final Color color;
  final int cantidad;
  final double t;
  final double tLento;

  _EmbersPainter({
    required this.color,
    required this.cantidad,
    required this.t,
    required this.tLento,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rand = math.Random(7);
    final paint = Paint();
    for (var i = 0; i < cantidad; i++) {
      final x0 = size.width * (0.18 + rand.nextDouble() * 0.64);
      final velocidad = 0.35 + rand.nextDouble() * 0.65;
      final fase = rand.nextDouble();
      final drift = (rand.nextDouble() - 0.5) * 50;
      final radio = 1.4 + rand.nextDouble() * 2.2;

      // Progreso 0..1 del ciclo de esta brasa (loop continuo, lento).
      final p = ((tLento + t * 0.25) * velocidad + fase) % 1.0;
      final y = size.height - 30 - p * (size.height * 0.75);
      final x = x0 + drift * p;
      final alpha = p < 0.12
          ? p / 0.12
          : (1 - p).clamp(0.0, 1.0);

      paint.color = color.withValues(alpha: 0.75 * alpha);
      canvas.drawCircle(Offset(x, y), radio * (1 - p * 0.6), paint);
    }
  }

  @override
  // `cantidad` se omite a propósito: `t` cambia en cada frame, así que el
  // painter siempre repinta de todos modos.
  bool shouldRepaint(_EmbersPainter old) =>
      old.t != t || old.tLento != tLento || old.color != color;
}
