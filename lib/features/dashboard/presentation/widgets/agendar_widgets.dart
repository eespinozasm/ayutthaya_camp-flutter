import 'package:flutter/material.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import 'agendar_logic.dart';

const _verdeChip = Color(0xFF34D399);

/// Encabezado de la pantalla: título grande y, a la derecha, una acción
/// (el botón del mes). Mismo estilo que `DashPageHeader`, pero el título se
/// reduce en lugar de cortarse con "..." cuando no cabe junto al botón (en
/// 375 pt "AGENDAR CLASE" y "DIC 2026" no entran a tamaño completo).
class AgendarHeader extends StatelessWidget {
  final String title;
  final Widget? action;

  const AgendarHeader({super.key, required this.title, this.action});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  title.toUpperCase(),
                  maxLines: 1,
                  style: dashDisplay(size: 34, letterSpacing: 0.7),
                ),
              ),
            ),
          ),
          if (action != null) ...[const SizedBox(width: 12), action!],
        ],
      ),
    );
  }
}

/// Botón-píldora del encabezado ("DIC 2026 ▾") que abre el calendario del mes.
class AgendarMonthButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const AgendarMonthButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Abrir calendario del mes',
      child: Material(
        color: DashColors.surface,
        shape: StadiumBorder(
          side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 42,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.calendar_month_rounded,
                  size: 18,
                  color: DashColors.orange,
                ),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: dashDisplay(
                    size: 16,
                    weight: FontWeight.w700,
                    letterSpacing: 2.2,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 20,
                  color: Colors.white.withValues(alpha: 0.55),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tira de 7 días que además cambia de semana al deslizar horizontalmente.
class AgendarWeekStrip extends StatelessWidget {
  final List<DashDay> days;
  final ValueChanged<DateTime> onSelect;
  final VoidCallback? onPrevWeek;
  final VoidCallback? onNextWeek;

  const AgendarWeekStrip({
    super.key,
    required this.days,
    required this.onSelect,
    this.onPrevWeek,
    this.onNextWeek,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (details) {
        final v = details.primaryVelocity ?? 0;
        if (v <= -250) {
          onNextWeek?.call();
        } else if (v >= 250) {
          onPrevWeek?.call();
        }
      },
      child: DashDayStrip(days: days, onSelect: onSelect, height: 84),
    );
  }
}

/// Fecha larga del día elegido y, a la derecha, el chip del plan.
class AgendarDateBar extends StatelessWidget {
  /// Ej: "Martes 22 de diciembre" (ver `dashFechaLarga`).
  final String fecha;
  final Widget? trailing;

  const AgendarDateBar({super.key, required this.fecha, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  fecha.toUpperCase(),
                  maxLines: 1,
                  style: dashDisplay(
                    size: 17,
                    weight: FontWeight.w700,
                    letterSpacing: 1.7,
                  ),
                ),
              ),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 10), trailing!],
        ],
      ),
    );
  }
}

/// Chip del plan: verde "Plan ilimitado" o ámbar "X de Y clases" con mini
/// barra. [clasesPorMes] null significa plan ilimitado.
class AgendarPlanChip extends StatelessWidget {
  final int? clasesPorMes;
  final int usadas;

  const AgendarPlanChip({
    super.key,
    required this.clasesPorMes,
    required this.usadas,
  });

  @override
  Widget build(BuildContext context) {
    final limite = clasesPorMes;
    if (limite == null) {
      return _chip(
        fondo: DashColors.green.withValues(alpha: 0.14),
        borde: DashColors.green.withValues(alpha: 0.35),
        children: const [
          Icon(Icons.all_inclusive_rounded, size: 16, color: _verdeChip),
          SizedBox(width: 7),
          _ChipTexto('Plan ilimitado', _verdeChip),
        ],
      );
    }

    // Ámbar mientras quedan clases; rojo cuando ya se usaron todas.
    final color = usadas >= limite ? DashColors.red : DashColors.amber;
    return _chip(
      fondo: color.withValues(alpha: 0.12),
      borde: color.withValues(alpha: 0.35),
      children: [
        _ChipTexto(textoPlanLimitado(usadas, limite), color),
        const SizedBox(width: 7),
        SizedBox(
          width: 34,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(9),
            child: LinearProgressIndicator(
              value: fraccionPlan(usadas, limite),
              minHeight: 5,
              backgroundColor: color.withValues(alpha: 0.25),
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ),
      ],
    );
  }

  Widget _chip({
    required Color fondo,
    required Color borde,
    required List<Widget> children,
  }) {
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: borde),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

class _ChipTexto extends StatelessWidget {
  final String texto;
  final Color color;

  const _ChipTexto(this.texto, this.color);

  @override
  Widget build(BuildContext context) {
    return Text(
      texto,
      maxLines: 1,
      style: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: color,
      ),
    );
  }
}

/// Encabezado de franja ("MAÑANA ———") sobre la lista de clases.
class AgendarGrupoLabel extends StatelessWidget {
  final String texto;

  const AgendarGrupoLabel(this.texto, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 9),
      child: Row(
        children: [
          DashLabel(texto),
          const SizedBox(width: 10),
          Expanded(child: Container(height: 1, color: DashColors.line)),
        ],
      ),
    );
  }
}

/// Estado vacío: el día elegido no tiene clases.
class AgendarEmptyState extends StatelessWidget {
  const AgendarEmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: DashColors.surface,
                border: Border.all(color: DashColors.line),
              ),
              child: Icon(
                Icons.event_busy_rounded,
                size: 34,
                color: Colors.white.withValues(alpha: 0.35),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No hay clases disponibles\npara este día',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.5),
                fontSize: 16,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Estado de error al cargar los horarios.
class AgendarErrorState extends StatelessWidget {
  final String mensaje;

  const AgendarErrorState({super.key, required this.mensaje});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: DashColors.red.withValues(alpha: 0.10),
                border: Border.all(
                  color: DashColors.red.withValues(alpha: 0.35),
                ),
              ),
              child: const Icon(
                Icons.error_outline_rounded,
                size: 34,
                color: DashColors.red,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Error al cargar clases',
              textAlign: TextAlign.center,
              style: dashDisplay(size: 24, letterSpacing: 0.8),
            ),
            const SizedBox(height: 12),
            SelectableText(
              mensaje,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
                fontSize: 12,
              ),
            ),
            if (mensaje.contains('index')) ...[
              const SizedBox(height: 16),
              const Text(
                'Necesitas crear un índice en Firestore.\nCopia el link del error y ábrelo en tu navegador.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: DashColors.orange,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
