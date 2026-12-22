import 'package:flutter/material.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import '../../../bookings/models/booking.dart';
import '../../../class_photos/models/class_photo.dart';
import '../../../class_photos/presentation/class_photo_widgets.dart';
import '../../domain/dashboard_logic.dart' show horaCorta;
import 'agendar_logic.dart' show iniciales;
import 'misclases_logic.dart';

const _naranjaChip = Color(0xFFFF9A55);
const _verdeChip = Color(0xFF34D399);
const _rojoChip = Color(0xFFF87171);

/// Etiqueta de grupo ("HOY ———") sobre las tarjetas de un día.
class MisClasesGroupLabel extends StatelessWidget {
  final String texto;

  const MisClasesGroupLabel(this.texto, {super.key});

  @override
  Widget build(BuildContext context) {
    // La etiqueta ocupa lo que necesita (hasta el 80 % del ancho) y la línea
    // el resto; con Flexible + Expanded se repartirían el ancho a medias.
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 9),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.8),
              child: DashLabel(texto),
            ),
            const SizedBox(width: 10),
            Expanded(child: Container(height: 1, color: DashColors.line)),
          ],
        ),
      ),
    );
  }
}

/// Bloque lateral con el día de la semana, el número y el mes. Hoy se resalta
/// con borde y velo naranja.
class MisClasesDateBlock extends StatelessWidget {
  final DateTime fecha;
  final bool esHoy;

  const MisClasesDateBlock({
    super.key,
    required this.fecha,
    this.esHoy = false,
  });

  @override
  Widget build(BuildContext context) {
    final etiqueta = dashDisplay(
      size: 11.5,
      weight: FontWeight.w700,
      letterSpacing: 1.6,
      color: DashColors.muted,
    );
    return Container(
      width: 54,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: DashColors.surface,
        gradient: esHoy
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  DashColors.orange.withValues(alpha: 0.18),
                  DashColors.surface,
                ],
              )
            : null,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: esHoy
              ? DashColors.orange.withValues(alpha: 0.6)
              : DashColors.line,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(diaSemanaCorto(fecha), style: etiqueta),
          const SizedBox(height: 1),
          Text('${fecha.day}', style: dashDisplay(size: 30)),
          const SizedBox(height: 1),
          Text(
            mesCortoMayus(fecha),
            style: etiqueta.copyWith(color: DashColors.orange),
          ),
        ],
      ),
    );
  }
}

/// El único chip de estado de la tarjeta.
class MisClasesStatusChip extends StatelessWidget {
  final EstadoReserva estado;

  const MisClasesStatusChip(this.estado, {super.key});

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bg, IconData? icono) = switch (estado) {
      EstadoReserva.agendada => (
        _naranjaChip,
        DashColors.orange.withValues(alpha: 0.16),
        null,
      ),
      EstadoReserva.confirmada || EstadoReserva.asistio => (
        _verdeChip,
        DashColors.green.withValues(alpha: 0.16),
        Icons.check_rounded,
      ),
      EstadoReserva.noConfirmada || EstadoReserva.noAsistio => (
        _rojoChip,
        DashColors.red.withValues(alpha: 0.16),
        null,
      ),
      EstadoReserva.rechazada => (
        _rojoChip,
        DashColors.red.withValues(alpha: 0.16),
        Icons.block_rounded,
      ),
      EstadoReserva.cancelada => (
        Colors.white.withValues(alpha: 0.65),
        Colors.white.withValues(alpha: 0.08),
        null,
      ),
      EstadoReserva.porAprobar => (
        DashColors.amber,
        DashColors.amber.withValues(alpha: 0.16),
        Icons.hourglass_top_rounded,
      ),
    };

    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icono != null) ...[
            Icon(icono, size: 13, color: fg),
            const SizedBox(width: 5),
          ],
          Text(
            textoEstado(estado).toUpperCase(),
            maxLines: 1,
            style: dashDisplay(
              size: 13,
              color: fg,
              letterSpacing: 1.3,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  final String texto;

  const _Avatar(this.texto);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3A3A3A), Color(0xFF262626)],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Text(
        texto,
        style: const TextStyle(
          fontSize: 9.5,
          height: 1,
          fontWeight: FontWeight.w700,
          color: Color(0xFFDDDDDD),
        ),
      ),
    );
  }
}

