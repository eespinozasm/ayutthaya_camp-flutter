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
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  height: 1,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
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

enum DashButtonKind { primary, secondary, success, danger, ghost }

/// Botón estándar de la app: texto en fuente display, mayúsculas, con
/// variantes y estado de carga.
class DashButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final DashButtonKind kind;
  final bool loading;
  final double height;
  final double fontSize;

  const DashButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.kind = DashButtonKind.primary,
    this.loading = false,
    this.height = 52,
    this.fontSize = 18,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final (Color bg, Color fg, Color? border, Color? glow) = switch (kind) {
      DashButtonKind.primary => (
        DashColors.orange,
        Colors.white,
        null,
        DashColors.orange,
      ),
      DashButtonKind.success => (
        DashColors.green,
        Colors.white,
        null,
        DashColors.green,
      ),
      DashButtonKind.secondary => (
        Colors.transparent,
        Colors.white.withValues(alpha: 0.88),
        Colors.white.withValues(alpha: 0.16),
        null,
      ),
      DashButtonKind.danger => (
        Colors.transparent,
        const Color(0xFFF87171),
        DashColors.red.withValues(alpha: 0.5),
        null,
      ),
      DashButtonKind.ghost => (
        Colors.transparent,
        DashColors.orange,
        null,
        null,
      ),
    };

    final solid =
        kind == DashButtonKind.primary || kind == DashButtonKind.success;
    final background = enabled
        ? bg
        : (solid ? Colors.white.withValues(alpha: 0.08) : Colors.transparent);
    final foreground = enabled ? fg : Colors.white.withValues(alpha: 0.38);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onPressed : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: height,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(14),
          border: border != null
              ? Border.all(
                  color: enabled
                      ? border
                      : Colors.white.withValues(alpha: 0.08),
                  width: 1.5,
                )
              : null,
          boxShadow: enabled && glow != null
              ? [
                  BoxShadow(
                    color: glow.withValues(alpha: 0.32),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ]
              : null,
        ),
        child: loading
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: solid ? Colors.white : DashColors.orange,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20, color: foreground),
                    const SizedBox(width: 9),
                  ],
                  Flexible(
                    child: Text(
                      label.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: dashDisplay(
                        size: fontSize,
                        color: foreground,
                        letterSpacing: 2.4,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Campo de texto con la etiqueta siempre visible dentro del borde.
class DashTextField extends StatelessWidget {
  final TextEditingController? controller;
  final String label;
  final String? hint;
  final IconData? icon;
  final Widget? suffix;
  final bool obscureText;
  final bool enabled;
  final bool readOnly;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onTap;
  final int maxLines;
  final int? maxLength;
  final Iterable<String>? autofillHints;
  final FocusNode? focusNode;
  final TextCapitalization textCapitalization;

  const DashTextField({
    super.key,
    this.controller,
    required this.label,
    this.hint,
    this.icon,
    this.suffix,
    this.obscureText = false,
    this.enabled = true,
    this.readOnly = false,
    this.keyboardType,
    this.textInputAction,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.onTap,
    this.maxLines = 1,
    this.maxLength,
    this.autofillHints,
    this.focusNode,
    this.textCapitalization = TextCapitalization.none,
  });

  OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) {
    final trailing =
        suffix ??
        (icon != null
            ? Icon(
                icon,
                size: 20,
                color: enabled
                    ? Colors.white.withValues(alpha: 0.5)
                    : Colors.white.withValues(alpha: 0.25),
              )
            : null);
    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      enabled: enabled,
      readOnly: readOnly,
      obscureText: obscureText,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      validator: validator,
      onChanged: onChanged,
      onFieldSubmitted: onSubmitted,
      onTap: onTap,
      maxLines: obscureText ? 1 : maxLines,
      maxLength: maxLength,
      autofillHints: autofillHints,
      textCapitalization: textCapitalization,
      cursorColor: DashColors.orange,
      style: TextStyle(
        color: enabled ? Colors.white : Colors.white.withValues(alpha: 0.55),
        fontSize: 16,
      ),
      decoration: InputDecoration(
        labelText: label.toUpperCase(),
        hintText: hint,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: dashDisplay(
          size: 14,
          weight: FontWeight.w700,
          color: Colors.white.withValues(alpha: 0.55),
          letterSpacing: 2,
        ),
        floatingLabelStyle: dashDisplay(
          size: 14,
          weight: FontWeight.w700,
          color: Colors.white.withValues(alpha: 0.6),
          letterSpacing: 2,
        ),
        hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
        counterStyle: TextStyle(color: DashColors.muted, fontSize: 12),
        errorStyle: const TextStyle(color: Color(0xFFF87171), fontSize: 12.5),
        suffixIcon: trailing == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(right: 6),
                child: trailing,
              ),
        suffixIconConstraints: const BoxConstraints(
          minWidth: 40,
          minHeight: 40,
        ),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.04),
        contentPadding: const EdgeInsets.fromLTRB(16, 18, 12, 14),
        border: _border(DashColors.line),
        enabledBorder: _border(DashColors.line),
        disabledBorder: _border(DashColors.line),
        focusedBorder: _border(DashColors.orange.withValues(alpha: 0.8), 1.5),
        errorBorder: _border(DashColors.red.withValues(alpha: 0.7)),
        focusedErrorBorder: _border(DashColors.red, 1.5),
      ),
    );
  }
}

/// Hoja inferior estándar (reemplaza a los AlertDialog): fondo oscuro, borde
/// superior redondeado y asa. El contenido lo define [builder].
Future<T?> showDashSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool isDismissible = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: isDismissible,
    enableDrag: isDismissible,
    backgroundColor: const Color(0xFF171717),
    barrierColor: Colors.black.withValues(alpha: 0.6),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              builder(ctx),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Espacio mínimo que deben dejar al final los scrolls de las pantallas que
/// viven bajo la barra inferior flotante. Con `Scaffold.extendBody` el
/// `MediaQuery.padding.bottom` del cuerpo ya incluye la altura de la barra.
double dashNavClearance(BuildContext context, {double extra = 16}) =>
    MediaQuery.paddingOf(context).bottom + extra;
