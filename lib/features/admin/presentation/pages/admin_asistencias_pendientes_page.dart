import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';

import '../../../bookings/models/booking.dart';
import '../../../dashboard/domain/dashboard_logic.dart' show horaCorta;
import '../../../notifications/notificaciones_service.dart';
import '../../../notifications/presentation/notificaciones_widgets.dart';
import '../viewmodels/admin_clases_viewmodel.dart';
import '../widgets/admin_clases_logic.dart';
import '../widgets/admin_pagos_widgets.dart'
    show AdminPagosSnackTone, showAdminPagosSnack;

/// Asistencias que los alumnos confirmaron desde la app y esperan decisión, de
/// cualquier fecha y agrupadas por día de clase. Aprobar o rechazar es
/// definitivo, igual que en Gestión de Clases.
class AdminAsistenciasPendientesPage extends StatefulWidget {
  /// Limita la lista a las clases de este instructor (admins con
  /// `classVisibility: own`).
  final String? soloInstructor;

  /// Inyectables para pruebas; en producción se crean los reales.
  final FirebaseFirestore? firestore;
  final AdminClasesViewModel? viewModel;

  const AdminAsistenciasPendientesPage({
    super.key,
    this.soloInstructor,
    this.firestore,
    this.viewModel,
  });

  @override
  State<AdminAsistenciasPendientesPage> createState() =>
      _AdminAsistenciasPendientesPageState();
}

class _AdminAsistenciasPendientesPageState
    extends State<AdminAsistenciasPendientesPage> {
  late final AdminClasesViewModel _viewModel;
  late final Stream<List<Booking>> _pendientes;

  /// Reservas con una decisión en curso: evita el doble toque.
  final Set<String> _guardando = {};

  @override
  void initState() {
    super.initState();
    _viewModel = widget.viewModel ?? AdminClasesViewModel();
    _pendientes = (widget.firestore ?? FirebaseFirestore.instance)
        .collection('bookings')
        .where('status', isEqualTo: BookingStatus.pendingApproval.name)
        .snapshots()
        .map(
          (snap) => adminOrdenarPendientes(
            snap.docs
                .map(NotificacionesService.leerReserva)
                .whereType<Booking>(),
            soloInstructor: widget.soloInstructor,
          ),
        );
  }

  @override
  void dispose() {
    if (widget.viewModel == null) _viewModel.dispose();
    super.dispose();
  }

  Future<void> _decidir(Booking b, {required bool aprobar}) async {
    final id = b.id!;
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    setState(() => _guardando.add(id));
    try {
      aprobar
          ? await _viewModel.approveAttendance(id)
          : await _viewModel.rejectAttendance(id);
      showAdminPagosSnack(
        messenger,
        'Asistencia de ${b.userName} ${aprobar ? 'aprobada' : 'rechazada'}',
        aprobar ? AdminPagosSnackTone.success : AdminPagosSnackTone.warning,
      );
    } catch (e) {
      debugPrint('❌ Error decidiendo asistencia $id: $e');
      showAdminPagosSnack(
        messenger,
        'No se pudo guardar. Inténtalo de nuevo.',
        AdminPagosSnackTone.error,
      );
    } finally {
      if (mounted) setState(() => _guardando.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return NotificacionesScaffold<Booking>(
      titulo: 'Por aprobar',
      subtitulo: 'Asistencias confirmadas desde la app',
      stream: _pendientes,
      fechaDe: (b) => b.classDate,
      iconoVacio: Icons.task_alt_rounded,
      tituloVacio: 'Todo al día',
      textoVacio: 'No quedan asistencias por aprobar.',
      fila: (b) => _PendienteCard(
        booking: b,
        guardando: _guardando.contains(b.id),
        onAprobar: () => _decidir(b, aprobar: true),
        onRechazar: () => _decidir(b, aprobar: false),
      ),
    );
  }
}

class _PendienteCard extends StatelessWidget {
  final Booking booking;
  final bool guardando;
  final VoidCallback onAprobar;
  final VoidCallback onRechazar;

  const _PendienteCard({
    required this.booking,
    required this.guardando,
    required this.onAprobar,
    required this.onRechazar,
  });

  @override
  Widget build(BuildContext context) {
    final color = adminColorAvatar(booking.userName);
    return DashCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: 0.2),
                  border: Border.all(color: color.withValues(alpha: 0.5)),
                ),
                child: Text(
                  adminIniciales(booking.userName),
                  style: dashDisplay(size: 17, color: color),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.userName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${booking.scheduleType} · ${booking.instructor}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: DashColors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                horaCorta(booking.scheduleTime),
                style: dashDisplay(size: 24),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DashButton(
                  label: 'Rechazar',
                  kind: DashButtonKind.danger,
                  height: 42,
                  fontSize: 15,
                  onPressed: guardando ? null : onRechazar,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DashButton(
                  label: 'Aprobar',
                  kind: DashButtonKind.success,
                  height: 42,
                  fontSize: 15,
                  loading: guardando,
                  onPressed: onAprobar,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
