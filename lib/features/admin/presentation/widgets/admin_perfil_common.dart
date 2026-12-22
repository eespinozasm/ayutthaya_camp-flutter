import 'package:flutter/material.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';

/// Piezas compartidas por las pantallas del flujo Perfil del panel admin
/// (Perfil, Código QR, Anuncios y Crear administrador).

/// Acentos de los accesos del perfil que no están en [DashColors].
class AdminAccent {
  AdminAccent._();

  static const blue = Color(0xFF60A5FA);
  static const purple = Color(0xFFA78BFA);
}

/// Encabezado de las pantallas "pushed" del admin: botón atrás, título en
/// display y un subtítulo.
class AdminPushedHeader extends StatelessWidget {
  final String title;
  final String? subtitle;

  /// Por defecto cierra la pantalla (`Navigator.maybePop`).
  final VoidCallback? onBack;

  const AdminPushedHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 20, 0),
      child: Row(
        children: [
          DashRoundButton(
            icon: Icons.chevron_left_rounded,
            tooltip: 'Volver',
            onTap: onBack ?? () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: dashDisplay(size: 30, letterSpacing: 0.6),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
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

/// Chip de estado en mayúsculas (Administrador, Activo, Inactivo...).
class AdminChip extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;

  const AdminChip({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
  });

  /// Naranja (rol).
  const AdminChip.orange(String label, {Key? key})
    : this(
        key: key,
        label: label,
        background: const Color(0x29FF6A00),
        foreground: const Color(0xFFFF9A55),
      );

  /// Verde (activo).
  const AdminChip.green(String label, {Key? key})
    : this(
        key: key,
        label: label,
        background: const Color(0x2910B981),
        foreground: const Color(0xFF34D399),
      );

  /// Gris (inactivo).
  const AdminChip.gray(String label, {Key? key})
    : this(
        key: key,
        label: label,
        background: const Color(0x14FFFFFF),
        foreground: const Color(0xA6FFFFFF),
      );

  @override
  Widget build(BuildContext context) {
    // Center(widthFactor: 1): el chip mide lo que su texto aunque el padre
    // lo estire (en una Column) o le dé todo el ancho.
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          label.toUpperCase(),
          maxLines: 1,
          style: dashDisplay(
            size: 13,
            color: foreground,
            letterSpacing: 1.3,
            height: 1.1,
          ),
        ),
      ),
    );
  }
}

enum AdminFitButtonKind { primary, secondary, danger }

/// Botón con el aspecto de `DashButton` cuya etiqueta se reduce para caber
/// (en lugar de cortarse con "…") y que puede mostrar un indicador de carga
/// junto a la etiqueta ("Creando…").
class AdminFitButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AdminFitButtonKind kind;
  final bool loading;
  final double height;
  final double fontSize;
  final double letterSpacing;

  const AdminFitButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.kind = AdminFitButtonKind.primary,
    this.loading = false,
    this.height = 52,
    this.fontSize = 18,
    this.letterSpacing = 1.8,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final solid = kind == AdminFitButtonKind.primary;

    final Color background;
    final Color foreground;
    final Color? border;
    switch (kind) {
      case AdminFitButtonKind.primary:
        background = loading
            ? DashColors.orange.withValues(alpha: 0.65)
            : enabled
            ? DashColors.orange
            : Colors.white.withValues(alpha: 0.08);
        foreground = enabled || loading
            ? Colors.white
            : Colors.white.withValues(alpha: 0.38);
        border = null;
      case AdminFitButtonKind.secondary:
        background = Colors.transparent;
        foreground = enabled
            ? Colors.white.withValues(alpha: 0.88)
            : Colors.white.withValues(alpha: 0.38);
        border = Colors.white.withValues(alpha: enabled ? 0.16 : 0.08);
      case AdminFitButtonKind.danger:
        background = Colors.transparent;
        foreground = enabled
            ? const Color(0xFFF87171)
            : Colors.white.withValues(alpha: 0.38);
        border = enabled
            ? DashColors.red.withValues(alpha: 0.5)
            : Colors.white.withValues(alpha: 0.08);
    }

    return Semantics(
      button: true,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onPressed : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: height,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(14),
            border: border != null
                ? Border.all(color: border, width: 1.5)
                : null,
            boxShadow: solid && (enabled || loading)
                ? [
                    BoxShadow(
                      color: DashColors.orange.withValues(alpha: 0.32),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (loading) ...[
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: foreground,
                  ),
                ),
                const SizedBox(width: 9),
              ] else if (icon != null) ...[
                Icon(icon, size: 20, color: foreground),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label.toUpperCase(),
                    maxLines: 1,
                    style: dashDisplay(
                      size: fontSize,
                      color: foreground,
                      letterSpacing: letterSpacing,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
