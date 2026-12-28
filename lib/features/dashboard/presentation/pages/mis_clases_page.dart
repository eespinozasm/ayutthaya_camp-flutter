import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import '../../../../core/services/chilean_holidays.dart';
import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import '../../../auth/presentation/viewmodels/auth_viewmodel.dart';
import '../../../auth/presentation/widgets/membership_guard.dart';
import '../../../bookings/models/booking.dart';
import '../../../bookings/viewmodels/booking_viewmodel.dart';
import '../../../class_photos/models/class_photo.dart';
import '../../../schedules/viewmodels/class_schedule_viewmodel.dart';
import '../widgets/misclases_logic.dart';
import '../widgets/misclases_sheet_body.dart';
import '../widgets/misclases_widgets.dart';

class MisClasesPage extends StatefulWidget {
  /// [ahora] existe solo para tests: fija la hora actual. En la app se deja
  /// en null y se usa `DateTime.now()`.
  final DateTime Function()? ahora;

  const MisClasesPage({super.key, this.ahora});

  @override
  State<MisClasesPage> createState() => _MisClasesPageState();
}

class _MisClasesPageState extends State<MisClasesPage> {
  MisClasesTab _tab = MisClasesTab.proximas;
  bool _localeInitialized = false;

  // Horarios por día de la semana (1=Lun..7=Dom): permiten saber si una
  // reserva es de la primera clase del día (60 min) o del resto (90 min),
  // lo que define la ventana del botón "Confirmar Asistencia".
  Map<int, List<String>> _horariosPorDia = const {};

  // Una sola consulta de reservas del alumno, compartida por las tres
  // pestañas. Se crea una vez por usuario para que reconstruir la pantalla no
  // la vuelva a suscribir (y no parpadee el spinner).
  Stream<List<Booking>>? _bookingsStream;
  Stream<Map<String, ClassPhoto>>? _fotosStream;
  String? _bookingsUid;

  // Reservas cuya confirmación de asistencia está en curso.
  final Set<String> _confirmando = {};

  @override
  void initState() {
    super.initState();
    _initializeLocale();
    _loadHorarios();
  }

  Future<void> _loadHorarios() async {
    try {
      final schedules = await context
          .read<ClassScheduleViewModel>()
          .getActiveSchedules()
          .first;
      final porDia = <int, List<String>>{};
      for (final schedule in schedules) {
        for (final dia in schedule.daysOfWeek) {
          porDia.putIfAbsent(dia, () => []).add(schedule.time);
        }
      }
      if (mounted) {
        setState(() {
          _horariosPorDia = porDia;
        });
      }
    } catch (e) {
      debugPrint('No se pudieron cargar los horarios: $e');
    }
  }

  Future<void> _initializeLocale() async {
    await initializeDateFormatting('es_ES', null);
    if (mounted) {
      setState(() {
        _localeInitialized = true;
      });
    }
  }

  DateTime _now() => (widget.ahora ?? DateTime.now)();

  Stream<List<Booking>> _streamFor(String uid) {
    if (_bookingsStream == null || _bookingsUid != uid) {
      _bookingsUid = uid;
      final vm = context.read<BookingViewModel>();
      _bookingsStream = vm.getUserBookings(uid);
      _fotosStream = vm.getClassPhotos(uid);
    }
    return _bookingsStream!;
  }

