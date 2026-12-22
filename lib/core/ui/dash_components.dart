import 'package:flutter/material.dart';

import 'dash_style.dart';

/// Primitivas compartidas del rediseño (alumno y panel admin). Visual de
/// referencia: mockups/agendar_mejora.html y mockups/admin_mejora.html.

const dashWeekdayShort = ['LUN', 'MAR', 'MIÉ', 'JUE', 'VIE', 'SÁB', 'DOM'];

const dashWeekdaysLong = [
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
  'Domingo',
];

const dashMonthsLong = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

/// "Lunes 21 de diciembre".
String dashFechaLarga(DateTime d) =>
    '${dashWeekdaysLong[d.weekday - 1]} ${d.day} de ${dashMonthsLong[d.month - 1]}';

/// Botón circular de 44 px con icono y contador opcional (campana, QR,
/// refrescar...).
class DashRoundButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final int badge;
  final String? tooltip;

  const DashRoundButton({
    super.key,
    required this.icon,
    this.onTap,
    this.badge = 0,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final button = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 48,
        height: 48,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: DashColors.surface,
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              ),
              child: Icon(
                icon,
                size: 22,
                color: Colors.white.withValues(alpha: 0.88),
              ),
            ),
            if (badge > 0)
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 19),
                  height: 19,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: DashColors.red,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: DashColors.bg, width: 2),
                  ),
                  child: Text(
                    badge > 99 ? '99+' : '$badge',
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
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

/// Encabezado de pantalla: título grande, subtítulo opcional y acciones.
class DashPageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final EdgeInsetsGeometry padding;

  const DashPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.padding = const EdgeInsets.fromLTRB(20, 8, 20, 0),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: dashDisplay(size: 34, letterSpacing: 0.7),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: TextStyle(fontSize: 13, color: DashColors.muted),
                  ),
                ],
              ],
            ),
          ),
          for (var i = 0; i < actions.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            actions[i],
          ],
        ],
      ),
    );
  }
}

/// Etiqueta de sección con un elemento opcional a la derecha.
class DashSectionHeader extends StatelessWidget {
  final String label;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  const DashSectionHeader(
    this.label, {
    super.key,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(2, 13, 2, 8),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [DashLabel(label), if (trailing != null) trailing!],
      ),
    );
  }
}

