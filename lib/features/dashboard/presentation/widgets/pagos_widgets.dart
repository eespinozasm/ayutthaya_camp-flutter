import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_format.dart';
import '../../../../core/ui/dash_style.dart';
import '../../../payments/models/payment.dart';
import 'pagos_flags.dart';
import 'pagos_logic.dart';

/// Piezas visuales de la pestaña Pagos del alumno. Visual de referencia:
/// mockups/pag_s4.png y mockups/paginas_restantes.html (#s4).

// ---------------------------------------------------------------------------
// Colores y chips
// ---------------------------------------------------------------------------

/// Par fondo/texto de un chip de color.
class PagosTono {
  final Color fondo;
  final Color texto;

  const PagosTono(this.fondo, this.texto);

  static const verde = PagosTono(Color(0x2910B981), Color(0xFF34D399));
  static const ambar = PagosTono(Color(0x29FBBF24), Color(0xFFFBBF24));
  static const rojo = PagosTono(Color(0x29EF4444), Color(0xFFF87171));
  static const azul = PagosTono(Color(0x2960A5FA), Color(0xFF8EBBFF));
  static const morado = PagosTono(Color(0x29A78BFA), Color(0xFFC4B5FD));
  static const naranja = PagosTono(Color(0x29FF6A00), Color(0xFFFF9A55));
}

PagosTono tonoEstadoMembresia(PagosEstadoMembresia estado) => switch (estado) {
  PagosEstadoMembresia.activa => PagosTono.verde,
  PagosEstadoMembresia.vencida => PagosTono.rojo,
  PagosEstadoMembresia.pendiente => PagosTono.ambar,
};

PagosTono tonoEstadoPago(PaymentStatus estado) => switch (estado) {
  PaymentStatus.approved => PagosTono.verde,
  PaymentStatus.pending => PagosTono.ambar,
  PaymentStatus.rejected => PagosTono.rojo,
  PaymentStatus.failed => PagosTono.naranja,
};

PagosTono tonoTipoPago(PaymentType tipo) => switch (tipo) {
  PaymentType.enrollment => PagosTono.morado,
  PaymentType.monthly => PagosTono.azul,
};

/// Píldora de 24 px con el texto en mayúsculas y fuente display.
class PagosChip extends StatelessWidget {
  final String label;
  final PagosTono tono;

