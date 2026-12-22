import 'package:flutter/material.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/bookings/models/booking.dart';

import 'admin_clases_logic.dart';

/// Piezas visuales de Gestión de Clases (solo presentación). Referencia:
/// mockups/admin_mejora.html (.strip, .dy, .cr, .xc, .live, .att, .xa, .pb).

const _azulProxima = Color(0xFF60A5FA);

Color adminColorEstado(AdminClaseEstado estado) => switch (estado) {
  AdminClaseEstado.completada => DashColors.green,
  AdminClaseEstado.enCurso => DashColors.amber,
  AdminClaseEstado.proxima => _azulProxima,
  AdminClaseEstado.suspendida => DashColors.red,
};

/// Texto que se encoge si no cabe (horas, contadores, rótulos de botón).
class _Ajustado extends StatelessWidget {
  final Widget child;
  final Alignment alignment;

  const _Ajustado({required this.child, this.alignment = Alignment.centerLeft});

  @override
  Widget build(BuildContext context) =>
      FittedBox(fit: BoxFit.scaleDown, alignment: alignment, child: child);
}

// ---------------------------------------------------------------------------
// Tira semanal + línea de fecha
// ---------------------------------------------------------------------------

/// Tira de la semana con flechas discretas de día anterior/siguiente a los
/// costados; deslizar horizontalmente cambia de semana.
class AdminClasesDayStrip extends StatelessWidget {
  final List<DashDay> days;
  final ValueChanged<DateTime> onSelect;
  final VoidCallback onPrevDay;
  final VoidCallback onNextDay;
  final VoidCallback onPrevWeek;
  final VoidCallback onNextWeek;

  const AdminClasesDayStrip({
    super.key,
    required this.days,
    required this.onSelect,
    required this.onPrevDay,
    required this.onNextDay,
    required this.onPrevWeek,
    required this.onNextWeek,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v <= -250) {
          onNextWeek();
        } else if (v >= 250) {
          onPrevWeek();
        }
      },
      child: Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Row(
          children: [
            _FlechaDia(
              icon: Icons.chevron_left_rounded,
              tooltip: 'Día anterior',
              onTap: onPrevDay,
            ),
            Expanded(
              child: DashDayStrip(
                days: days,
                onSelect: onSelect,
                padding: EdgeInsets.zero,
                height: 76,
              ),
            ),
            _FlechaDia(
              icon: Icons.chevron_right_rounded,
              tooltip: 'Día siguiente',
              onTap: onNextDay,
            ),
          ],
        ),
      ),
    );
  }
}

class _FlechaDia extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _FlechaDia({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 20,
          height: 76,
          child: Icon(
            icon,
            size: 20,
            color: Colors.white.withValues(alpha: 0.4),
          ),
        ),
      ),
    );
  }
}

/// "LUNES 21 DE DICIEMBRE" a la izquierda y "5 de 6 completadas" a la derecha.
class AdminClasesFechaLinea extends StatelessWidget {
  final String fecha;
  final String resumen;

