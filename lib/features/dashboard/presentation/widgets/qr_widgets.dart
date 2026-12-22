import 'package:flutter/material.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import '../../domain/dashboard_logic.dart' show horaCorta;
import 'misclases_sheet_body.dart';
import 'qr_logic.dart';

const _verde = Color(0xFF34D399);
const _azul = Color(0xFF60A5FA);
const _ambar = DashColors.amber;
const _rojo = Color(0xFFF87171);

Color qrToneColor(QrTone tone) => switch (tone) {
  QrTone.green => _verde,
  QrTone.blue => _azul,
  QrTone.red => _rojo,
  QrTone.orange => DashColors.orange,
};

// ---------------------------------------------------------------------------
// Pantalla de check-in
// ---------------------------------------------------------------------------

/// Encabezado con botón atrás, título y subtítulo.
class QrCheckInHeader extends StatelessWidget {
  final VoidCallback onBack;

  const QrCheckInHeader({super.key, required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 20, 0),
      child: Row(
        children: [
          DashRoundButton(
            icon: Icons.chevron_left_rounded,
            tooltip: 'Volver',
            onTap: onBack,
          ),
          const SizedBox(width: 4),
          const Expanded(
            child: DashPageHeader(
              title: 'Check-in',
              subtitle: 'Registra tu asistencia',
              padding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta héroe: icono QR grande, título y una línea de ayuda.
class QrCheckInHero extends StatelessWidget {
  const QrCheckInHero({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
      decoration: BoxDecoration(
        color: DashColors.surface,
        gradient: RadialGradient(
          center: Alignment.topCenter,
          radius: 1.0,
          colors: [
            DashColors.orange.withValues(alpha: 0.28),
            DashColors.orange.withValues(alpha: 0),
          ],
          stops: const [0, 0.7],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: DashColors.orange.withValues(alpha: 0.25)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 132,
            height: 132,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(36),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFFF7A1A), Color(0xFFE85A0A)],
              ),
              boxShadow: [
                BoxShadow(
                  color: DashColors.orange.withValues(alpha: 0.4),
                  blurRadius: 40,
                  offset: const Offset(0, 18),
                ),
              ],
            ),
            child: const Icon(
              Icons.qr_code_scanner_rounded,
              size: 78,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'ESCANEA EL QR DEL GIMNASIO',
            textAlign: TextAlign.center,
            style: dashDisplay(size: 34, letterSpacing: 1, height: 1.05),
          ),
          const SizedBox(height: 8),
          Text(
            'Apunta la cámara al código en la entrada. Detectamos tu clase '
            'automáticamente.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.5,
              height: 1.4,
              color: DashColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Una de las dos reglas de la ventana de asistencia: rango grande a la
/// izquierda y su consecuencia a la derecha.
class QrRuleCard extends StatelessWidget {
  final String rango;
  final Color color;
  final String titulo;
  final String detalle;

  const QrRuleCard({
    super.key,
    required this.rango,
    required this.color,
    required this.titulo,
    required this.detalle,
  });

  @override
  Widget build(BuildContext context) {
    return DashCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                rango,
                maxLines: 1,
                style: dashDisplay(size: 26, color: color),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  titulo,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detalle,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.3,
                    color: DashColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Las dos reglas del check-in: a tiempo y tarde.
class QrRules extends StatelessWidget {
  const QrRules({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        QrRuleCard(
          rango: 'A TIEMPO',
          color: _verde,
          titulo: 'Asistencia registrada',
          detalle: 'Escanea hasta 20 minutos después de que termine la clase.',
        ),
        SizedBox(height: 10),
        QrRuleCard(
          rango: 'TARDE',
          color: _ambar,
          titulo: 'Queda como no asistida',
          detalle: 'Si fuiste y se te pasó, pídele al Kru que la corrija.',
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Hojas de resultado
// ---------------------------------------------------------------------------

/// Hora y tipo de clase del resultado ("19:00  MUAY THAI").
class QrClassChip extends StatelessWidget {
  final String hora;
  final String tipo;
  final bool noShow;

  const QrClassChip({
    super.key,
    required this.hora,
    required this.tipo,
    this.noShow = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: noShow
            ? DashColors.red.withValues(alpha: 0.14)
            : const Color(0xFF232323),
        borderRadius: BorderRadius.circular(14),
        border: noShow
            ? Border.all(color: DashColors.red.withValues(alpha: 0.3))
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(hora, style: dashDisplay(size: 22)),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              tipo.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: dashDisplay(
                size: 16,
                weight: FontWeight.w700,
                letterSpacing: 1,
                color: noShow ? _rojo : Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Contenido de la hoja con el resultado de un registro exitoso.
class QrResultSheetBody extends StatelessWidget {
  final Map<String, dynamic> result;
  final VoidCallback onClose;

  const QrResultSheetBody({
    super.key,
    required this.result,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final info = qrResultInfo(result['action']);
    final classType = result['classType'];
    final classTime = result['classTime'];

    return MisClasesSheetBody(
      icon: info.icon,
      tone: qrToneColor(info.tone),
      title: info.title,
      message: result['message']?.toString(),
      extra: classType != null && classTime != null
          ? QrClassChip(
              hora: horaCorta(classTime.toString()),
              tipo: classType.toString(),
              noShow: info.noShow,
            )
          : null,
      actions: [DashButton(label: 'Listo', onPressed: onClose)],
    );
  }
}

/// Contenido de la hoja de error del check-in.
class QrErrorSheetBody extends StatelessWidget {
  final String message;
  final VoidCallback onClose;

  const QrErrorSheetBody({
    super.key,
    required this.message,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return MisClasesSheetBody(
      icon: Icons.error_outline_rounded,
      tone: DashColors.red,
      title: 'Error',
      message: message,
      actions: [
        DashButton(
          label: 'Cerrar',
          kind: DashButtonKind.secondary,
          onPressed: onClose,
        ),
      ],
    );
  }
}

/// Contenido de la hoja "QR Inválido" del escáner.
class QrInvalidSheetBody extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  final VoidCallback onCancel;

  const QrInvalidSheetBody({
    super.key,
    required this.message,
    required this.onRetry,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return MisClasesSheetBody(
      icon: Icons.error_outline_rounded,
      tone: DashColors.red,
      title: 'QR Inválido',
      message: message,
      actions: [
        DashButton(label: 'Intentar de nuevo', onPressed: onRetry),
        DashButton(
          label: 'Cancelar',
          kind: DashButtonKind.secondary,
          onPressed: onCancel,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Escáner
// ---------------------------------------------------------------------------

/// Botón redondo semitransparente sobre la cámara (cerrar, flash, cambiar
/// cámara).
class QrGlassButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;

  /// Resalta el botón en naranja (flash encendido).
  final bool active;

  const QrGlassButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active
                    ? DashColors.orange.withValues(alpha: 0.28)
                    : Colors.black.withValues(alpha: 0.45),
                border: Border.all(
                  color: active
                      ? DashColors.orange.withValues(alpha: 0.7)
                      : Colors.white.withValues(alpha: 0.18),
                ),
              ),
              child: Icon(
                icon,
                size: 22,
                color: active ? DashColors.orange : Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Marco de escaneo: solo las cuatro esquinas naranjas y, mientras no se
/// procesa un código, una línea fina que sube y baja.
class QrScannerFrame extends StatelessWidget {
  static const double size = 270;

  /// Controlador de la animación de la línea (0..1, va y vuelve).
  final Animation<double> scanLine;
  final bool showLine;

  const QrScannerFrame({
    super.key,
    required this.scanLine,
    required this.showLine,
  });

  @override
  Widget build(BuildContext context) {
    const recorrido = size / 2 - 20;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Positioned.fill(child: CustomPaint(painter: _CornersPainter())),
          if (showLine)
            AnimatedBuilder(
              animation: scanLine,
              builder: (context, child) {
                final t = scanLine.value;
                return Transform.translate(
                  offset: Offset(0, (t * 2 - 1) * recorrido),
                  child: child,
                );
              },
              child: Container(
                key: const ValueKey('qr_scan_line'),
                width: size - 28,
                height: 2,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      Colors.transparent,
                      DashColors.orange,
                      Colors.transparent,
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: DashColors.orange.withValues(alpha: 0.6),
                      blurRadius: 12,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CornersPainter extends CustomPainter {
  const _CornersPainter();

  static const _largo = 48.0;
  static const _radio = 22.0;
  static const _trazo = 5.0;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = _trazo / 2;
    final esquina = Path()
      ..moveTo(inset, _largo)
      ..lineTo(inset, _radio)
      ..arcToPoint(
        const Offset(_radio, inset),
        radius: const Radius.circular(_radio - inset),
      )
      ..lineTo(_largo, inset);

    final brillo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _trazo + 3
      ..color = DashColors.orange.withValues(alpha: 0.55)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    final linea = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _trazo
      ..color = DashColors.orange;

    for (final (sx, sy) in const [
      (1.0, 1.0),
      (-1.0, 1.0),
      (1.0, -1.0),
      (-1.0, -1.0),
    ]) {
      canvas.save();
      canvas.translate(sx < 0 ? size.width : 0, sy < 0 ? size.height : 0);
      canvas.scale(sx, sy);
      canvas.drawPath(esquina, brillo);
      canvas.drawPath(esquina, linea);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Pastilla inferior con la indicación del escáner (y un spinner mientras se
/// procesa un código).
class QrHintPill extends StatelessWidget {
  final bool processing;

  const QrHintPill({super.key, this.processing = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (processing) ...[
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 10),
          ],
          const Text(
            'Apunta al QR del gimnasio',
            maxLines: 1,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