  const PagosChip({super.key, required this.label, required this.tono});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: tono.fondo,
        borderRadius: BorderRadius.circular(12),
      ),
      // widthFactor: 1 hace que la píldora mida lo que mide su texto en vez
      // de expandirse al ancho disponible.
      child: Center(
        widthFactor: 1,
        child: Text(
          label.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          softWrap: false,
          style: dashDisplay(
            size: 13,
            color: tono.texto,
            letterSpacing: 1.3,
            height: 1.1,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Snackbars
// ---------------------------------------------------------------------------

enum PagosSnackTipo { exito, error, aviso }

/// Snackbar flotante con el estilo nuevo. Los textos los define quien llama.
void mostrarSnackPagos(
  BuildContext context,
  String mensaje, {
  PagosSnackTipo tipo = PagosSnackTipo.error,
}) {
  final (Color color, IconData icono) = switch (tipo) {
    PagosSnackTipo.exito => (DashColors.green, Icons.check_circle_rounded),
    PagosSnackTipo.error => (DashColors.red, Icons.error_outline_rounded),
    PagosSnackTipo.aviso => (DashColors.amber, Icons.warning_amber_rounded),
  };
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF232323),
      elevation: 0,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color.withValues(alpha: 0.45)),
      ),
      duration: const Duration(seconds: 4),
      content: Row(
        children: [
          Icon(icono, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              mensaje,
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Panel con borde tintado
// ---------------------------------------------------------------------------

class _Panel extends StatelessWidget {
  final Color? acento;
  final Widget child;

  const _Panel({this.acento, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DashColors.surface,
        gradient: acento == null
            ? null
            : RadialGradient(
                center: Alignment.topLeft,
                radius: 1.3,
                colors: [
                  acento!.withValues(alpha: 0.16),
                  acento!.withValues(alpha: 0),
                ],
                stops: const [0, 0.6],
              ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: acento == null
              ? DashColors.line
              : acento!.withValues(alpha: 0.3),
        ),
      ),
      child: child,
    );
  }
}

// ---------------------------------------------------------------------------
// Tarjeta de membresía
// ---------------------------------------------------------------------------

class PagosMembershipCard extends StatelessWidget {
  /// Estado crudo de la membresía (`none`, `pending`, `active`, `expired`...).
  final String status;
  final DateTime? vence;

  /// Días enteros hasta el vencimiento (ver [diasParaVencer]).
  final int dias;

  const PagosMembershipCard({
    super.key,
    required this.status,
    required this.vence,
    required this.dias,
  });

  @override
  Widget build(BuildContext context) {
    if (!estaMatriculado(status)) {
      return _Panel(
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06),
              ),
              child: Icon(
                Icons.info_outline_rounded,
                color: Colors.white.withValues(alpha: 0.7),
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DashLabel('Tu membresía'),
                  SizedBox(height: 6),
                  Text(
                    'Aún no te has matriculado en el gimnasio',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final estado = estadoMembresia(status);
    final tono = tonoEstadoMembresia(estado);
    final diasVisibles = vence == null ? null : math.max(dias, 0);

    return _Panel(
      acento: switch (estado) {
        PagosEstadoMembresia.activa => DashColors.green,
        PagosEstadoMembresia.vencida => DashColors.red,
        PagosEstadoMembresia.pendiente => DashColors.amber,
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _AnilloDias(
                dias: diasVisibles,
                progreso: vence == null ? 0 : progresoAnillo(dias),
                color: tono.texto,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const DashLabel('Tu membresía'),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: PagosChip(
                        label: etiquetaEstadoMembresia(estado),
                        tono: tono,
                      ),
                    ),
                    if (vence != null) ...[
                      const SizedBox(height: 8),
                      Text.rich(
                        TextSpan(
                          text: 'Vence el ',
                          children: [
                            TextSpan(
                              text: formatFechaCorta(vence!),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (vencimientoCercano(dias)) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: PagosTono.ambar.fondo,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    color: DashColors.amber,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      textoVencimientoCercano(dias),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Anillo de 88 px con los días que quedan al centro.
class _AnilloDias extends StatelessWidget {
  /// Null cuando no hay fecha de vencimiento (se muestra un guion).
  final int? dias;
  final double progreso;
  final Color color;

  const _AnilloDias({
    required this.dias,
    required this.progreso,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: dias == null
          ? 'Sin fecha de vencimiento'
          : '$dias ${dias == 1 ? 'día restante' : 'días restantes'}',
      excludeSemantics: true,
      child: SizedBox(
        width: 88,
        height: 88,
        child: CustomPaint(
          painter: _AnilloPainter(progreso: progreso, color: color),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  dias == null ? '–' : '$dias',
                  style: dashDisplay(size: 30),
                ),
                const SizedBox(height: 1),
                Text(
                  'DÍAS',
                  style: dashDisplay(
                    size: 10.5,
                    weight: FontWeight.w700,
                    color: DashColors.muted,
                    letterSpacing: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AnilloPainter extends CustomPainter {
  final double progreso;
  final Color color;

  _AnilloPainter({required this.progreso, required this.color});

  static const _grosor = 9.0;

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.center(Offset.zero);
    final radio = (size.shortestSide - _grosor) / 2;
    final rect = Rect.fromCircle(center: centro, radius: radio);

    // Fondo del disco interior.
    canvas.drawCircle(
      centro,
      radio - _grosor / 2,
      Paint()..color = const Color(0xFF171717),
    );

    final pincel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _grosor;

    canvas.drawCircle(
      centro,
      radio,
      pincel..color = Colors.white.withValues(alpha: 0.10),
    );

    if (progreso > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * progreso.clamp(0.0, 1.0),
        false,
        pincel..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_AnilloPainter old) =>
      old.progreso != progreso || old.color != color;
}

// ---------------------------------------------------------------------------
// Tarjeta de acción
// ---------------------------------------------------------------------------

class PagosActionCard extends StatelessWidget {
  final PagosAccion accion;

  /// Monto de referencia (ver [montoSugerido]); null cuando no se conoce.
  final double? monto;

  /// Abre la hoja para subir el comprobante de la transferencia.
  final VoidCallback? onSubirComprobante;

  /// Pago con Webpay: todavía sin implementar (ver [kWebpayHabilitado]).
  final VoidCallback? onWebpay;

  /// Se inyecta para poder probar los dos estados; en la app es la constante.
  final bool webpayHabilitado;

  const PagosActionCard({
    super.key,
    required this.accion,
    required this.onSubirComprobante,
    this.onWebpay,
    this.monto,
    this.webpayHabilitado = kWebpayHabilitado,
  });

  String get _etiqueta => switch (accion) {
    PagosAccion.matricularse => 'Matrícula',
    PagosAccion.pagarMensualidad => 'Renueva tu mensualidad',
    PagosAccion.vigente => 'Mensualidad',
  };

  String? get _detalle => switch (accion) {
    PagosAccion.matricularse =>
      'Elige tu plan y envía tu comprobante para activar tu membresía.',
    PagosAccion.pagarMensualidad => null,
    PagosAccion.vigente => 'Podrás renovar cuando tu membresía venza.',
  };

  @override
  Widget build(BuildContext context) {
    final habilitada = accion != PagosAccion.vigente;
    final conWebpay = webpayHabilitado && habilitada;

    return _Panel(
      acento: habilitada ? DashColors.orange : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashLabel(_etiqueta),
          if (monto != null && accion == PagosAccion.pagarMensualidad) ...[
            const SizedBox(height: 4),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      formatClp(monto!),
                      style: dashDisplay(size: 44),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Text(
                    'CLP',
                    style: dashDisplay(
                      size: 15,
                      weight: FontWeight.w700,
                      color: DashColors.muted,
                      letterSpacing: 1.5,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              'Monto de tu último pago aprobado',
              style: TextStyle(fontSize: 12.5, color: DashColors.muted),
            ),
          ] else if (_detalle != null) ...[
            const SizedBox(height: 8),
            Text(
              _detalle!,
              style: TextStyle(
                fontSize: 14,
                height: 1.3,
                color: Colors.white.withValues(alpha: 0.75),
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (conWebpay) ...[
            DashButton(
              label: 'Pagar con Webpay',
              icon: Icons.lock_outline_rounded,
              height: 54,
              fontSize: 19,
              onPressed: onWebpay,
            ),
            const SizedBox(height: 9),
            Text(
              'Débito, crédito o prepago · pago seguro con Transbank',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: DashColors.muted),
            ),
            const SizedBox(height: 4),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onSubirComprobante,
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  '¿Pagaste por transferencia? Subir comprobante',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: DashColors.orange,
                  ),
                ),
              ),
            ),
          ] else
            DashButton(
              label: switch (accion) {
                PagosAccion.matricularse => 'Matricularse',
                PagosAccion.pagarMensualidad => 'Pagar mensualidad',
                PagosAccion.vigente => 'Membresía vigente',
              },
              icon: switch (accion) {
                PagosAccion.matricularse => Icons.how_to_reg_rounded,
                PagosAccion.pagarMensualidad => Icons.payments_rounded,
                PagosAccion.vigente => Icons.lock_rounded,
              },
              height: 54,
              fontSize: 19,
              onPressed: habilitada ? onSubirComprobante : null,
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Historial
// ---------------------------------------------------------------------------

class PagosPaymentTile extends StatelessWidget {
  final Payment pago;

  /// Solo se usa en pagos con problemas.
  final VoidCallback? onEliminarFallido;

  const PagosPaymentTile({
    super.key,
    required this.pago,
    this.onEliminarFallido,
  });

  @override
  Widget build(BuildContext context) {
    final fallido = pago.status == PaymentStatus.failed;
    final pendiente = pago.status == PaymentStatus.pending;
    final motivo = textoMotivoRechazo(pago);
    final plan = planDelPago(pago);

    return DashCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(formatClp(pago.amount), style: dashDisplay(size: 28)),
                    PagosChip(
                      label: etiquetaTipoPago(pago.type),
                      tono: tonoTipoPago(pago.type),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PagosChip(
                label: etiquetaEstadoPago(pago.status),
                tono: tonoEstadoPago(pago.status),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Text(
                formatFechaCorta(pago.paymentDate),
                style: TextStyle(fontSize: 12.5, color: DashColors.muted),
              ),
              if (plan.isNotEmpty) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    plan,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: TextStyle(fontSize: 12.5, color: DashColors.muted),
                  ),
                ),
              ],
            ],
          ),
          if (pendiente) ...[
            const SizedBox(height: 8),
            Text(
              textoPagoPendiente,
              style: TextStyle(
                fontSize: 12.5,
                color: PagosTono.ambar.texto.withValues(alpha: 0.9),
              ),
            ),
          ],
          if (motivo != null) ...[
            const SizedBox(height: 10),
            _Nota(
              icono: Icons.info_outline_rounded,
              texto: motivo,
              tono: PagosTono.rojo,
            ),
          ],
          if (fallido) ...[
            const SizedBox(height: 10),
            _Nota(
              icono: Icons.warning_amber_rounded,
              texto: textoPagoFallido,
              tono: PagosTono.naranja,
            ),
            const SizedBox(height: 10),
            DashButton(
              label: 'Eliminar e intentar nuevamente',
              kind: DashButtonKind.danger,
              height: 42,
              fontSize: 14,
              onPressed: onEliminarFallido,
            ),
          ],
        ],
      ),
    );
  }
}

class _Nota extends StatelessWidget {
  final IconData icono;
  final String texto;
  final PagosTono tono;

  const _Nota({required this.icono, required this.texto, required this.tono});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: tono.fondo,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: tono.texto, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              texto,
              style: TextStyle(fontSize: 12.5, height: 1.3, color: tono.texto),
            ),
          ),
        ],
      ),
    );
  }
}

/// Contenido de la hoja de confirmación para eliminar un pago fallido. Se
/// abre con `showDashSheet<bool>` y devuelve true si el alumno confirma.
class PagosConfirmarEliminar extends StatelessWidget {
  const PagosConfirmarEliminar({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '¿Eliminar pago fallido?'.toUpperCase(),
          style: dashDisplay(size: 28, letterSpacing: 0.9, height: 1.05),
        ),
        const SizedBox(height: 12),
        Text(
          'Esto eliminará el registro del pago fallido y podrás intentar subir el comprobante nuevamente.',
          style: TextStyle(
            fontSize: 15,
            height: 1.4,
            color: Colors.white.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: DashButton(
                label: 'Cancelar',
                kind: DashButtonKind.secondary,
                onPressed: () => Navigator.of(context).pop(false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DashButton(
                label: 'Eliminar',
                kind: DashButtonKind.danger,
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Historial con sus estados de carga, error y vacío. Recibe el snapshot ya
/// resuelto para poder probarse sin Firebase.
class PagosHistorial extends StatelessWidget {
  final AsyncSnapshot<List<Payment>> snapshot;
  final ValueChanged<Payment> onEliminarFallido;

  const PagosHistorial({
    super.key,
    required this.snapshot,
    required this.onEliminarFallido,
  });

  @override
  Widget build(BuildContext context) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(
          child: CircularProgressIndicator(color: DashColors.orange),
        ),
      );
    }

    if (snapshot.hasError) {
      return _Nota(
        icono: Icons.error_outline_rounded,
        texto: 'Error al cargar pagos: ${limpiarMensajeError(snapshot.error)}',
        tono: PagosTono.rojo,
      );
    }

    final pagos = snapshot.data ?? const <Payment>[];

    if (pagos.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
        child: Column(
          children: [
            Icon(
              Icons.receipt_long_rounded,
              size: 56,
              color: Colors.white.withValues(alpha: 0.2),
            ),
            const SizedBox(height: 14),
            Text(
              'No tienes pagos registrados',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                color: Colors.white.withValues(alpha: 0.45),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        for (var i = 0; i < pagos.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          PagosPaymentTile(
            pago: pagos[i],
            onEliminarFallido: pagos[i].id == null
                ? null
                : () => onEliminarFallido(pagos[i]),
          ),
        ],
      ],
    );
  }
}