  const AdminClasesFechaLinea({
    super.key,
    required this.fecha,
    this.resumen = '',
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
      child: Row(
        children: [
          Flexible(
            flex: 3,
            child: Text(
              fecha.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: dashDisplay(
                size: 16,
                weight: FontWeight.w700,
                letterSpacing: 1.6,
              ),
            ),
          ),
          if (resumen.isNotEmpty) ...[
            const SizedBox(width: 12),
            Flexible(
              flex: 2,
              child: Text(
                resumen,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: TextStyle(fontSize: 13, color: DashColors.muted),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Estados carga / vacío / error
// ---------------------------------------------------------------------------

/// Marcadores de posición mientras cargan los horarios.
class AdminClasesSkeleton extends StatelessWidget {
  final int filas;

  const AdminClasesSkeleton({super.key, this.filas = 5});

  @override
  Widget build(BuildContext context) {
    Widget barra(double ancho, double alto) => Container(
      width: ancho,
      height: alto,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(99),
      ),
    );

    return Semantics(
      label: 'Cargando clases',
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          for (var i = 0; i < filas; i++)
            Container(
              height: 58,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: DashColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: DashColors.line),
              ),
              child: Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.07),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  barra(52, 16),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        barra(70, 11),
                        const SizedBox(height: 7),
                        barra(100, 9),
                      ],
                    ),
                  ),
                  barra(40, 14),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Mensaje centrado con icono (sin horarios, error de carga).
class AdminClasesMensaje extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String titulo;
  final String? detalle;

  const AdminClasesMensaje({
    super.key,
    required this.icon,
    required this.titulo,
    this.color = Colors.white38,
    this.detalle,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 0, 32, 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: 0.10),
                border: Border.all(color: color.withValues(alpha: 0.25)),
              ),
              child: Icon(icon, size: 32, color: color),
            ),
            const SizedBox(height: 16),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (detalle != null) ...[
              const SizedBox(height: 6),
              Text(
                detalle!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: DashColors.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Chip de estado
// ---------------------------------------------------------------------------

class AdminEstadoChip extends StatelessWidget {
  final AdminClaseEstado estado;

  const AdminEstadoChip({super.key, required this.estado});

  @override
  Widget build(BuildContext context) {
    final color = adminColorEstado(estado);
    return Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (estado == AdminClaseEstado.enCurso) ...[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 6),
                ],
              ),
            ),
            const SizedBox(width: 7),
          ],
          Text(
            estado.etiqueta,
            maxLines: 1,
            softWrap: false,
            style: dashDisplay(
              size: 12.5,
              weight: FontWeight.w800,
              color: color,
              letterSpacing: 2,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Fila compacta
// ---------------------------------------------------------------------------

/// Fila de ~58 px para clases terminadas, próximas o suspendidas.
class AdminClaseRow extends StatelessWidget {
  final String hora;
  final String tipo;
  final String instructor;
  final AdminClaseEstado estado;
  final AdminClaseConteo conteo;
  final VoidCallback onTap;

  /// Solo para clases suspendidas: reactiva la clase en la fecha.
  final VoidCallback? onRehabilitar;

  const AdminClaseRow({
    super.key,
    required this.hora,
    required this.tipo,
    required this.instructor,
    required this.estado,
    required this.conteo,
    required this.onTap,
    this.onRehabilitar,
  });

  @override
  Widget build(BuildContext context) {
    final suspendida = estado == AdminClaseEstado.suspendida;
    final proxima = estado == AdminClaseEstado.proxima;
    final porAprobar = conteo.porAprobar;
    final barra = switch (estado) {
      AdminClaseEstado.completada => DashColors.green,
      AdminClaseEstado.proxima => DashColors.orange,
      AdminClaseEstado.suspendida => Colors.white38,
      AdminClaseEstado.enCurso => DashColors.amber,
    };

    final contenido = Row(
      children: [
        _Indicador(estado: estado, hayPorAprobar: porAprobar > 0),
        const SizedBox(width: 12),
        SizedBox(
          width: 60,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Ajustado(child: Text(hora, style: dashDisplay(size: 25))),
              if (proxima || suspendida) ...[
                const SizedBox(height: 2),
                _Ajustado(
                  child: Text(
                    estado.etiqueta,
                    style: dashDisplay(
                      size: 10.5,
                      weight: FontWeight.w700,
                      color: adminColorEstado(estado),
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tipo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                porAprobar > 0 ? '$porAprobar por aprobar' : instructor,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: porAprobar > 0 ? DashColors.amber : DashColors.muted,
                  fontWeight: porAprobar > 0 ? FontWeight.w700 : null,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: suspendida ? 40 : 54,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _Ajustado(
                alignment: Alignment.centerRight,
                child: Text(conteo.texto, style: dashDisplay(size: 20)),
              ),
              // Una clase suspendida no tiene avance que mostrar: la
              // barra cede el ancho al nombre del instructor.
              if (!suspendida) ...[
                const SizedBox(height: 5),
                DashProgressBar(value: conteo.avance, color: barra, height: 4),
              ],
            ],
          ),
        ),
      ],
    );

    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 58),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: DashColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: suspendida
                  ? DashColors.red.withValues(alpha: 0.30)
                  : DashColors.line,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Opacity(
                  opacity: suspendida ? 0.55 : 1,
                  child: contenido,
                ),
              ),
              if (onRehabilitar != null)
                Tooltip(
                  message: 'Rehabilitar en esta fecha',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onRehabilitar,
                    child: Container(
                      width: 36,
                      height: 36,
                      margin: const EdgeInsets.only(left: 6),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: DashColors.green.withValues(alpha: 0.16),
                      ),
                      child: const Icon(
                        Icons.event_available_rounded,
                        size: 19,
                        color: DashColors.green,
                      ),
                    ),
                  ),
                ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: Colors.white.withValues(alpha: 0.35),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Círculo de 24 px a la izquierda de la fila: check verde (completada),
/// reloj (próxima), bloqueo (suspendida) o reloj de arena si hay
/// confirmaciones por aprobar.
class _Indicador extends StatelessWidget {
  final AdminClaseEstado estado;
  final bool hayPorAprobar;

  const _Indicador({required this.estado, required this.hayPorAprobar});

  @override
  Widget build(BuildContext context) {
    final (IconData icono, Color color) = hayPorAprobar
        ? (Icons.hourglass_top_rounded, DashColors.amber)
        : switch (estado) {
            AdminClaseEstado.completada => (
              Icons.check_rounded,
              DashColors.green,
            ),
            AdminClaseEstado.enCurso => (
              Icons.play_arrow_rounded,
              DashColors.amber,
            ),
            AdminClaseEstado.proxima => (Icons.schedule_rounded, _azulProxima),
            AdminClaseEstado.suspendida => (
              Icons.event_busy_rounded,
              DashColors.red,
            ),
          };
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.16),
      ),
      child: Icon(icono, size: 14, color: color),
    );
  }
}

// ---------------------------------------------------------------------------
// Tarjeta grande
// ---------------------------------------------------------------------------

/// Tarjeta de la clase en curso o expandida: hora, estado, ocupación,
/// avatares y acciones. Si [lista] no es null se muestra debajo.
class AdminClaseCard extends StatelessWidget {
  final String hora;
  final String tipo;
  final String instructor;
  final AdminClaseEstado estado;
  final AdminClaseConteo conteo;

  /// Nombres de los alumnos inscritos (para los avatares).
  final List<String> inscritos;
  final bool listaVisible;

  /// Muestra/oculta la lista de alumnos (cabecera, chevron y PASAR LISTA).
  final VoidCallback onToggle;
  final VoidCallback onSuspender;
  final VoidCallback onRehabilitar;
  final Widget? lista;

  const AdminClaseCard({
    super.key,
    required this.hora,
    required this.tipo,
    required this.instructor,
    required this.estado,
    required this.conteo,
    required this.inscritos,
    required this.listaVisible,
    required this.onToggle,
    required this.onSuspender,
    required this.onRehabilitar,
    this.lista,
  });

  static const _maxAvatares = 5;

  @override
  Widget build(BuildContext context) {
    final enCurso = estado == AdminClaseEstado.enCurso;
    final suspendida = estado == AdminClaseEstado.suspendida;
    final color = adminColorEstado(estado);
    final barra = switch (estado) {
      AdminClaseEstado.completada => DashColors.green,
      AdminClaseEstado.suspendida => Colors.white38,
      AdminClaseEstado.proxima => DashColors.orange,
      AdminClaseEstado.enCurso => DashColors.amber,
    };
    final extra = inscritos.length - _maxAvatares;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: DashColors.surface,
        gradient: enCurso
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  DashColors.amber.withValues(alpha: 0.12),
                  DashColors.surface,
                ],
                stops: const [0, 0.65],
              )
            : null,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: enCurso
              ? DashColors.amber.withValues(alpha: 0.55)
              : suspendida
              ? DashColors.red.withValues(alpha: 0.45)
              : Colors.white.withValues(alpha: 0.14),
          width: enCurso ? 1.2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Resumen: tocar en cualquier parte alterna la lista de alumnos.
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onToggle,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      flex: 2,
                      child: _Ajustado(
                        child: Text(hora, style: dashDisplay(size: 34)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      flex: 3,
                      child: _Ajustado(child: AdminEstadoChip(estado: estado)),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: _Ajustado(
                        alignment: Alignment.centerRight,
                        child: Text.rich(
                          TextSpan(
                            text: '${conteo.asistieron}',
                            style: dashDisplay(size: 24),
                            children: [
                              TextSpan(
                                text: '/${conteo.cupo}',
                                style: dashDisplay(
                                  size: 16,
                                  weight: FontWeight.w700,
                                  color: DashColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      listaVisible
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 22,
                      color: Colors.white.withValues(alpha: 0.45),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  tipo.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: dashDisplay(
                    size: 20,
                    weight: FontWeight.w700,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        instructor.isEmpty ? ' ' : 'Prof. $instructor',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: DashColors.muted),
                      ),
                    ),
                    if (conteo.porAprobar > 0) ...[
                      const SizedBox(width: 8),
                      _PildoraPorAprobar(cantidad: conteo.porAprobar),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                DashProgressBar(value: conteo.avance, color: barra, height: 8),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _PilaAvatares(
                      nombres: inscritos.take(_maxAvatares).toList(),
                    ),
                    if (inscritos.isNotEmpty) const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        inscritos.isEmpty
                            ? 'Sin inscritos'
                            : extra > 0
                            ? '+$extra inscritos'
                            : '${inscritos.length} '
                                  '${inscritos.length == 1 ? 'inscrito' : 'inscritos'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: DashColors.muted),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _BotonAccion(
                  label: listaVisible ? 'OCULTAR LISTA' : 'PASAR LISTA',
                  onTap: onToggle,
                  variante: listaVisible
                      ? _VarianteBoton.neutro
                      : _VarianteBoton.primario,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: suspendida
                    ? _BotonAccion(
                        label: 'REHABILITAR',
                        onTap: onRehabilitar,
                        variante: _VarianteBoton.contornoVerde,
                      )
                    : _BotonAccion(
                        label: 'SUSPENDER',
                        onTap: onSuspender,
                        variante: _VarianteBoton.contornoRojo,
                      ),
              ),
            ],
          ),
          if (lista != null) ...[
            const SizedBox(height: 14),
            Divider(height: 1, color: color.withValues(alpha: 0.18)),
            const SizedBox(height: 14),
            lista!,
          ],
        ],
      ),
    );
  }
}

class _PildoraPorAprobar extends StatelessWidget {
  final int cantidad;

  const _PildoraPorAprobar({required this.cantidad});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: DashColors.amber.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$cantidad por aprobar',
        style: const TextStyle(
          color: DashColors.amber,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Avatares superpuestos con iniciales.
class _PilaAvatares extends StatelessWidget {
  final List<String> nombres;

  const _PilaAvatares({required this.nombres});

  @override
  Widget build(BuildContext context) {
    if (nombres.isEmpty) return const SizedBox.shrink();
    const diametro = 30.0;
    const paso = 22.0;
    return SizedBox(
      width: diametro + paso * (nombres.length - 1),
      height: diametro,
      child: Stack(
        children: [
          for (var i = 0; i < nombres.length; i++)
            Positioned(
              left: i * paso,
              child: Container(
                width: diametro,
                height: diametro,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: adminColorAvatar(nombres[i]),
                  border: Border.all(color: const Color(0xFF1B1B1B), width: 2),
                ),
                child: Text(
                  adminIniciales(nombres[i]),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

enum _VarianteBoton { primario, neutro, contornoRojo, contornoVerde }

class _BotonAccion extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final _VarianteBoton variante;

  const _BotonAccion({
    required this.label,
    required this.onTap,
    required this.variante,
  });

  @override
  Widget build(BuildContext context) {
    final radio = BorderRadius.circular(13);
    final (Color? relleno, Color? borde, Color texto) = switch (variante) {
      _VarianteBoton.primario => (DashColors.orange, null, Colors.white),
      _VarianteBoton.neutro => (
        Colors.white.withValues(alpha: 0.08),
        null,
        Colors.white.withValues(alpha: 0.85),
      ),
      _VarianteBoton.contornoRojo => (
        null,
        DashColors.red.withValues(alpha: 0.55),
        const Color(0xFFF87171),
      ),
      _VarianteBoton.contornoVerde => (
        null,
        DashColors.green.withValues(alpha: 0.55),
        const Color(0xFF34D399),
      ),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: relleno,
        borderRadius: radio,
        border: borde == null ? null : Border.all(color: borde, width: 1.5),
        boxShadow: variante == _VarianteBoton.primario
            ? [
                BoxShadow(
                  color: DashColors.orange.withValues(alpha: 0.3),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radio,
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: _Ajustado(
                  alignment: Alignment.center,
                  child: Text(
                    label,
                    style: dashDisplay(
                      size: 16,
                      color: texto,
                      letterSpacing: 2.2,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Lista de alumnos
// ---------------------------------------------------------------------------

/// Alumnos inscritos con sus acciones (confirmar / rechazar asistencia) y el
/// botón "Confirmar todos".
class AdminAlumnosLista extends StatelessWidget {
  final List<Booking> bookings;
  final void Function(Booking booking, {required bool asistio}) onDecidir;
  final VoidCallback onConfirmarTodos;

  const AdminAlumnosLista({
    super.key,
    required this.bookings,
    required this.onDecidir,
    required this.onConfirmarTodos,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const DashLabel('Alumnos inscritos'),
            Text(
              '${bookings.length}',
              style: dashDisplay(
                size: 15,
                color: Colors.white.withValues(alpha: 0.5),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (bookings.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Text(
              'No hay alumnos inscritos en esta clase',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white38, fontSize: 14),
            ),
          )
        else
          for (final b in bookings)
            AdminAlumnoFila(
              booking: b,
              onAsistio: () => onDecidir(b, asistio: true),
              onNoAsistio: () => onDecidir(b, asistio: false),
            ),
        if (adminHayPendientesDeDecision(bookings)) ...[
          const SizedBox(height: 4),
          _BotonAccion(
            label: 'Confirmar todos (asistieron)',
            onTap: onConfirmarTodos,
            variante: _VarianteBoton.contornoVerde,
          ),
        ],
      ],
    );
  }
}

class AdminAlumnoFila extends StatelessWidget {
  final Booking booking;
  final VoidCallback onAsistio;
  final VoidCallback onNoAsistio;

  const AdminAlumnoFila({
    super.key,
    required this.booking,
    required this.onAsistio,
    required this.onNoAsistio,
  });

  @override
  Widget build(BuildContext context) {
    final e = adminEstadoDeReserva(booking);
    final acento = e.acento;
    final color = adminColorAvatar(booking.userName);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
      decoration: BoxDecoration(
        color:
            acento?.withValues(alpha: 0.08) ??
            Colors.white.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: acento?.withValues(alpha: 0.28) ?? DashColors.line,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.22),
              border: Border.all(color: color.withValues(alpha: 0.6)),
            ),
            child: Text(
              adminIniciales(booking.userName),
              style: dashDisplay(size: 14, color: color, letterSpacing: 0.5),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  booking.userName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: booking.status == BookingStatus.attended
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.85),
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (e.detalle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    e.detalle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: e.colorDetalle,
                      height: 1.2,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (e.decidido)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Icon(e.icono, size: 22, color: e.colorIcono),
            )
          else ...[
            _BotonCircular(
              icon: Icons.check_rounded,
              color: DashColors.green,
              tooltip: 'Confirmar (asistió)',
              onTap: onAsistio,
            ),
            _BotonCircular(
              icon: Icons.close_rounded,
              color: DashColors.red,
              tooltip: 'Rechazar (no asistió)',
              onTap: onNoAsistio,
            ),
          ],
        ],
      ),
    );
  }
}

class _BotonCircular extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  const _BotonCircular({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color.withValues(alpha: 0.16),
                border: Border.all(color: color.withValues(alpha: 0.4)),
              ),
              child: Icon(icon, size: 20, color: color),
            ),
          ),
        ),
      ),
    );
  }
}
