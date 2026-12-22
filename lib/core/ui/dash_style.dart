import 'package:flutter/material.dart';

/// Paleta y primitivas visuales del inicio del alumno.
class DashColors {
  DashColors._();

  static const bg = Color(0xFF0F0F0F);
  static const surface = Color(0xFF1A1A1A);
  static const orange = Color(0xFFFF6A00);
  static const orangeSoft = Color(0xFFFF8534);
  static const green = Color(0xFF10B981);
  static const amber = Color(0xFFFBBF24);
  static const red = Color(0xFFEF4444);

  static Color get line => Colors.white.withValues(alpha: 0.07);
  static Color get muted => Colors.white.withValues(alpha: 0.55);
}

const dashDisplayFont = 'BarlowCondensed';

/// Estilo de títulos y cifras grandes (Barlow Condensed, 700/800).
TextStyle dashDisplay({
  required double size,
  FontWeight weight = FontWeight.w800,
  Color color = Colors.white,
  double letterSpacing = 0,
  double height = 1,
}) {
  return TextStyle(
    fontFamily: dashDisplayFont,
    fontSize: size,
    fontWeight: weight,
    color: color,
    letterSpacing: letterSpacing,
    height: height,
  );
}

/// Etiqueta de sección en mayúsculas pequeñas con tracking amplio.
class DashLabel extends StatelessWidget {
  final String text;
  final Color? color;

  const DashLabel(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: dashDisplay(
        size: 13,
        weight: FontWeight.w700,
        color: color ?? Colors.white.withValues(alpha: 0.5),
        letterSpacing: 2.6,
      ),
    );
  }
}

/// Tarjeta base del inicio: superficie oscura, borde fino, radio 22.
class DashCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Gradient? gradient;
  final VoidCallback? onTap;

  const DashCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.gradient,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: DashColors.surface,
        gradient: gradient,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: DashColors.line),
      ),
      child: child,
    );
    if (onTap == null) return card;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: card,
    );
  }
}
