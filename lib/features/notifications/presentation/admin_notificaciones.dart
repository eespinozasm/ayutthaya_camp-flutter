import 'package:flutter/material.dart';

import '../../../core/ui/dash_style.dart';
import '../../admin/presentation/pages/admin_alumno_historial_page.dart';
import '../../admin/presentation/widgets/admin_clases_logic.dart'
    show adminIniciales;
import '../../admin/presentation/widgets/admin_perfil_common.dart';
import '../../bookings/models/booking.dart';
import '../notificaciones_logic.dart';
import '../notificaciones_service.dart';
import 'notificaciones_bell.dart';
import 'notificaciones_widgets.dart';

/// Campana del admin: inscripciones nuevas a las clases. Con [soloInstructor]
/// cuenta y muestra solo las de ese instructor.
class AdminNotificacionesBell extends StatelessWidget {
  final String uid;
  final String? soloInstructor;

  /// Solo para tests.
  final NotificacionesService? service;

  AdminNotificacionesBell({
    required this.uid,
    this.soloInstructor,
    this.service,
  }) : super(key: ValueKey('campana-admin-$uid-$soloInstructor'));

  @override
  Widget build(BuildContext context) {
    final servicio = service ?? NotificacionesService();
    return NotificacionesBell(
      clave: 'admin_$uid',
      fechas: () => servicio
          .inscripciones(soloInstructor: soloInstructor)
          .map((reservas) => [for (final b in reservas) b.createdAt]),
      pagina: (visto) => AdminNotificacionesPage(
        soloInstructor: soloInstructor,
        visto: visto,
        service: servicio,
      ),
    );
  }
}

/// Qué alumnos se inscribieron a clases, lo más reciente primero. Tocar una
/// fila abre el historial del alumno.
class AdminNotificacionesPage extends StatefulWidget {
  final String? soloInstructor;
  final DateTime? visto;

  /// Solo para tests.
  final NotificacionesService? service;

  const AdminNotificacionesPage({
    super.key,
    this.soloInstructor,
    this.visto,
    this.service,
  });

  @override
  State<AdminNotificacionesPage> createState() =>
      _AdminNotificacionesPageState();
}

class _AdminNotificacionesPageState extends State<AdminNotificacionesPage> {
  late final Stream<List<Booking>> _inscripciones =
      (widget.service ?? NotificacionesService()).inscripciones(
        soloInstructor: widget.soloInstructor,
      );

  @override
  Widget build(BuildContext context) {
    return NotificacionesScaffold<Booking>(
      subtitulo: widget.soloInstructor == null
          ? 'Inscripciones a las clases'
          : 'Inscripciones a tus clases',
      stream: _inscripciones,
      fechaDe: (b) => b.createdAt,
      iconoVacio: Icons.event_available_rounded,
      tituloVacio: 'Sin inscripciones',
      textoVacio: 'Cuando un alumno se inscriba a una clase lo verás aquí.',
      fila: _fila,
    );
  }

  Widget _fila(Booking b) {
    final now = DateTime.now();
    final nombre = b.userName.trim().isEmpty ? b.userEmail : b.userName.trim();
    return NotificacionTile(
      leading: _Avatar(adminIniciales(nombre)),
      titulo: '$nombre se inscribió',
      detalle: detalleClaseInscripcion(b),
      cuando: haceCuanto(b.createdAt, now),
      nueva: esNotificacionNueva(b.createdAt, widget.visto, now),
      chip: b.status == BookingStatus.cancelled
          ? const AdminChip.gray('Canceló')
          : null,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AdminAlumnoHistorialPage(
            userId: b.userId,
            userName: nombre,
            userEmail: b.userEmail,
          ),
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  final String iniciales;

  const _Avatar(this.iniciales);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AdminAccent.blue.withValues(alpha: 0.16),
        border: Border.all(color: AdminAccent.blue.withValues(alpha: 0.35)),
      ),
      child: Text(
        iniciales,
        style: dashDisplay(size: 17, color: const Color(0xFF9CC9FF)),
      ),
    );
  }
}
