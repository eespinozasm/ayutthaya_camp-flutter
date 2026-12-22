import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:ayutthaya_camp/core/ui/dash_style.dart';

/// Ancho máximo del contenido de las pantallas de acceso.
const double authMaxWidth = 450;

/// Margen horizontal de las pantallas de acceso.
const double authHorizontalPadding = 18;

/// Armazón común de las pantallas de acceso (login, registro, recuperar
/// contraseña, verificación, cambio obligatorio y beta).
///
/// - El fondo (brillo naranja arriba + degradado a #0F0F0F) se dibuja a
///   pantalla completa, también detrás de la barra de estado y de la barra
///   inferior.
/// - El contenido scrollea en una vista que ocupa TODA la pantalla (el
///   respeto a las barras del sistema se hace con padding manual, no con
///   SafeArea) y sin recortar: el brillo naranja del logo no se corta contra
///   el borde de la zona segura. Ese recorte era la "franja oscura" que se
///   veía bajo la barra de estado (el `SingleChildScrollView` recortaba con
///   `Clip.hardEdge` a un rectángulo más chico que la sombra del logo).
/// - Con el teclado abierto el cuerpo se achica (`resizeToAvoidBottomInset`)
///   y el contenido sigue siendo scrolleable.
class AuthScaffold extends StatefulWidget {
  /// Contenido (normalmente una Column con `crossAxisAlignment.stretch`).
  final Widget child;

  /// Elemento sobre el contenido, alineado a la izquierda (p. ej. el botón
  /// "volver").
  final Widget? leading;

  /// Ancho máximo del contenido.
  final double maxWidth;

  const AuthScaffold({
    super.key,
    required this.child,
    this.leading,
    this.maxWidth = authMaxWidth,
  });

  @override
  State<AuthScaffold> createState() => _AuthScaffoldState();
}

class _AuthScaffoldState extends State<AuthScaffold>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeIn);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        backgroundColor: DashColors.bg,
        resizeToAvoidBottomInset: true,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const AuthBackground(),
            LayoutBuilder(
              builder: (context, constraints) {
                final inset = MediaQuery.paddingOf(context);
                final top = inset.top + 14;
                final bottom = inset.bottom + 24;
                final minHeight = math.max(
                  0.0,
                  constraints.maxHeight - top - bottom,
                );
                // En pantallas anchas (web/tablet) el contenido se centra
                // en vertical; en teléfonos queda arriba, como el mockup.
                final centered = constraints.maxWidth >= 600;

                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  clipBehavior: Clip.none,
                  padding: EdgeInsets.fromLTRB(
                    authHorizontalPadding,
                    top,
                    authHorizontalPadding,
                    bottom,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: minHeight),
                    child: Align(
                      alignment: centered
                          ? Alignment.center
                          : Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: widget.maxWidth),
                        child: FadeTransition(
                          opacity: _fade,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (widget.leading != null)
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: widget.leading,
                                ),
                              widget.child,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Fondo a pantalla completa: degradado vertical (#17120D → #0F0F0F) con un
/// brillo naranja elíptico suave en la parte alta.
class AuthBackground extends StatelessWidget {
  const AuthBackground({super.key});

  @override
  Widget build(BuildContext context) {
    // La altura de referencia del brillo es la de la pantalla, no la del
    // cuerpo, para que no cambie de forma al abrir el teclado.
    final screen = MediaQuery.sizeOf(context);
    return RepaintBoundary(
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF17120D), DashColors.bg],
              stops: [0.0, 0.7],
            ),
          ),
          child: CustomPaint(
            painter: AuthGlowPainter(referenceHeight: screen.height),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

/// Elipse de brillo naranja: radial 85% × 55% centrado al 12% de la altura,
/// naranja al 26% de opacidad que se desvanece al 70%.
class AuthGlowPainter extends CustomPainter {
  final double referenceHeight;

  const AuthGlowPainter({required this.referenceHeight});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rx = math.min(size.width * 0.85, 520.0);
    final ry = referenceHeight * 0.55;
    if (rx <= 0 || ry <= 0) return;
    final center = Offset(size.width / 2, referenceHeight * 0.12);

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(1, ry / rx);
    final rect = Rect.fromCircle(center: Offset.zero, radius: rx);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          DashColors.orange.withValues(alpha: 0.26),
          DashColors.orange.withValues(alpha: 0),
        ],
        stops: const [0.0, 0.7],
      ).createShader(rect);
    canvas.drawCircle(Offset.zero, rx, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(AuthGlowPainter oldDelegate) =>
      oldDelegate.referenceHeight != referenceHeight;
}
