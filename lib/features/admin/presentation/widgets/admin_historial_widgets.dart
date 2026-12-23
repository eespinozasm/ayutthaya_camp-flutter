import 'package:flutter/material.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import '../../../bookings/models/booking.dart';
import '../../../growth/presentation/growth_tiers.dart';
import 'admin_historial_logic.dart';

/// Colores de chip del rediseño (mockups/paginas_restantes.html, `.chip`).
enum AdminTone {
  orange(Color(0xFFFF6A00), Color(0xFFFF9A55)),
  green(Color(0xFF10B981), Color(0xFF34D399)),
  amber(Color(0xFFFBBF24), Color(0xFFFBBF24)),
  red(Color(0xFFEF4444), Color(0xFFF87171)),
  blue(Color(0xFF60A5FA), Color(0xFF8EBBFF)),
  purple(Color(0xFFA78BFA), Color(0xFFC4B5FD)),
  gray(Color(0xFFFFFFFF), Color(0xA6FFFFFF));

  /// Color base: el fondo del chip es este color al 16 % (gris al 8 %).
  final Color base;

  /// Color del texto y del icono.
  final Color text;

  const AdminTone(this.base, this.text);

  Color get background =>
      base.withValues(alpha: this == AdminTone.gray ? 0.08 : 0.16);
}

/// Chip de estado o de tipo: un solo color, texto en mayúsculas y un icono
/// opcional.
class AdminToneChip extends StatelessWidget {
  final String label;
  final AdminTone tone;
  final IconData? icon;

  /// Versión más angosta para filas con poco ancho (tipo de pago en 375 pt).
  final bool compact;

