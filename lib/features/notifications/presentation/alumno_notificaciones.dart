import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../announcements/models/announcement.dart';
import '../../announcements/presentation/viewmodels/announcement_viewmodel.dart';
import '../../announcements/presentation/widgets/admin_ann_logic.dart';
import '../notificaciones_logic.dart';
import 'notificaciones_bell.dart';
import 'notificaciones_widgets.dart';

/// Campana del alumno: avisos que publica el admin.
class AlumnoNotificacionesBell extends StatelessWidget {
  final String uid;

  AlumnoNotificacionesBell({required this.uid})
    : super(key: ValueKey('campana-alumno-$uid'));

  @override
  Widget build(BuildContext context) {
    return NotificacionesBell(
      clave: 'alumno_$uid',
      fechas: () => context
          .read<AnnouncementViewModel>()
          .activeAnnouncements
          .map((avisos) => [for (final a in avisos) a.createdAt]),
      pagina: (visto) => AlumnoNotificacionesPage(visto: visto),
    );
  }
}

/// Avisos vigentes del gimnasio. Incluye los que el alumno ya descartó del
/// banner del inicio, así que aquí siempre se pueden volver a leer.
class AlumnoNotificacionesPage extends StatefulWidget {
  final DateTime? visto;

  const AlumnoNotificacionesPage({super.key, this.visto});

  @override
  State<AlumnoNotificacionesPage> createState() =>
      _AlumnoNotificacionesPageState();
}

class _AlumnoNotificacionesPageState extends State<AlumnoNotificacionesPage> {
  late final Stream<List<Announcement>> _avisos = context
      .read<AnnouncementViewModel>()
      .activeAnnouncements;

  @override
  Widget build(BuildContext context) {
    return NotificacionesScaffold<Announcement>(
      subtitulo: 'Avisos del gimnasio',
      stream: _avisos,
      fechaDe: (a) => a.createdAt,
      iconoVacio: Icons.notifications_none_rounded,
      tituloVacio: 'Sin avisos',
      textoVacio: 'Aquí verás las suspensiones y novedades del gimnasio.',
      fila: _fila,
    );
  }

  Widget _fila(Announcement a) {
    final now = DateTime.now();
    final estilo = announcementTypeStyle(a.type);
    return NotificacionTile(
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: estilo.color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(estilo.icon, size: 22, color: estilo.color),
      ),
      titulo: a.title,
      detalle: a.message,
      cuando: haceCuanto(a.createdAt ?? now, now),
      nueva: esNotificacionNueva(a.createdAt, widget.visto, now),
    );
  }
}