/// Botón principal de la tarjeta ("Confirmar asistencia" o su versión
/// bloqueada con candado). La etiqueta se reduce en lugar de cortarse: en
/// pantallas angostas "Disponible desde las 18:45" no cabe a tamaño completo.
class MisClasesActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool loading;

  const MisClasesActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    final fg = enabled ? Colors.white : Colors.white.withValues(alpha: 0.4);

    return Semantics(
      button: true,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onPressed : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 42,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: enabled
                ? DashColors.orange
                : Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(14),
            boxShadow: enabled
                ? [
                    BoxShadow(
                      color: DashColors.orange.withValues(alpha: 0.32),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ]
                : null,
          ),
          child: loading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 19, color: fg),
                      const SizedBox(width: 8),
                      Text(
                        label.toUpperCase(),
                        maxLines: 1,
                        style: dashDisplay(
                          size: 16,
                          color: fg,
                          letterSpacing: 1.6,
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

/// Tarjeta de una reserva: bloque de fecha a la izquierda y, a la derecha,
/// hora grande, un solo chip de estado, tipo de clase, instructor y las
/// acciones que correspondan.
///
/// Es solo presentación: recibe el estado y las acciones ya calculados (ver
/// `misclases_logic.dart`).
class MisClasesCard extends StatelessWidget {
  final Booking booking;
  final EstadoReserva estado;
  final AccionesReserva acciones;
  final bool esHoy;
  final bool confirmando;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;

  /// Foto de la clase, si asistió y la subieron.
  final ClassPhoto? foto;

  const MisClasesCard({
    super.key,
    required this.booking,
    required this.estado,
    required this.acciones,
    this.esHoy = false,
    this.confirmando = false,
    this.onConfirm,
    this.onCancel,
    this.foto,
  });

  @override
  Widget build(BuildContext context) {
    final conConfirmar = acciones.confirmar != AccionConfirmar.oculta;
    final conCancelar = acciones.cancelar == AccionCancelar.habilitada;
    final conNota = acciones.cancelar == AccionCancelar.noDisponible;
    final conAcciones = conConfirmar || conCancelar || conNota;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MisClasesDateBlock(fecha: booking.classDate, esHoy: esHoy),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              decoration: BoxDecoration(
                color: DashColors.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: DashColors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(
                        horaCorta(booking.scheduleTime),
                        maxLines: 1,
                        style: dashDisplay(size: 30),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: MisClasesStatusChip(estado),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    booking.scheduleType.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: dashDisplay(
                      size: 19,
                      weight: FontWeight.w700,
                      letterSpacing: 0.95,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _Avatar(iniciales(booking.instructor)),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          booking.instructor,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white.withValues(alpha: 0.62),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (foto != null) ...[
                    const SizedBox(height: 12),
                    ClassPhotoFrame(
                      photo: foto!,
                      aspectRatio: 1.78,
                      pie:
                          '${dashFechaLarga(booking.classDate)} · '
                          '${horaCorta(booking.scheduleTime)}',
                    ),
                    const SizedBox(height: 10),
                    ClassPhotoShareButton(
                      photo: foto!,
                      label: 'Compartir',
                      kind: DashButtonKind.secondary,
                      height: 40,
                      fontSize: 15,
                    ),
                  ],
                  if (conAcciones) ...[
                    const SizedBox(height: 11),
                    if (conConfirmar)
                      MisClasesActionButton(
                        label: acciones.confirmar == AccionConfirmar.habilitada
                            ? 'Confirmar Asistencia'
                            : textoDisponibleDesde(acciones.disponibleDesde!),
                        icon: acciones.confirmar == AccionConfirmar.habilitada
                            ? Icons.check_rounded
                            : Icons.lock_outline_rounded,
                        loading: confirmando,
                        onPressed:
                            acciones.confirmar == AccionConfirmar.habilitada
                            ? onConfirm
                            : null,
                      ),
                    if (conConfirmar && (conCancelar || conNota))
                      const SizedBox(height: 8),
                    if (conCancelar)
                      DashButton(
                        label: 'Cancelar Reserva',
                        kind: DashButtonKind.danger,
                        height: 40,
                        fontSize: 15,
                        onPressed: onCancel,
                      ),
                    if (conNota)
                      Center(
                        child: Text(
                          textoCancelacionNoDisponible,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.3,
                            fontWeight: FontWeight.w500,
                            color: Colors.white.withValues(alpha: 0.4),
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Estado vacío de una pestaña.
class MisClasesEmptyState extends StatelessWidget {
  final MisClasesTab tab;

  const MisClasesEmptyState({super.key, required this.tab});

  @override
  Widget build(BuildContext context) {
    final icono = switch (tab) {
      MisClasesTab.proximas => Icons.event_available_rounded,
      MisClasesTab.canceladas => Icons.event_busy_rounded,
      MisClasesTab.completadas => Icons.check_circle_outline_rounded,
    };
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 0, 24, dashNavClearance(context)),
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
                icono,
                size: 34,
                color: Colors.white.withValues(alpha: 0.35),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              mensajeVacio(tab),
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

/// Estado de error al cargar las reservas: mensaje amable (el error técnico
/// queda solo en el log) y, si falta un índice de Firestore, su pista.
class MisClasesErrorState extends StatelessWidget {
  final bool faltaIndice;

  const MisClasesErrorState({super.key, this.faltaIndice = false});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 16, 24, dashNavClearance(context)),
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
            const SizedBox(height: 10),
            Text(
              'No pudimos cargar tus clases. Revisa tu conexión e inténtalo '
              'de nuevo en unos minutos.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
                fontSize: 14,
                height: 1.4,
              ),
            ),
            if (faltaIndice) ...[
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
