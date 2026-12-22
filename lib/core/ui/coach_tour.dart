import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import 'dash_components.dart';
import 'dash_style.dart';

/// Un paso del recorrido: el elemento que se ilumina y lo que se explica.
class TourStep {
  /// `id` del [TourTarget] que se ilumina.
  final String objetivo;
  final String titulo;
  final String texto;

  /// Radio de las esquinas del foco. Si supera la mitad del elemento, el foco
  /// queda redondo.
  final double radio;

  const TourStep({
    required this.objetivo,
    required this.titulo,
    required this.texto,
    this.radio = 24,
  });
}

/// Marca un elemento que el recorrido puede iluminar. Sin un [TourHost] por
/// encima no hace nada.
class TourTarget extends StatefulWidget {
  final String id;
  final Widget child;

  const TourTarget({super.key, required this.id, required this.child});

  @override
  State<TourTarget> createState() => _TourTargetState();
}

class _TourTargetState extends State<TourTarget> {
  TourHostState? _host;

  @override
  void initState() {
    super.initState();
    _host = TourHost.maybeOf(context);
    _host?._registrar(widget.id, this);
  }

  @override
  void didUpdateWidget(TourTarget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id == widget.id) return;
    _host?._olvidar(oldWidget.id, this);
    _host?._registrar(widget.id, this);
  }

  @override
  void dispose() {
    _host?._olvidar(widget.id, this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Recorrido guiado sobre [child]: oscurece la pantalla, ilumina un elemento
/// a la vez y lo explica en una tarjeta.
///
/// Se abre solo si [yaVisto] responde false y apenas aparece el elemento del
/// primer paso (o sea, cuando la pantalla terminó de cargar). Los pasos cuyo
/// elemento no está en pantalla se omiten.
class TourHost extends StatefulWidget {
  final List<TourStep> pasos;
  final Future<bool> Function() yaVisto;

  /// Se llama una sola vez, al completarlo o saltarlo. Repetirlo no la llama.
  final Future<void> Function({required bool saltado}) alTerminar;

  /// Deja a la vista la pantalla donde parte el recorrido.
  final VoidCallback? antesDeRepetir;
  final Widget child;

  const TourHost({
    super.key,
    required this.pasos,
    required this.yaVisto,
    required this.alTerminar,
    this.antesDeRepetir,
    required this.child,
  });

  static TourHostState? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_TourScope>()?.host;

  @override
  State<TourHost> createState() => TourHostState();
}

class _TourScope extends InheritedWidget {
  final TourHostState host;

  const _TourScope({required this.host, required super.child});

  @override
  bool updateShouldNotify(_TourScope oldWidget) => false;
}

class TourHostState extends State<TourHost>
    with SingleTickerProviderStateMixin {
  static const _duracion = Duration(milliseconds: 340);

  final _objetivos = <String, _TourTargetState>{};
  late final AnimationController _transicion = AnimationController(
    vsync: this,
    duration: _duracion,
    value: 1,
  );

  /// Dónde está ahora el elemento iluminado. Se vuelve a medir en cada cuadro
  /// porque puede moverse: scroll, datos que llegan, rotación.
  final _hueco = ValueNotifier<Rect?>(null);

  ModalRoute<dynamic>? _ruta;
  List<TourStep> _activos = const [];
  int _indice = 0;
  Rect? _desde;
  double _radioDesde = 0;
  bool _pendiente = false;
  bool _visto = true;
  bool _siguiendo = false;

  bool get activo => _activos.isNotEmpty;

  @override
  void initState() {
    super.initState();
    unawaited(_decidir());
  }

  Future<void> _decidir() async {
    final visto = await widget.yaVisto();
    if (!mounted || visto) return;
    _visto = false;
    _pendiente = true;
    _intentar();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Depender de la ruta avisa cuando esta pantalla vuelve al frente.
    _ruta = ModalRoute.of(context);
    _intentar();
  }

  @override
  void dispose() {
    _transicion.dispose();
    _hueco.dispose();
    super.dispose();
  }

  /// Vuelve a mostrar el recorrido desde el principio.
  void iniciar() {
    if (activo) return;
    widget.antesDeRepetir?.call();
    _pendiente = true;
    _intentar();
  }

  void _registrar(String id, _TourTargetState objetivo) {
    _objetivos[id] = objetivo;
    _intentar();
  }

  void _olvidar(String id, _TourTargetState objetivo) {
    if (_objetivos[id] == objetivo) _objetivos.remove(id);
  }

  void _intentar() {
    if (!_pendiente || activo) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pendiente || activo) return;
      if (!(_ruta?.isCurrent ?? true)) return;
      if (_medir(widget.pasos.first) == null) return;
      _pendiente = false;
      _activos = [
        for (final paso in widget.pasos)
          if (_medir(paso) != null) paso,
      ];
      _mostrar(0);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Rect? _medir(TourStep paso) {
    final objetivo = _objetivos[paso.objetivo];
    if (objetivo == null || !objetivo.mounted) return null;
    final caja = objetivo.context.findRenderObject();
    final propia = context.findRenderObject();
    if (caja is! RenderBox || !caja.hasSize || caja.size.isEmpty) return null;
    return caja.localToGlobal(Offset.zero, ancestor: propia) & caja.size;
  }

  void _mostrar(int indice) {
    final paso = _activos[indice];
    final destino = _medir(paso) ?? _hueco.value;
    final animar = !MediaQuery.disableAnimationsOf(context);

    setState(() {
      _desde = _hueco.value ?? destino?.inflate(48);
      _radioDesde = _activos[_indice].radio;
      _indice = indice;
      _hueco.value = destino;
    });
    if (animar) {
      _transicion.forward(from: 0);
    } else {
      _transicion.value = 1;
    }

    final objetivo = _objetivos[paso.objetivo];
    if (objetivo != null) _centrar(objetivo, animar: animar);
    _seguir();
  }

  void _centrar(_TourTargetState objetivo, {required bool animar}) {
    unawaited(
      Scrollable.ensureVisible(
        objetivo.context,
        alignment: 0.5,
        duration: animar ? _duracion : Duration.zero,
        curve: Curves.easeInOutCubic,
      ),
    );
  }

  void _seguir() {
    if (_siguiendo) return;
    _siguiendo = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _siguiendo = false;
      if (!mounted || !activo) return;
      final actual = _medir(_activos[_indice]);
      if (actual != null) _hueco.value = actual;
      _seguir();
    });
  }

  void _siguiente() {
    if (_indice == _activos.length - 1) {
      _cerrar(saltado: false);
    } else {
      _mostrar(_indice + 1);
    }
  }

  void _atras() {
    if (_indice == 0) {
      _cerrar(saltado: true);
    } else {
      _mostrar(_indice - 1);
    }
  }

  void _cerrar({required bool saltado}) {
    final primero = _objetivos[_activos.first.objetivo];
    setState(() {
      _activos = const [];
      _indice = 0;
      _desde = null;
      _hueco.value = null;
    });
    if (primero != null) {
      _centrar(primero, animar: !MediaQuery.disableAnimationsOf(context));
    }
    if (_visto) return;
    _visto = true;
    unawaited(widget.alTerminar(saltado: saltado));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !activo,
      onPopInvokedWithResult: (salio, _) {
        if (!salio && activo) _atras();
      },
      child: _TourScope(
        host: this,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ExcludeFocus(
              excluding: activo,
              child: ExcludeSemantics(excluding: activo, child: widget.child),
            ),
            if (activo) _capa(),
          ],
        ),
      ),
    );
  }

  Widget _capa() {
    final paso = _activos[_indice];
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      builder: (context, opacidad, child) =>
          Opacity(opacity: opacidad, child: child),
      child: Material(
        type: MaterialType.transparency,
        child: ListenableBuilder(
          listenable: Listenable.merge([_transicion, _hueco]),
          builder: (context, _) {
            final destino = _hueco.value;
            if (destino == null) return const SizedBox.shrink();
            final t = Curves.easeInOutCubic.transform(_transicion.value);
            return Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {},
                  child: CustomPaint(
                    painter: _FocoPainter(
                      hueco: Rect.lerp(_desde, destino, t)!.inflate(6),
                      radio: lerpDouble(_radioDesde, paso.radio, t)!,
                    ),
                  ),
                ),
                _TarjetaUbicada(
                  hueco: destino.inflate(6),
                  child: Opacity(
                    opacity: const Interval(
                      0.45,
                      1,
                    ).transform(_transicion.value),
                    child: _Tarjeta(
                      paso: paso,
                      numero: _indice + 1,
                      total: _activos.length,
                      onSiguiente: _siguiente,
                      onAtras: _indice == 0 ? null : _atras,
                      onSaltar: () => _cerrar(saltado: true),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Fondo oscuro con un agujero y un aro naranja alrededor del elemento.
class _FocoPainter extends CustomPainter {
  final Rect hueco;
  final double radio;

  const _FocoPainter({required this.hueco, required this.radio});

  @override
  void paint(Canvas canvas, Size size) {
    final foco = RRect.fromRectAndRadius(
      hueco,
      Radius.circular(math.min(radio, hueco.shortestSide / 2)),
    );
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRRect(foco),
      Paint()..color = Colors.black.withValues(alpha: 0.8),
    );
    canvas.drawRRect(
      foco,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..color = DashColors.orange.withValues(alpha: 0.5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.drawRRect(
      foco,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = DashColors.orange,
    );
  }

  @override
  bool shouldRepaint(_FocoPainter old) =>
      old.hueco != hueco || old.radio != radio;
}

/// Pone la tarjeta del lado del foco donde hay más espacio, con una punta que
/// lo señala. Si no cabe en ninguno (pantalla muy baja), queda abajo encima
/// de todo.
class _TarjetaUbicada extends StatelessWidget {
  final Rect hueco;
  final Widget child;

  const _TarjetaUbicada({required this.hueco, required this.child});

  static const _margen = 16.0;
  static const _separacion = 6.0;
  static const _altoMinimo = 190.0;

  @override
  Widget build(BuildContext context) {
    final seguro = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (context, limites) {
        final ancho = math.min(340.0, limites.maxWidth - _margen * 2);
        final izquierda = (hueco.center.dx - ancho / 2).clamp(
          _margen,
          limites.maxWidth - ancho - _margen,
        );
        final sobre = hueco.top - seguro.top - _margen - _separacion;
        final bajo =
            limites.maxHeight -
            hueco.bottom -
            seguro.bottom -
            _margen -
            _separacion;
        final debajo = bajo >= sobre;
        final espacio = math.max(sobre, bajo);

        if (espacio < _altoMinimo) {
          return Stack(
            children: [
              Positioned(
                left: izquierda,
                width: ancho,
                bottom: seguro.bottom + _margen,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: math.max(
                      0,
                      limites.maxHeight - seguro.vertical - _margen * 2,
                    ),
                  ),
                  child: child,
                ),
              ),
            ],
          );
        }

        final punta = Padding(
          padding: EdgeInsets.only(
            left: (hueco.center.dx - izquierda).clamp(28.0, ancho - 28) - 10,
          ),
          child: CustomPaint(
            size: const Size(20, 10),
            painter: _PuntaPainter(haciaArriba: debajo),
          ),
        );
        return Stack(
          children: [
            Positioned(
              left: izquierda,
              width: ancho,
              top: debajo ? hueco.bottom + _separacion : null,
              bottom: debajo
                  ? null
                  : limites.maxHeight - hueco.top + _separacion,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: espacio),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (debajo) punta,
                    Flexible(child: child),
                    if (!debajo) punta,
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PuntaPainter extends CustomPainter {
  final bool haciaArriba;

  const _PuntaPainter({required this.haciaArriba});

  @override
  void paint(Canvas canvas, Size size) {
    final base = haciaArriba ? size.height : 0.0;
    final vertice = haciaArriba ? 0.0 : size.height;
    canvas.drawPath(
      Path()
        ..moveTo(0, base)
        ..lineTo(size.width / 2, vertice)
        ..lineTo(size.width, base)
        ..close(),
      Paint()..color = _Tarjeta.fondo,
    );
  }

  @override
  bool shouldRepaint(_PuntaPainter old) => old.haciaArriba != haciaArriba;
}

class _Tarjeta extends StatelessWidget {
  final TourStep paso;
  final int numero;
  final int total;
  final VoidCallback onSiguiente;
  final VoidCallback? onAtras;
  final VoidCallback onSaltar;

  const _Tarjeta({
    required this.paso,
    required this.numero,
    required this.total,
    required this.onSiguiente,
    required this.onAtras,
    required this.onSaltar,
  });

  static const fondo = Color(0xFF242424);

  @override
  Widget build(BuildContext context) {
    final ultimo = numero == total;
    return Container(
      key: const ValueKey('tour-tarjeta'),
      width: double.infinity,
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(20),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
        child: Semantics(
          container: true,
          liveRegion: true,
          explicitChildNodes: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 44,
                child: Row(
                  children: [
                    Expanded(
                      child: DashLabel(
                        '$numero de $total',
                        color: DashColors.orange,
                      ),
                    ),
                    if (!ultimo)
                      TextButton(
                        onPressed: onSaltar,
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white.withValues(alpha: 0.7),
                          minimumSize: const Size(44, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        child: const Text('Saltar', maxLines: 1),
                      ),
                  ],
                ),
              ),
              Semantics(
                header: true,
                child: Text(
                  paso.titulo,
                  style: dashDisplay(size: 26, height: 1.05),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                paso.texto,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.4,
                  color: Colors.white.withValues(alpha: 0.78),
                ),
              ),
              const SizedBox(height: 18),
              MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.15,
                child: Row(
                  children: [
                    if (onAtras != null) ...[
                      Expanded(
                        flex: 2,
                        child: DashButton(
                          label: 'Atrás',
                          kind: DashButtonKind.secondary,
                          height: 46,
                          fontSize: 16,
                          onPressed: onAtras,
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      flex: 3,
                      child: DashButton(
                        label: ultimo ? 'Listo' : 'Siguiente',
                        height: 46,
                        fontSize: 16,
                        onPressed: onSiguiente,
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
