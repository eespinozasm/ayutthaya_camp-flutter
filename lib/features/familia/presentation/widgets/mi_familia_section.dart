import 'package:flutter/material.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import '../../../bookings/models/booking.dart';
import '../../../dashboard/domain/dashboard_logic.dart';
import '../../models/hijo.dart';

/// Sección "Mi familia" del perfil del apoderado: una tarjeta por hijo y el
/// botón para agregar otro. Puramente visual: los datos y las acciones
/// vienen de fuera.
class MiFamiliaSection extends StatelessWidget {
  final List<Hijo> hijos;

  /// Reservas de un hijo (para clases del mes, total y próxima clase).
  final Stream<List<Booking>> Function(String hijoId) reservasDe;
  final void Function(Hijo hijo) onAgendar;
  final void Function(Hijo hijo) onEditar;
  final VoidCallback onAgregar;

  /// Solo para tests: "hoy".
  final DateTime Function()? ahora;

  const MiFamiliaSection({
    super.key,
    required this.hijos,
    required this.reservasDe,
    required this.onAgendar,
    required this.onEditar,
    required this.onAgregar,
    this.ahora,
  });

  @override
  Widget build(BuildContext context) {
    final hoy = (ahora ?? DateTime.now)();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DashSectionHeader(
          'Mi familia',
          padding: const EdgeInsets.fromLTRB(2, 22, 2, 9),
          trailing: hijos.isEmpty
              ? null
              : Text(
                  hijos.length == 1 ? '1 hijo/a' : '${hijos.length} hijos',
                  style: TextStyle(color: DashColors.muted, fontSize: 12.5),
                ),
        ),
        for (final hijo in hijos) ...[
          StreamBuilder<List<Booking>>(
            stream: reservasDe(hijo.id),
            builder: (context, snap) => HijoCard(
              hijo: hijo,
              reservas: snap.data,
              hoy: hoy,
              onAgendar: () => onAgendar(hijo),
              onEditar: () => onEditar(hijo),
            ),
          ),
          const SizedBox(height: 10),
        ],
        DashButton(
          label: 'Agregar hijo/a',
          icon: Icons.add_rounded,
          kind: DashButtonKind.ghost,
          onPressed: onAgregar,
        ),
        const SizedBox(height: 8),
        Text(
          'Tus hijos entrenan con tu cuenta: tú reservas y confirmas su '
          'asistencia desde este teléfono.',
          style: TextStyle(color: DashColors.muted, fontSize: 12.5),
        ),
      ],
    );
  }
}

/// Resumen de las reservas de un hijo para su tarjeta.
class ResumenHijo {
  final int clasesEsteMes;
  final int clasesEnTotal;
  final Booking? proxima;

  const ResumenHijo({
    required this.clasesEsteMes,
    required this.clasesEnTotal,
    this.proxima,
  });
}

ResumenHijo resumenDeReservas(List<Booking> reservas, DateTime hoy) {
  bool cuenta(Booking b) =>
      b.status == BookingStatus.attended ||
      b.status == BookingStatus.confirmed ||
      b.status == BookingStatus.pendingApproval;
  final asistidas = reservas.where((b) => b.status == BookingStatus.attended);
  final esteMes = reservas.where(
    (b) =>
        cuenta(b) &&
        b.classDate.year == hoy.year &&
        b.classDate.month == hoy.month,
  );
  return ResumenHijo(
    clasesEsteMes: esteMes.length,
    clasesEnTotal: asistidas.length,
    proxima: proximaClase(reservas, hoy),
  );
}

const _diasCortos = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

class HijoCard extends StatelessWidget {
  final Hijo hijo;

  /// null mientras cargan.
  final List<Booking>? reservas;
  final DateTime hoy;
  final VoidCallback onAgendar;
  final VoidCallback onEditar;

  const HijoCard({
    super.key,
    required this.hijo,
    required this.reservas,
    required this.hoy,
    required this.onAgendar,
    required this.onEditar,
  });

  @override
  Widget build(BuildContext context) {
    final edad = hijo.edadEn(hoy);
    final resumen = reservas == null ? null : resumenDeReservas(reservas!, hoy);
    final proxima = resumen?.proxima;
    final detalle = [
      if (edad != null) '$edad años',
      if (hijo.sexo != null) hijo.sexo!.etiqueta,
      hijo.planName ?? (hijo.membresiaActiva ? 'Activo' : 'Sin membresía'),
    ].join(' · ');

    return DashCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF14B8A6).withValues(alpha: 0.2),
                  border: Border.all(
                    color: const Color(0xFF14B8A6).withValues(alpha: 0.6),
                  ),
                ),
                child: Text(
                  hijo.iniciales,
                  style: dashDisplay(
                    size: 15,
                    color: const Color(0xFF2DD4BF),
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hijo.nombreCompleto.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: dashDisplay(size: 16, letterSpacing: 0.8),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detalle,
                      style: TextStyle(color: DashColors.muted, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              if (hijo.membresiaActiva) const _PillActivo(),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _Stat(
                valor: resumen == null ? '–' : '${resumen.clasesEsteMes}',
                texto: 'clases este mes',
              ),
              _Stat(
                valor: resumen == null ? '–' : '${resumen.clasesEnTotal}',
                texto: 'en total',
              ),
              _Stat(
                valor: proxima == null
                    ? '–'
                    : _diasCortos[proxima.classDate.weekday - 1],
                texto: proxima == null
                    ? 'sin próxima clase'
                    : 'próxima · ${proxima.scheduleTime}',
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DashButton(
                  label: 'Agendar',
                  icon: Icons.calendar_month_rounded,
                  kind: DashButtonKind.secondary,
                  height: 42,
                  fontSize: 15,
                  onPressed: onAgendar,
                ),
              ),
              const SizedBox(width: 8),
              DashRoundButton(
                icon: Icons.edit_outlined,
                tooltip: 'Editar',
                onTap: onEditar,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String valor;
  final String texto;

  const _Stat({required this.valor, required this.texto});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(valor, style: dashDisplay(size: 20)),
          Text(
            texto,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: DashColors.muted, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _PillActivo extends StatelessWidget {
  const _PillActivo();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: BoxDecoration(
        color: DashColors.green.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: DashColors.green.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_rounded, size: 13, color: DashColors.green),
          const SizedBox(width: 4),
          Text(
            'ACTIVO',
            style: dashDisplay(
              size: 11,
              color: DashColors.green,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}
