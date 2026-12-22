import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';

/// Piezas visuales compartidas por las pantallas de acceso.

// ---------------------------------------------------------------------------
// Logo y marca
// ---------------------------------------------------------------------------

/// Logo circular con aro y brillo naranja. En web carga la imagen por red
/// (`images/canvas.jpeg`); en el resto desde los assets.
class AuthLogo extends StatelessWidget {
  final double size;

  const AuthLogo({super.key, this.size = 132});

  Widget _fallback() => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: [DashColors.orange, DashColors.orangeSoft],
      ),
    ),
    child: Center(
      child: Icon(Icons.fitness_center, size: size * 0.5, color: Colors.white),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: 'Logo de Ayutthaya Camp',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.black,
          border: Border.all(
            color: DashColors.orange.withValues(alpha: 0.9),
            width: 3,
          ),
          boxShadow: [
            BoxShadow(
              color: DashColors.orange.withValues(alpha: 0.55),
              blurRadius: 60,
            ),
          ],
        ),
        child: ClipOval(
          child: kIsWeb
              ? Image.network(
                  'images/canvas.jpeg',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => _fallback(),
                )
              : Image.asset(
                  'assets/images/canvas.jpeg',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => _fallback(),
                ),
        ),
      ),
    );
  }
}

/// Logo + "AYUTTHAYA CAMP" + "MUAY THAI & FITNESS" (login y beta).
class AuthBrandHeader extends StatelessWidget {
  final double logoSize;

  const AuthBrandHeader({super.key, this.logoSize = 132});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AuthLogo(size: logoSize),
        const SizedBox(height: 16),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'AYUTTHAYA CAMP',
            textAlign: TextAlign.center,
            style:
                dashDisplay(
                  size: 44,
                  color: DashColors.orange,
                  letterSpacing: 3,
                ).copyWith(
                  shadows: [
                    Shadow(
                      color: DashColors.orange.withValues(alpha: 0.55),
                      blurRadius: 26,
                    ),
                  ],
                ),
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'MUAY THAI & FITNESS',
            textAlign: TextAlign.center,
            style: dashDisplay(
              size: 15,
              weight: FontWeight.w700,
              color: DashColors.muted,
              letterSpacing: 5,
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Contenedores y textos
// ---------------------------------------------------------------------------

/// Tarjeta semitransparente del formulario (#1A1A1A al 80%, radio 28).
class AuthCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const AuthCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(18, 18, 18, 18),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: DashColors.surface.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
      ),
      child: child,
    );
  }
}

/// Muestra a su hijo con un fundido de entrada. Cambiar su `key` reinicia el
/// fundido (sirve para alternar entre dos vistas de una misma pantalla).
class AuthFadeIn extends StatelessWidget {
  final Widget child;
  final Duration duration;

  const AuthFadeIn({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 500),
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeIn,
      builder: (context, value, child) => Opacity(opacity: value, child: child),
      child: child,
    );
  }
}

/// Título grande en fuente display, en mayúsculas y centrado.
class AuthTitle extends StatelessWidget {
  final String text;
  final double size;
  final Color color;

  const AuthTitle(
    this.text, {
    super.key,
    this.size = 36,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      textAlign: TextAlign.center,
      style: dashDisplay(
        size: size,
        color: color,
        letterSpacing: size * 0.04,
        height: 1.05,
      ),
    );
  }
}

/// Texto secundario centrado bajo un título.
class AuthSubtitle extends StatelessWidget {
  final String text;

  const AuthSubtitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 14.5, height: 1.4, color: DashColors.muted),
    );
  }
}

/// Icono grande sobre un cuadrado redondeado con degradado (recuperar
/// contraseña, verificación, cambio obligatorio, éxito).
class AuthHeroIcon extends StatelessWidget {
  final IconData icon;
  final double size;

  /// Variante verde para estados de éxito.
  final bool success;

  const AuthHeroIcon({
    super.key,
    required this.icon,
    this.size = 110,
    this.success = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = success
        ? const [Color(0xFF10B981), Color(0xFF059669)]
        : const [Color(0xFFFF7A1A), Color(0xFFE85A0A)];
    final glow = success ? DashColors.green : DashColors.orange;
    return Center(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.31),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
          boxShadow: [
            BoxShadow(
              color: glow.withValues(alpha: 0.45),
              blurRadius: 44,
              offset: const Offset(0, 18),
            ),
          ],
        ),
        child: Icon(icon, size: size * 0.53, color: Colors.white),
      ),
    );
  }
}

/// Fila "──── texto ────".
class AuthDividerLabel extends StatelessWidget {
  final String text;