/// Selector segmentado en forma de píldora (reemplaza a las pestañas).
class DashSegmented extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final EdgeInsetsGeometry margin;

  const DashSegmented({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.margin = const EdgeInsets.fromLTRB(18, 14, 18, 0),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: Container(
        height: 48,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: DashColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: DashColors.line),
        ),
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == index
                          ? DashColors.orange
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: i == index
                          ? [
                              BoxShadow(
                                color: DashColors.orange.withValues(
                                  alpha: 0.35,
                                ),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ]
                          : null,
                    ),
                    child: Text(
                      labels[i].toUpperCase(),
                      style: dashDisplay(
                        size: 16,
                        weight: FontWeight.w700,
                        color: i == index ? Colors.white : DashColors.muted,
                        letterSpacing: 2.2,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Chip de filtro con contador y punto de color opcionales.
class DashFilterChip extends StatelessWidget {
  final String label;
  final int? count;
  final Color? dot;
  final bool selected;
  final VoidCallback? onTap;

  const DashFilterChip({
    super.key,
    required this.label,
    this.count,
    this.dot,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: selected ? DashColors.orange : DashColors.surface,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(
            color: selected ? DashColors.orange : DashColors.line,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: DashColors.orange.withValues(alpha: 0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dot != null && !selected) ...[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style: dashDisplay(
                size: 16,
                weight: FontWeight.w700,
                color: selected
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.75),
                letterSpacing: 1.3,
              ),
            ),
            if (count != null) ...[
              const SizedBox(width: 8),
              Text(
                '$count',
                style: dashDisplay(
                  size: 15,
                  color: selected
                      ? Colors.white.withValues(alpha: 0.85)
                      : Colors.white.withValues(alpha: 0.5),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum DashDeltaKind { up, down, neutral }

/// Etiqueta de variación (▲ +8%).
class DashDeltaChip extends StatelessWidget {
  final String text;
  final DashDeltaKind kind;

  const DashDeltaChip(this.text, {super.key, this.kind = DashDeltaKind.up});

  @override
  Widget build(BuildContext context) {
    final (Color fg, IconData? icon) = switch (kind) {
      DashDeltaKind.up => (const Color(0xFF34D399), Icons.trending_up_rounded),
      DashDeltaKind.down => (
        const Color(0xFFF87171),
        Icons.trending_down_rounded,
      ),
      DashDeltaKind.neutral => (Colors.white70, null),
    };
    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: kind == DashDeltaKind.neutral
            ? Colors.white.withValues(alpha: 0.08)
            : fg.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: dashDisplay(
              size: 13,
              color: fg,
              letterSpacing: 0.8,
              weight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta de métrica: línea de acento arriba, etiqueta, cifra grande,
/// subtítulo y una etiqueta opcional de variación.
class DashKpiCard extends StatelessWidget {
  final Color accent;
  final String label;
  final String value;
  final String? unit;
  final String? sub;
  final Widget? chip;

  const DashKpiCard({
    super.key,
    required this.accent,
    required this.label,
    required this.value,
    this.unit,
    this.sub,
    this.chip,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 93),
      decoration: BoxDecoration(
        color: DashColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: DashColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            left: -30,
            top: -40,
            child: Container(
              width: 110,
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    accent.withValues(alpha: 0.18),
                    accent.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: Container(height: 3, color: accent),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: dashDisplay(
                    size: 13,
                    weight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.55),
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text.rich(
                          TextSpan(
                            text: value,
                            style: dashDisplay(size: 40),
                            children: [
                              if (unit != null)
                                TextSpan(
                                  text: ' $unit',
                                  style: dashDisplay(
                                    size: 18,
                                    weight: FontWeight.w700,
                                    color: Colors.white.withValues(alpha: 0.5),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (chip != null) ...[const SizedBox(width: 8), chip!],
                  ],
                ),
                if (sub != null && sub!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    sub!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: DashColors.muted),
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

/// Barra de progreso redondeada.
class DashProgressBar extends StatelessWidget {
  final double value;
  final Color color;
  final double height;

  const DashProgressBar({
    super.key,
    required this.value,
    this.color = DashColors.orange,
    this.height = 6,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: LinearProgressIndicator(
        value: value.isNaN ? 0 : value.clamp(0.0, 1.0),
        minHeight: height,
        backgroundColor: Colors.white.withValues(alpha: 0.10),
        valueColor: AlwaysStoppedAnimation(color),
      ),
    );
  }
}

/// Ítem de la barra inferior: icono dentro de una píldora que se tiñe de
/// naranja cuando está seleccionado.
class DashNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const DashNavItem({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? DashColors.orange
        : Colors.white.withValues(alpha: 0.5);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 56,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected
                    ? DashColors.orange.withValues(alpha: 0.16)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, size: 25, color: color),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 12,
                height: 1,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Un día de la tira semanal.
class DashDay {
  final DateTime date;

  /// Etiqueta superior (LUN, HOY...).
  final String label;
  final bool selected;
  final bool today;

  /// Día sin clases (feriado/domingo): se muestra atenuado.
  final bool disabled;

  /// Puntos bajo el número (p. ej. gris = hay clases, ámbar = tienes una).
  final List<Color> dots;

  const DashDay({
    required this.date,
    required this.label,
    this.selected = false,
    this.today = false,
    this.disabled = false,
    this.dots = const [],
  });
}

/// Tira de 7 días con selección. Un día seleccionado se pinta en naranja y
/// hoy se marca con un borde.
class DashDayStrip extends StatelessWidget {
  final List<DashDay> days;
  final ValueChanged<DateTime> onSelect;
  final EdgeInsetsGeometry padding;
  final double height;

  const DashDayStrip({
    super.key,
    required this.days,
    required this.onSelect,
    this.padding = const EdgeInsets.fromLTRB(18, 16, 18, 0),
    this.height = 80,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          for (var i = 0; i < days.length; i++) ...[
            if (i > 0) const SizedBox(width: 7),
            Expanded(
              child: _DashDayCell(
                day: days[i],
                height: height,
                onTap: () => onSelect(days[i].date),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DashDayCell extends StatelessWidget {
  final DashDay day;
  final double height;
  final VoidCallback onTap;

  const _DashDayCell({
    required this.day,
    required this.height,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final sel = day.selected;
    final labelColor = sel
        ? Colors.white.withValues(alpha: 0.85)
        : day.today
        ? DashColors.orange
        : Colors.white.withValues(alpha: 0.5);

    return Opacity(
      opacity: day.disabled && !sel ? 0.38 : 1,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: height,
          decoration: BoxDecoration(
            color: sel ? null : DashColors.surface,
            gradient: sel
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFFF7A1A), Color(0xFFE85A0A)],
                  )
                : null,
            borderRadius: BorderRadius.circular(18),
            border: sel
                ? null
                : Border.all(
                    color: day.today
                        ? DashColors.orange.withValues(alpha: 0.75)
                        : DashColors.line,
                    width: day.today ? 1.5 : 1,
                  ),
            boxShadow: sel
                ? [
                    BoxShadow(
                      color: DashColors.orange.withValues(alpha: 0.35),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                day.label,
                style: dashDisplay(
                  size: 12,
                  weight: FontWeight.w700,
                  color: labelColor,
                  letterSpacing: 1.7,
                ),
              ),
              const SizedBox(height: 2),
              Text('${day.date.day}', style: dashDisplay(size: 27)),
              const SizedBox(height: 4),
              SizedBox(
                height: 6,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final c in day.dots)
                      Container(
                        width: 5,
                        height: 5,
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        decoration: BoxDecoration(
                          color: sel ? Colors.white.withValues(alpha: 0.85) : c,
                          shape: BoxShape.circle,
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
