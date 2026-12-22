import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'admin_home_logic.dart';

const _railAncho = 118.0;
const _railSeparacion = 10.0;
const _railMargen = 18.0;
const _proxima = Color(0xFF60A5FA);

/// "CLASES DE HOY": carrusel horizontal de mini-tarjetas. La clase en curso
/// se resalta en ámbar y, al abrir, el carrusel arranca en ella (o en la
/// próxima) para que no quede fuera de pantalla.
///
/// Va a pantalla completa: aplica su propio margen lateral para que las
/// tarjetas se corten en el borde derecho.
class AdminHomeClassesRail extends StatefulWidget {
  final List<AdminClaseHoy> clases;
  final DateTime now;
  final VoidCallback? onVerTodas;

  const AdminHomeClassesRail({
    super.key,
    required this.clases,
    required this.now,
    this.onVerTodas,
  });

  @override
  State<AdminHomeClassesRail> createState() => _AdminHomeClassesRailState();
}

class _AdminHomeClassesRailState extends State<AdminHomeClassesRail> {
  ScrollController? _controller;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  /// Controlador con el offset inicial que deja visible la clase en curso (o
  /// la próxima). Se crea con el ancho disponible para no pasarse del final:
  /// un `initialScrollOffset` mayor al máximo no se corrige solo.
  ScrollController _controllerPara(List<ClaseEstado> estados, double ancho) {
    var foco = estados.indexWhere((e) => e == ClaseEstado.enCurso);
    if (foco < 0) foco = estados.indexWhere((e) => e == ClaseEstado.proxima);
    final n = estados.length;
    final contenido =
        n * _railAncho + (n - 1) * _railSeparacion + 2 * _railMargen;
    final maximo = math.max(0.0, contenido - ancho);
    final objetivo = foco <= 0 ? 0.0 : foco * (_railAncho + _railSeparacion);
    return ScrollController(initialScrollOffset: math.min(objetivo, maximo));
  }

  @override
  Widget build(BuildContext context) {
    final estados = estadosDeClases(widget.clases, widget.now);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _railMargen),
          child: DashSectionHeader(
            'Clases de hoy',
            trailing: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onVerTodas,
              child: const Text(
                'Ver todas',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: DashColors.orange,
                ),
              ),
            ),
          ),
        ),
        if (widget.clases.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: _railMargen),
            child: _EmptyRail(),
          )
        else
          SizedBox(
            height: 92,
            child: LayoutBuilder(
              builder: (context, constraints) {
                _controller ??= _controllerPara(estados, constraints.maxWidth);
                return ListView.separated(
                  controller: _controller,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: _railMargen),
                  itemCount: widget.clases.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: _railSeparacion),
                  itemBuilder: (_, i) => _ClassMiniCard(
                    clase: widget.clases[i],
                    estado: estados[i],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _ClassMiniCard extends StatelessWidget {
  final AdminClaseHoy clase;
  final ClaseEstado estado;

  const _ClassMiniCard({required this.clase, required this.estado});

  @override
  Widget build(BuildContext context) {
    final enCurso = estado == ClaseEstado.enCurso;
    final color = switch (estado) {
      ClaseEstado.lista => DashColors.green,
      ClaseEstado.enCurso => DashColors.amber,
      ClaseEstado.proxima => _proxima,
    };
    final etiqueta = switch (estado) {
      ClaseEstado.lista => 'LISTA',
      ClaseEstado.enCurso => 'EN CURSO',
      ClaseEstado.proxima => 'PRÓXIMA',
    };
    final conteo = clase.conteoPara(estado);

    return Container(
      width: _railAncho,
      height: 92,
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      decoration: BoxDecoration(
        color: enCurso ? null : DashColors.surface,
        gradient: enCurso
            ? LinearGradient(
                begin: const Alignment(-0.35, -1),
                end: const Alignment(0.35, 1),
                colors: [
                  DashColors.amber.withValues(alpha: 0.14),
                  DashColors.surface,
                ],
                stops: const [0, 0.7],
              )
            : null,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: enCurso
              ? DashColors.amber.withValues(alpha: 0.6)
              : DashColors.line,
        ),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: _railAncho - 26,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        clase.hora.isEmpty ? '--:--' : clase.hora,
                        maxLines: 1,
                        style: dashDisplay(size: 25),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      '$conteo/${clase.cupo}',
                      maxLines: 1,
                      style: dashDisplay(
                        size: 13,
                        weight: FontWeight.w700,
                        color: DashColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _EstadoMarca(estado: estado, color: color),
                    const SizedBox(width: 5),
                    Text(
                      etiqueta,
                      maxLines: 1,
                      style: dashDisplay(
                        size: 11,
                        weight: FontWeight.w700,
                        color: color,
                        letterSpacing: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 9),
              DashProgressBar(
                value: clase.fraccion(conteo),
                color: color,
                height: 5,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EstadoMarca extends StatelessWidget {
  final ClaseEstado estado;
  final Color color;

  const _EstadoMarca({required this.estado, required this.color});

  @override
  Widget build(BuildContext context) {
    switch (estado) {
      case ClaseEstado.lista:
        return Icon(Icons.check_rounded, size: 12, color: color);
      case ClaseEstado.proxima:
        return Icon(Icons.schedule_rounded, size: 12, color: color);
      case ClaseEstado.enCurso:
        return Container(
          width: 7,
          height: 7,
          margin: const EdgeInsets.symmetric(horizontal: 2.5),
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(color: color.withValues(alpha: 0.25), spreadRadius: 3),
            ],
          ),
        );
    }
  }
}

class _EmptyRail extends StatelessWidget {
  const _EmptyRail();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: DashColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: DashColors.line),
      ),
      child: Text(
        'Aún no hay clases con reservas hoy',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13, color: DashColors.muted),
      ),
    );
  }
}