  const AdminToneChip({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: compact ? 22 : 24,
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 10),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: tone.text),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: dashDisplay(
                size: compact ? 12 : 13,
                color: tone.text,
                letterSpacing: compact ? 0.9 : 1.3,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tono e icono del chip de cada estado del historial.
({AdminTone tone, IconData icon}) estiloDeEstado(HistorialEstado estado) {
  return switch (estado) {
    HistorialEstado.asistio => (
      tone: AdminTone.green,
      icon: Icons.check_rounded,
    ),
    HistorialEstado.noAsistio => (
      tone: AdminTone.red,
      icon: Icons.close_rounded,
    ),
    HistorialEstado.rechazada => (
      tone: AdminTone.red,
      icon: Icons.block_rounded,
    ),
    HistorialEstado.porAprobar => (
      tone: AdminTone.amber,
      icon: Icons.hourglass_top_rounded,
    ),
    HistorialEstado.cancelada => (
      tone: AdminTone.gray,
      icon: Icons.event_busy_rounded,
    ),
    HistorialEstado.sinResolver => (
      tone: AdminTone.gray,
      icon: Icons.help_outline_rounded,
    ),
    HistorialEstado.agendada => (
      tone: AdminTone.orange,
      icon: Icons.event_available_rounded,
    ),
  };
}

/// Encabezado de una pantalla "pushed": botón atrás, título en display y
/// subtítulo.
class AdminHistorialHeader extends StatelessWidget {
  final String title;
  final String? subtitle;

  const AdminHistorialHeader({super.key, required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final sub = subtitle;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Row(
        children: [
          DashRoundButton(
            key: const ValueKey('admin-historial-back'),
            icon: Icons.chevron_left_rounded,
            tooltip: 'Volver',
            onTap: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: dashDisplay(size: 30, letterSpacing: 0.6),
                ),
                if (sub != null && sub.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: DashColors.muted),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta de rango: ilustración del tier, nombre del rango, avance en la
/// división y las cifras del historial.
class AdminHistorialRankCard extends StatelessWidget {
  final HistorialResumen resumen;

  const AdminHistorialRankCard({super.key, required this.resumen});

  @override
  Widget build(BuildContext context) {
    final tier = tierParaRango(resumen.rango.index);
    final validas = resumen.clasesValidas;

    return DashCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 52,
                height: 64,
                child: tier.ilustracion(height: 64),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const DashLabel('Rango'),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        resumen.rango.nombre.toUpperCase(),
                        key: const ValueKey('admin-historial-rango'),
                        maxLines: 1,
                        style: dashDisplay(
                          size: 28,
                          color: tier.color,
                          letterSpacing: 1.7,
                          height: 1.05,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    DashProgressBar(
                      key: const ValueKey('admin-historial-progreso'),
                      value: resumen.progreso,
                      color: tier.color,
                      height: 7,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                validas == 1 ? '1 clase\nválida' : '$validas clases\nválidas',
                key: const ValueKey('admin-historial-validas'),
                textAlign: TextAlign.right,
                style: TextStyle(fontSize: 12, color: DashColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _StatTile(
                key: const ValueKey('admin-historial-stat-total'),
                value: resumen.total,
                label: 'Total',
                color: Colors.white,
              ),
              const SizedBox(width: 8),
              _StatTile(
                key: const ValueKey('admin-historial-stat-asistidas'),
                value: resumen.asistidas,
                label: 'Asistidas',
                color: AdminTone.green.text,
              ),
              const SizedBox(width: 8),
              _StatTile(
                key: const ValueKey('admin-historial-stat-no-asistio'),
                value: resumen.noAsistidas,
                label: 'No asistió',
                color: AdminTone.red.text,
              ),
              if (resumen.pendientes > 0) ...[
                const SizedBox(width: 8),
                _StatTile(
                  key: const ValueKey('admin-historial-stat-pendientes'),
                  value: resumen.pendientes,
                  label: resumen.pendientes == 1 ? 'Pendiente' : 'Pendientes',
                  color: AdminTone.amber.text,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final int value;
  final String label;
  final Color color;

  const _StatTile({
    super.key,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: const Color(0xFF232323),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('$value', style: dashDisplay(size: 26, color: color)),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(fontSize: 11.5, color: DashColors.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Título de un mes ("Diciembre 2026") con una línea que se extiende.
class AdminHistorialMonthLabel extends StatelessWidget {
  final String titulo;

  const AdminHistorialMonthLabel(this.titulo, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 16, 2, 9),
      child: Row(
        children: [
          DashLabel(titulo),
          const SizedBox(width: 10),
          Expanded(child: Container(height: 1, color: DashColors.line)),
        ],
      ),
    );
  }
}

/// Fila de una reserva: bloque del día, "Tipo · HH:mm", instructor y un solo
/// chip de estado.
class AdminHistorialRow extends StatelessWidget {
  final Booking booking;

  /// Solo para tests; por defecto usa la hora actual.
  final DateTime? now;

  const AdminHistorialRow({super.key, required this.booking, this.now});

  @override
  Widget build(BuildContext context) {
    final estado = estadoDeReserva(booking, now: now);
    final estilo = estiloDeEstado(estado);
    final instructor = booking.instructor.trim();
    final dia = booking.classDate;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: DashColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DashColors.line),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 46,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${dia.day}', style: dashDisplay(size: 24)),
                const SizedBox(height: 2),
                Text(
                  dashWeekdayShort[dia.weekday - 1],
                  style: dashDisplay(
                    size: 11,
                    weight: FontWeight.w700,
                    color: DashColors.muted,
                    letterSpacing: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${booking.scheduleType} · ${horaHHmm(booking.scheduleTime)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
                if (instructor.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    instructor,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: DashColors.muted),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          AdminToneChip(
            label: estado.label,
            tone: estilo.tone,
            icon: estilo.icon,
          ),
        ],
      ),
    );
  }
}

/// Mensaje centrado (vacío o error) con el estilo del panel.
class AdminHistorialMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;

  const AdminHistorialMessage({
    super.key,
    required this.icon,
    required this.title,
    this.message,
  });

  @override
  Widget build(BuildContext context) {
    final texto = message;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: DashColors.surface,
              border: Border.all(color: DashColors.line),
            ),
            child: Icon(icon, size: 28, color: DashColors.muted),
          ),
          const SizedBox(height: 16),
          Text(
            title.toUpperCase(),
            textAlign: TextAlign.center,
            style: dashDisplay(size: 22, letterSpacing: 0.8, height: 1.1),
          ),
          if (texto != null) ...[
            const SizedBox(height: 6),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: DashColors.muted),
            ),
          ],
        ],
      ),
    );
  }
}

/// Contenido del historial para una lista de reservas ya cargada: tarjeta
/// de rango, reservas agrupadas por mes (la más reciente primero) o el
/// estado vacío.
class AdminHistorialContent extends StatelessWidget {
  final List<Booking> bookings;
  final DateTime? now;

  /// Va antes del historial (la membresía, para los dueños).
  final Widget? encabezado;

  const AdminHistorialContent({
    super.key,
    required this.bookings,
    this.now,
    this.encabezado,
  });

  @override
  Widget build(BuildContext context) {
    final ordenadas = ordenarReservasHistorial(bookings);
    final resumen = resumirHistorial(ordenadas);
    final meses = agruparReservasPorMes(ordenadas);

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      children: [
        if (encabezado != null) ...[encabezado!, const SizedBox(height: 12)],
        AdminHistorialRankCard(resumen: resumen),
        if (ordenadas.isEmpty)
          const AdminHistorialMessage(
            icon: Icons.history_rounded,
            title: 'Sin reservas',
            message: 'Este alumno aún no tiene reservas registradas',
          )
        else
          for (final mes in meses) ...[
            AdminHistorialMonthLabel(mes.titulo),
            for (final reserva in mes.reservas)
              AdminHistorialRow(booking: reserva, now: now),
          ],
      ],
    );
  }
}
