import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/features/admin/presentation/viewmodels/admin_clases_viewmodel.dart';
import 'package:ayutthaya_camp/features/bookings/models/booking.dart';
import 'package:ayutthaya_camp/features/class_photos/models/class_photo.dart';
import 'package:ayutthaya_camp/features/schedules/models/class_schedule.dart';

import 'admin_clases_agregar_sheet.dart';
import 'admin_clases_dialogs.dart';
import 'admin_clases_foto.dart';
import 'admin_clases_logic.dart';
import 'admin_clases_widgets.dart';

/// Una clase del día: fila compacta (terminada / próxima / suspendida) o
/// tarjeta grande (en curso o expandida). Concentra las reservas en vivo y
/// las acciones: suspender, rehabilitar, marcar asistencia, confirmar a todos,
/// agregar a un alumno y subir la foto de la clase.
class AdminClaseTile extends StatefulWidget {
  final ClassSchedule schedule;
  final AdminClasesViewModel viewModel;
  final AdminClaseEstado estado;

  /// Fecha seleccionada (para detectar cambios de día y formatear mensajes).
  final DateTime fecha;

  const AdminClaseTile({
    super.key,
    required this.schedule,
    required this.viewModel,
    required this.estado,
    required this.fecha,
  });

  @override
  State<AdminClaseTile> createState() => _AdminClaseTileState();
}

class _AdminClaseTileState extends State<AdminClaseTile> {
  bool _expanded = false;
  late Stream<List<Booking>> _bookings;
  late Stream<ClassPhoto?> _foto;

  @override
  void initState() {
    super.initState();
    _abrirStreams();
  }

  @override
  void didUpdateWidget(AdminClaseTile old) {
    super.didUpdateWidget(old);
    if (old.schedule.id != widget.schedule.id ||
        old.viewModel != widget.viewModel ||
        !adminMismoDia(old.fecha, widget.fecha)) {
      _abrirStreams();
    }
  }

  // Un solo stream por (horario, fecha): alternar la tarjeta no re-suscribe
  // las reservas. La foto solo se escucha con la lista abierta.
  void _abrirStreams() {
    final id = widget.schedule.id!;
    _bookings = widget.viewModel.getClassBookings(id);
    _foto = widget.viewModel.getClassPhoto(id, widget.fecha);
  }

  String get _hora => adminHoraDisplay(widget.schedule.time);

  String get _fechaCorta =>
      DateFormat('dd MMM yyyy', 'es_ES').format(widget.viewModel.selectedDate);