  Future<void> _confirmarAsistencia(Booking booking) async {
    final id = booking.id;
    if (id == null || _confirmando.contains(id)) return;

    final bookingVM = context.read<BookingViewModel>();
    setState(() => _confirmando.add(id));
    var success = false;
    try {
      success = await bookingVM.confirmAttendance(id);
    } finally {
      if (mounted) setState(() => _confirmando.remove(id));
    }

    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Asistencia confirmada'),
          backgroundColor: DashColors.green,
        ),
      );
    }
  }

  Future<void> _cancelClass(Booking booking) async {
    // Validar que falten más de 24 horas para la clase
    final hoursUntilClass = booking.classStartDateTime
        .difference(_now())
        .inHours;
    final fecha = DateFormat('dd MMM yyyy', 'es_ES').format(booking.classDate);
    final hora = hora12(booking.scheduleTime);

    if (hoursUntilClass < horasMinimasParaCancelar) {
      // No se puede cancelar porque faltan menos de 24 horas
      await showDashSheet<void>(
        context,
        builder: (ctx) => MisClasesSheetBody(
          icon: Icons.warning_amber_rounded,
          tone: DashColors.orangeSoft,
          title: 'No se puede cancelar',
          message: mensajeCancelacionBloqueada(
            fecha: fecha,
            hora: hora,
            horas: hoursUntilClass,
          ),
          actions: [
            DashButton(label: 'Entendido', onPressed: () => Navigator.pop(ctx)),
          ],
        ),
      );
      return;
    }

    final confirmed = await showDashSheet<bool>(
      context,
      builder: (ctx) => MisClasesSheetBody(
        icon: Icons.event_busy_rounded,
        tone: DashColors.red,
        title: 'Cancelar Reserva',
        message: mensajeConfirmarCancelacion(
          tipo: booking.scheduleType,
          fecha: fecha,
          hora: hora,
          horas: hoursUntilClass,
        ),
        actions: [
          DashButton(
            label: 'Sí, Cancelar',
            kind: DashButtonKind.danger,
            onPressed: () => Navigator.pop(ctx, true),
          ),
          DashButton(
            label: 'No',
            kind: DashButtonKind.secondary,
            onPressed: () => Navigator.pop(ctx, false),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    // Mostrar loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(color: DashColors.orange),
      ),
    );

    final bookingVM = context.read<BookingViewModel>();
    final success = await bookingVM.cancelBooking(
      booking.id!,
      'Cancelado por el usuario',
    );

    if (!mounted) return;
    Navigator.pop(context); // Cerrar loading

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Reserva cancelada exitosamente'),
          backgroundColor: DashColors.orange,
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(bookingVM.errorMessage ?? 'Error al cancelar'),
          backgroundColor: DashColors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_localeInitialized) {
      return Scaffold(
        backgroundColor: DashColors.bg,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: const [
              DashPageHeader(title: 'Mis clases'),
              Expanded(
                child: Center(
                  child: CircularProgressIndicator(color: DashColors.orange),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final authVM = context.watch<AuthViewModel>();
    final user = authVM.currentUser;

    if (user == null) {
      return const Scaffold(
        backgroundColor: DashColors.bg,
        body: SafeArea(
          bottom: false,
          child: Center(
            child: Text(
              'Debes iniciar sesión para ver tus clases',
              style: TextStyle(color: Colors.white70),
            ),
          ),
        ),
      );
    }

    return MembershipGuard(
      pageName: 'Mis Clases',
      child: Scaffold(
        backgroundColor: DashColors.bg,
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: StreamBuilder<List<Booking>>(
                // Reservas del perfil activo (el alumno o su hijo).
                stream: _streamFor(authVM.perfilActivoId ?? user.uid),
                builder: (context, snapshot) {
                  final now = _now();
                  final todas = snapshot.data;
                  final proximas = todas == null
                      ? null
                      : reservasDeTab(todas, MisClasesTab.proximas, now).length;

                  return Column(
                    children: [
                      DashPageHeader(
                        title: 'Mis clases',
                        subtitle: proximas == null
                            ? null
                            : subtituloProximas(proximas),
                      ),
                      DashSegmented(
                        labels: misClasesTabLabels,
                        index: _tab.index,
                        onChanged: (i) =>
                            setState(() => _tab = MisClasesTab.values[i]),
                      ),
                      Expanded(
                        child: StreamBuilder<Map<String, ClassPhoto>>(
                          stream: _fotosStream,
                          builder: (context, fotos) {
                            if (fotos.hasError) {
                              debugPrint('❌ Fotos de clase: ${fotos.error}');
                            }
                            return _buildCuerpo(
                              snapshot,
                              now,
                              fotos.data ?? const {},
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCuerpo(
    AsyncSnapshot<List<Booking>> snapshot,
    DateTime now,
    Map<String, ClassPhoto> fotos,
  ) {
    if (snapshot.hasError) {
      // Log detallado del error: en pantalla solo va un mensaje amable.
      debugPrint('❌ ERROR EN MIS_CLASES_PAGE - StreamBuilder (Bookings):');
      debugPrint('Error: ${snapshot.error}');
      debugPrint('StackTrace: ${snapshot.stackTrace}');
      return MisClasesErrorState(faltaIndice: esErrorDeIndice(snapshot.error));
    }

    if (!snapshot.hasData) {
      return const Center(
        child: CircularProgressIndicator(color: DashColors.orange),
      );
    }

    final reservas = reservasDeTab(snapshot.data!, _tab, now);
    if (reservas.isEmpty) {
      return MisClasesEmptyState(tab: _tab);
    }

    // Lista plana: la etiqueta de cada día seguida de sus tarjetas.
    final items = <Object>[
      for (final grupo in agruparPorDia(reservas, now)) ...[
        grupo.etiqueta,
        ...grupo.reservas,
      ],
    ];

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(18, 0, 18, dashNavClearance(context)),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        if (item is String) return MisClasesGroupLabel(item);
        return _buildCard(item as Booking, now, fotos);
      },
    );
  }

  Widget _buildCard(
    Booking booking,
    DateTime now,
    Map<String, ClassPhoto> fotos,
  ) {
    final horariosDia =
        _horariosPorDia[ChileanHolidays.effectiveDayOfWeek(
          booking.classDate,
        )] ??
        const <String>[];
    final acciones = accionesDeReserva(
      booking,
      now: now,
      horariosDia: horariosDia,
    );
    final id = booking.id;

    return MisClasesCard(
      key: ValueKey('misclases_card_${id ?? booking.hashCode}'),
      booking: booking,
      estado: estadoDeReserva(booking, now: now, horariosDia: horariosDia),
      acciones: acciones,
      esHoy:
          booking.classDate.year == now.year &&
          booking.classDate.month == now.month &&
          booking.classDate.day == now.day,
      confirmando: id != null && _confirmando.contains(id),
      onConfirm: () => _confirmarAsistencia(booking),
      onCancel: () => _cancelClass(booking),
      foto: booking.status == BookingStatus.attended
          ? fotos[ClassPhoto.idFor(booking.scheduleId, booking.classDate)]
          : null,
    );
  }
}