  const AuthDividerLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final line = Expanded(child: Container(height: 1, color: DashColors.line));
    return Row(
      children: [
        line,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            text,
            style: TextStyle(fontSize: 13, color: DashColors.muted),
          ),
        ),
        line,
      ],
    );
  }
}

/// Paso numerado (recuperar contraseña / verificación).
class AuthStepRow extends StatelessWidget {
  final String number;
  final String text;
  final Color color;

  const AuthStepRow({
    super.key,
    required this.number,
    required this.text,
    this.color = DashColors.green,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.18),
            border: Border.all(color: color.withValues(alpha: 0.5)),
          ),
          child: Text(number, style: dashDisplay(size: 17, color: color)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(
              text,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.35,
                color: Colors.white.withValues(alpha: 0.9),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Acciones
// ---------------------------------------------------------------------------

/// Enlace de texto naranja (p. ej. "¿Olvidaste tu contraseña?").
class AuthLink extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final double fontSize;
  final Color? color;

  const AuthLink(
    this.label, {
    super.key,
    required this.onTap,
    this.fontSize = 13.5,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final base = color ?? DashColors.orange;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              color: onTap == null ? base.withValues(alpha: 0.5) : base,
            ),
          ),
        ),
      ),
    );
  }
}

/// "¿Ya tienes cuenta? **Inicia sesión**".
class AuthSwitchLink extends StatelessWidget {
  final String prefix;
  final String action;
  final VoidCallback? onTap;

  const AuthSwitchLink({
    super.key,
    required this.prefix,
    required this.action,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(prefix, style: TextStyle(fontSize: 13.5, color: DashColors.muted)),
        AuthLink(action, onTap: onTap),
      ],
    );
  }
}

/// Botón secundario con borde naranja ("Crear cuenta nueva").
class AuthOutlineButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final double height;
  final double fontSize;

  const AuthOutlineButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.height = 48,
    this.fontSize = 17,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: DashColors.orange.withValues(
            alpha: onPressed == null ? 0.3 : 0.6,
          ),
          width: 1.5,
        ),
      ),
      child: DashButton(
        label: label,
        onPressed: onPressed,
        kind: DashButtonKind.ghost,
        height: height - 3,
        fontSize: fontSize,
      ),
    );
  }
}

/// Botón del ojo para mostrar/ocultar una contraseña.
class AuthVisibilityToggle extends StatelessWidget {
  final bool obscured;
  final VoidCallback onPressed;

  const AuthVisibilityToggle({
    super.key,
    required this.obscured,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: obscured ? 'Mostrar contraseña' : 'Ocultar contraseña',
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      visualDensity: VisualDensity.compact,
      icon: Icon(
        obscured ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        size: 20,
        color: Colors.white.withValues(alpha: 0.5),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Campos
// ---------------------------------------------------------------------------

/// Decoración de un campo con la etiqueta siempre visible, idéntica a la de
/// [DashTextField], para controles que no pueden ser un TextFormField (el
/// selector de escuela es un dropdown).
InputDecoration authFieldDecoration({required String label, String? hint}) {
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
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
    errorStyle: const TextStyle(color: Color(0xFFF87171), fontSize: 12.5),
    filled: true,
    fillColor: Colors.white.withValues(alpha: 0.04),
    contentPadding: const EdgeInsets.fromLTRB(16, 18, 12, 14),
    border: border(DashColors.line),
    enabledBorder: border(DashColors.line),
    disabledBorder: border(DashColors.line),
    focusedBorder: border(DashColors.orange.withValues(alpha: 0.8), 1.5),
    errorBorder: border(DashColors.red.withValues(alpha: 0.7)),
    focusedErrorBorder: border(DashColors.red, 1.5),
  );
}

// ---------------------------------------------------------------------------
// Snackbars
// ---------------------------------------------------------------------------

enum AuthSnackKind { success, error, warning }

/// Muestra un snackbar con el estilo del rediseño (flotante, esquinas
/// redondeadas) y los colores de siempre: verde, rojo y naranja.
void showAuthSnack(
  BuildContext context,
  String message, {
  AuthSnackKind kind = AuthSnackKind.error,
  IconData? icon,
  Duration duration = const Duration(seconds: 4),
}) {
  final color = switch (kind) {
    AuthSnackKind.success => DashColors.green,
    AuthSnackKind.error => DashColors.red,
    AuthSnackKind.warning => DashColors.orangeSoft,
  };
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, color: Colors.white, size: 22),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      backgroundColor: color,
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      duration: duration,
    ),
  );
}