  void _snack(String mensaje, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(mensaje), backgroundColor: color));
  }

  /// Suspende el horario en la fecha seleccionada.
  Future<void> _suspender() async {
    final motivo = await showAdminSuspenderDialog(
      context,
      hora: widget.schedule.time,
      fecha: _fechaCorta,
    );
    if (motivo == null) return;

    try {
      await widget.viewModel.disableScheduleForSelectedDate(
        widget.schedule.id!,
        reason: motivo,
      );
      _snack(
        'Clase de las ${widget.schedule.time} suspendida para el $_fechaCorta',
        Colors.orange,
      );
    } catch (e) {
      _snack('Error al suspender: $e', Colors.red);
    }
  }

  /// Rehabilita el horario en la fecha seleccionada.
  Future<void> _rehabilitar() async {
    final ok = await showAdminRehabilitarDialog(
      context,
      hora: widget.schedule.time,
      fecha: _fechaCorta,
    );
    if (!ok) return;

    try {
      await widget.viewModel.enableScheduleForSelectedDate(widget.schedule.id!);
      _snack('Clase de las ${widget.schedule.time} rehabilitada', Colors.green);
    } catch (e) {
      _snack('Error al rehabilitar: $e', Colors.red);
    }
  }

  /// Marca la asistencia de un alumno. Se puede cambiar cuando se quiera.
  Future<void> _decidir(Booking booking, {required bool asistio}) async {
    try {
      asistio
          ? await widget.viewModel.markAttendance(booking.id!)
          : await widget.viewModel.markNoShow(booking.id!);
    } catch (e) {
      _snack('Error: $e', Colors.red);
    }
  }

  /// Agrega como asistido a un alumno registrado que fue sin reservar.
  Future<void> _agregar(List<Booking> bookings) async {
    final vigentes = {
      for (final b in bookings)
        if (b.status != BookingStatus.cancelled) b.userId,
    };
    final alumno = await showAdminAgregarAlumnoSheet(
      context,
      hora: _hora,
      alumnos: widget.viewModel.getAlumnos().then(
        (todos) => todos.where((a) => !vigentes.contains(a.id)).toList(),
      ),
    );
    if (alumno == null) return;

    try {
      final cancelada = bookings
          .where((b) => b.userId == alumno.id)
          .firstOrNull;
      cancelada != null
          ? await widget.viewModel.markAttendance(cancelada.id!)
          : await widget.viewModel.addAttendee(widget.schedule, alumno);
      _snack('${alumno.name} quedó como asistido', Colors.green);
    } catch (e) {
      debugPrint('❌ Error agregando alumno: $e');
      _snack('No se pudo agregar. Inténtalo de nuevo.', Colors.red);
    }
  }

  /// Confirma como asistidos a todos los alumnos sin marcar.
  Future<void> _confirmarTodos(List<Booking> bookings) async {
    final ok = await showAdminConfirmarTodosDialog(context);
    if (!ok) return;
    try {
      await widget.viewModel.markAllAttended(bookings);
      _snack('Todos confirmados como asistidos', Colors.green);
    } catch (e) {
      _snack('Error: $e', Colors.red);
    }
  }

  void _alternar() => setState(() => _expanded = !_expanded);

  Widget _lista(List<Booking> bookings) {
    // La foto y agregar alumnos solo tienen sentido si la clase ya se dicta.
    final dictada =
        widget.estado == AdminClaseEstado.enCurso ||
        widget.estado == AdminClaseEstado.completada;

    AdminAlumnosLista alumnos({bool conFoto = false}) => AdminAlumnosLista(
      titulo: conFoto ? '¿Quién vino?' : 'Alumnos inscritos',
      bookings: bookings,
      onDecidir: (b, {required asistio}) => _decidir(b, asistio: asistio),
      onConfirmarTodos: () => _confirmarTodos(bookings),
      onAgregar: dictada ? () => _agregar(bookings) : null,
    );
    if (!dictada) return alumnos();

    return StreamBuilder<ClassPhoto?>(
      stream: _foto,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('❌ Error cargando la foto: ${snapshot.error}');
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (snapshot.connectionState != ConnectionState.waiting) ...[
              AdminClaseFoto(
                photo: snapshot.data,
                pie: '${dashFechaLarga(widget.fecha)} · $_hora',
                onSubir: (bytes, contentType) =>
                    widget.viewModel.uploadClassPhoto(
                      widget.schedule,
                      widget.fecha,
                      bytes,
                      contentType,
                    ),
                onQuitar: widget.viewModel.removeClassPhoto,
              ),
              const SizedBox(height: 18),
            ],
            alumnos(conFoto: snapshot.data != null),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.schedule;
    final estado = widget.estado;

    return StreamBuilder<List<Booking>>(
      stream: _bookings,
      builder: (context, snapshot) {
        final bookings = snapshot.data ?? const <Booking>[];
        final conteo = adminContarReservas(bookings, cupo: s.capacity);
        final grande = estado == AdminClaseEstado.enCurso || _expanded;

        final Widget contenido;
        if (grande) {
          contenido = AdminClaseCard(
            hora: _hora,
            tipo: s.type,
            instructor: s.instructor,
            estado: estado,
            conteo: conteo,
            inscritos: [
              for (final b in bookings)
                if (adminReservaActiva(b.status)) b.userName,
            ],
            listaVisible: _expanded,
            onToggle: _alternar,
            onSuspender: _suspender,
            onRehabilitar: _rehabilitar,
            lista: _expanded ? _lista(bookings) : null,
          );
        } else {
          contenido = AdminClaseRow(
            hora: _hora,
            tipo: s.type,
            instructor: s.instructor,
            estado: estado,
            conteo: conteo,
            onTap: _alternar,
            onRehabilitar: estado == AdminClaseEstado.suspendida
                ? _rehabilitar
                : null,
          );
        }

        return Padding(
          padding: EdgeInsets.only(bottom: 8, top: grande ? 4 : 0),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 180),
            alignment: Alignment.topCenter,
            child: contenido,
          ),
        );
      },
    );
  }
}
