import 'package:flutter/material.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import 'agendar_logic.dart';

const _verdeTexto = Color(0xFF34D399);

/// Fila de la lista de clases: hora y duración a la izquierda, riel con nodo
/// y tarjeta con nombre, instructor, cupos y el botón de reserva.
///
/// Es puramente visual: recibe todo ya calculado (ver `agendar_logic.dart`).
class AgendarClassTile extends StatelessWidget {
  /// Hora ya normalizada, p. ej. "07:00".
  final String hora;

  /// Duración ya formateada, p. ej. "60 MIN".
  final String duracion;
  final String nombre;
  final String instructor;

  /// null mientras se cargan los cupos.
  final CuposInfo? cupos;
  final AgendarAccion accion;

  /// Por qué el alumno no puede agendar esta clase ("Solo para mujeres").
  /// Solo se muestra con [AgendarAccion.bloqueada].
  final String? motivoBloqueo;

  /// Si se agenda a un hijo, el botón dice "Reservar a Mateo".
  final String? nombreHijo;
  final VoidCallback? onBook;

  const AgendarClassTile({
    super.key,
    required this.hora,
    required this.duracion,
    required this.nombre,
    required this.instructor,
    required this.cupos,
    required this.accion,
    this.motivoBloqueo,
    this.nombreHijo,
    this.onBook,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Con menos de 380 pt de fila (pantallas de hasta ~412 pt: iPhone SE,
        // iPhone 15, la mayoría de los Android) se compacta para que quepa el
        // nombre del instructor completo.
        final compact = constraints.maxWidth < 380;
        final tiempoAncho = compact ? 58.0 : 62.0;
        final rielAncho = compact ? 16.0 : 18.0;

        final agendada = accion == AgendarAccion.agendada;
        final apagada =
            accion == AgendarAccion.finalizada ||
            accion == AgendarAccion.suspendida ||
            accion == AgendarAccion.bloqueada;

        final nodo = agendada
            ? DashColors.green
            : apagada
            ? Colors.white.withValues(alpha: 0.3)
            : switch (cupos?.nivel) {
                NivelCupos.llena => DashColors.red,
                NivelCupos.ultimos => DashColors.amber,
                _ => DashColors.orange,
              };

        return Opacity(
          opacity: apagada ? 0.5 : 1,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // Línea vertical continua entre tarjetas.
                Positioned(
                  left: tiempoAncho + rielAncho / 2 - 1,
                  top: 0,
                  bottom: -10,
                  width: 2,
                  child: ColoredBox(
                    color: Colors.white.withValues(alpha: 0.07),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: tiempoAncho,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 13),
                        child: _Tiempo(
                          hora: hora,
                          duracion: duracion,
                          compact: compact,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: rielAncho,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 19),
                        child: Center(
                          child: Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: agendada
                                  ? DashColors.green
                                  : DashColors.bg,
                              border: Border.all(color: nodo, width: 2.5),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _Tarjeta(
                        compact: compact,
                        nombre: nombre,
                        instructor: instructor,
                        cupos: cupos,
                        accion: accion,
                        motivoBloqueo: motivoBloqueo,
                        nombreHijo: nombreHijo,
                        onBook: onBook,
                        anchoTarjeta:
                            constraints.maxWidth - tiempoAncho - rielAncho,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Tiempo extends StatelessWidget {
  final String hora;
  final String duracion;
  final bool compact;

  const _Tiempo({
    required this.hora,
    required this.duracion,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(hora, style: dashDisplay(size: compact ? 26 : 27)),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            duracion,
            style: dashDisplay(
              size: 11.5,
              weight: FontWeight.w700,
              color: DashColors.muted,
              letterSpacing: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

class _Tarjeta extends StatelessWidget {
  final bool compact;
  final String nombre;
  final String instructor;
  final CuposInfo? cupos;
  final AgendarAccion accion;
  final String? motivoBloqueo;
  final String? nombreHijo;
  final VoidCallback? onBook;
  final double anchoTarjeta;

  const _Tarjeta({
    required this.compact,
    required this.nombre,
    required this.instructor,
    required this.cupos,
    required this.accion,
    required this.motivoBloqueo,
    required this.nombreHijo,
    required this.onBook,
    required this.anchoTarjeta,
  });

  @override
  Widget build(BuildContext context) {
    final agendada = accion == AgendarAccion.agendada;
    final padding = compact
        ? const EdgeInsets.fromLTRB(12, 12, 10, 12)
        : const EdgeInsets.fromLTRB(14, 12, 12, 12);
    final anchoInterior = anchoTarjeta - padding.horizontal;

    return Container(
      constraints: const BoxConstraints(minHeight: 92),
      padding: padding,
      decoration: BoxDecoration(
        color: DashColors.surface,
        gradient: agendada
            ? LinearGradient(
                colors: [
                  DashColors.green.withValues(alpha: 0.10),
                  DashColors.surface,
                ],
                stops: const [0, 0.7],
              )
            : null,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: agendada
              ? DashColors.green.withValues(alpha: 0.45)
              : DashColors.line,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombre.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: dashDisplay(
                    size: compact ? 20 : 22,
                    weight: FontWeight.w700,
                    letterSpacing: 0.9,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _Avatar(iniciales(instructor)),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        instructor,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.white.withValues(alpha: 0.62),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                _CuposFila(cupos: cupos, compact: compact),
                if (accion == AgendarAccion.bloqueada && motivoBloqueo != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Row(
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 14,
                          color: Colors.white.withValues(alpha: 0.55),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            motivoBloqueo!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Colors.white.withValues(alpha: 0.55),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _BotonAccion(
            accion: accion,
            etiqueta: etiquetaDeAccion(accion, nombreHijo: nombreHijo),
            compact: compact,
            anchoMax: anchoInterior * 0.52,
            onTap: onBook,
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  final String texto;

  const _Avatar(this.texto);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3A3A3A), Color(0xFF262626)],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Text(
        texto,
        style: const TextStyle(
          fontSize: 9.5,
          height: 1,
          fontWeight: FontWeight.w700,
          color: Color(0xFFDDDDDD),
        ),
      ),
    );
  }
}

/// Barra de cupos + texto. Si el ancho no alcanza, la barra se achica (o
/// desaparece) antes de recortar el texto.
class _CuposFila extends StatelessWidget {
  final CuposInfo? cupos;
  final bool compact;

  const _CuposFila({required this.cupos, required this.compact});

  static const _barraMax = 64.0;
  static const _hueco = 8.0;

  @override
  Widget build(BuildContext context) {
    final info = cupos;
    if (info == null) {
      // Cupos aún cargando: solo la pista de la barra.
      return SizedBox(
        height: 16,
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: _barraMax,
            child: DashProgressBar(
              value: 0,
              height: 5,
              color: Colors.white.withValues(alpha: 0.1),
            ),
          ),
        ),
      );
    }

    final color = switch (info.nivel) {
      NivelCupos.ok => _verdeTexto,
      NivelCupos.ultimos => DashColors.amber,
      NivelCupos.llena => DashColors.red,
    };
    final estilo = TextStyle(
      fontSize: compact ? 12 : 12.5,
      fontWeight: FontWeight.w600,
      color: color,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final medidor = TextPainter(
          text: TextSpan(text: info.texto, style: estilo),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        final anchoTexto = medidor.width;
        medidor.dispose();

        final barra = (constraints.maxWidth - anchoTexto - _hueco).clamp(
          0.0,
          _barraMax,
        );
        final mostrarBarra = barra >= 16;

        return Row(
          children: [
            if (mostrarBarra) ...[
              SizedBox(
                width: barra,
                child: DashProgressBar(
                  value: info.fraccion,
                  color: color,
                  height: 5,
                ),
              ),
              const SizedBox(width: _hueco),
            ],
            Flexible(
              child: Text(
                info.texto,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: estilo,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Texto del botón: el de la acción, salvo al reservar para un hijo.
String etiquetaDeAccion(AgendarAccion accion, {String? nombreHijo}) {
  if (accion == AgendarAccion.reservar && nombreHijo != null) {
    final n = nombreHijo.trim();
    if (n.isNotEmpty) return 'RESERVAR A ${n.toUpperCase()}';
  }
  return accion.etiqueta;
}

class _BotonAccion extends StatelessWidget {
  final AgendarAccion accion;
  final String etiqueta;
  final bool compact;
  final double anchoMax;
  final VoidCallback? onTap;

  const _BotonAccion({
    required this.accion,
    required this.etiqueta,
    required this.compact,
    required this.anchoMax,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final habilitada = accion.habilitada;

    final (Color fondo, Color texto, Color? borde) = switch (accion) {
      AgendarAccion.reservar => (DashColors.orange, Colors.white, null),
      AgendarAccion.agendada => (
        DashColors.green.withValues(alpha: 0.16),
        _verdeTexto,
        DashColors.green.withValues(alpha: 0.4),
      ),
      AgendarAccion.suspendida => (
        DashColors.red.withValues(alpha: 0.12),
        const Color(0xFFF87171),
        null,
      ),
      _ => (
        Colors.white.withValues(alpha: 0.06),
        Colors.white.withValues(alpha: 0.38),
        null,
      ),
    };

    final estilo = dashDisplay(
      size: compact ? 14.5 : 16,
      weight: FontWeight.w800,
      color: texto,
      letterSpacing: compact ? 1.5 : 2.2,
    );

    final Widget contenido = accion == AgendarAccion.cargando
        ? SizedBox(
            // Ancho parecido al de la etiqueta para que el botón no salte.
            width: compact ? 62 : 76,
            height: 16,
            child: Center(
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white.withValues(alpha: 0.38),
                ),
              ),
            ),
          )
        : FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (accion == AgendarAccion.agendada) ...[
                  Icon(
                    Icons.check_rounded,
                    size: compact ? 16 : 18,
                    color: texto,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(etiqueta, style: estilo),
              ],
            ),
          );

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: anchoMax, minWidth: 0),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(13),
          boxShadow: habilitada
              ? [
                  BoxShadow(
                    color: DashColors.orange.withValues(alpha: 0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: fondo,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
            side: borde == null ? BorderSide.none : BorderSide(color: borde),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: habilitada ? onTap : null,
            child: Container(
              height: 40,
              padding: EdgeInsets.symmetric(horizontal: compact ? 11 : 15),
              // widthFactor: el botón mide lo que mide su etiqueta, no todo
              // el ancho máximo permitido.
              child: Center(widthFactor: 1, child: contenido),
            ),
          ),
        ),
      ),
    );
  }
}
