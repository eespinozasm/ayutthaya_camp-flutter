import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../schedules/viewmodels/class_schedule_viewmodel.dart';
import '../../../schedules/models/class_schedule.dart';
import '../../../schedules/models/publico_clase.dart';
import '../../../schedules/services/schedule_override_service.dart';
import '../../../bookings/viewmodels/booking_viewmodel.dart';
import '../../../bookings/models/booking.dart';
import '../../../auth/presentation/viewmodels/auth_viewmodel.dart';
import '../../../auth/presentation/widgets/membership_guard.dart';
import '../../../familia/presentation/widgets/perfil_selector.dart';
import '../../../../core/services/chilean_holidays.dart';
import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import '../../domain/dashboard_logic.dart';
import '../widgets/agendar_class_tile.dart';
import '../widgets/agendar_logic.dart';
import '../widgets/agendar_month_sheet.dart';
import '../widgets/agendar_widgets.dart';

class AgendarPage extends StatefulWidget {
  /// [firestore] y [suspendedIdsForDate] existen solo para tests: permiten
  /// reemplazar la instancia real de Firestore y el stream de horarios
  /// suspendidos. En la app se dejan en null.
  final FirebaseFirestore? firestore;
  final Stream<Set<String>> Function(DateTime date)? suspendedIdsForDate;

  const AgendarPage({super.key, this.firestore, this.suspendedIdsForDate});

  @override
  State<AgendarPage> createState() => _AgendarPageState();
}

class _AgendarPageState extends State<AgendarPage> {
  /// Día elegido, siempre sin hora.
  late DateTime _selectedDay;
  bool _localeInitialized = false;
  ScheduleOverrideService? _overrideService;

  /// Días hacia adelante que se pueden agendar (igual que antes).
  static const int _diasAgendables = 90;

  // Stream de horarios activos: se crea una sola vez para que reconstruir la
  // pantalla no lo vuelva a suscribir (y no parpadee el spinner).
  late final Stream<List<ClassSchedule>> _schedulesStream;
  List<ClassSchedule>? _schedules;

  // Días en que el alumno ya tiene clase (punto ámbar en la tira y el mes).
  StreamSubscription<List<Booking>>? _bookingsSub;
  String? _bookingsUid;
  Set<DateTime> _diasReservados = const {};

  // Horarios suspendidos del día elegido: un stream por día.
  Stream<Set<String>>? _overridesStream;
  DateTime? _overridesDay;

  // Contador de clases del plan: se recarga solo tras una reserva exitosa.
  Future<Map<String, dynamic>>? _limitFuture;
  String? _limitUid;

  // Sube tras reservar para que las tarjetas recarguen cupos y estado.
  int _bookingRefresh = 0;

  final GlobalKey _monthButtonKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _selectedDay = soloFecha(DateTime.now());
    _schedulesStream = context
        .read<ClassScheduleViewModel>()
        .getActiveSchedules();
    _initializeLocale();
  }

  @override
  void dispose() {
    _bookingsSub?.cancel();
    super.dispose();
  }

  Future<void> _initializeLocale() async {
    await initializeDateFormatting('es_ES', null);
    if (!mounted) return;
    setState(() {
      _localeInitialized = true;
    });
  }

  /// Escucha las reservas del perfil activo solo para marcar sus días con un
  /// punto ámbar. Si falla, el punto simplemente no aparece. Al cambiar de
  /// perfil (apoderado ↔ hijo) se vuelve a suscribir.
  void _subscribeToBookings(String? userId) {
    if (userId == _bookingsUid) return;
    _bookingsSub?.cancel();
    _bookingsUid = userId;
    _diasReservados = const {};
    if (userId == null) return;
    _bookingsSub = context
        .read<BookingViewModel>()
        .getUserBookings(userId)
        .listen(
          (reservas) {
            if (!mounted) return;
            setState(() => _diasReservados = diasConReserva(reservas));
          },
          onError: (Object e) {
            debugPrint('Error escuchando reservas del alumno: $e');
          },
        );
  }

  // Obtener clases del día desde Firebase
  List<ClassSchedule> _getSchedulesForDay(
    List<ClassSchedule> allSchedules,
    DateTime day,
  ) {
    // Feriados de lunes a viernes usan el horario del sábado
    final dayOfWeek = ChileanHolidays.effectiveDayOfWeek(day);
    return allSchedules
        .where((schedule) => schedule.isOnDay(dayOfWeek))
        .toList();
  }

  // Formatear hora en formato 12h
  String _formatTime(String time24) {
    final parts = time24.split(':');
    final hour = int.parse(parts[0]);
    final minute = parts[1];

    if (hour < 12) {
      return hour == 0 ? '12:$minute AM' : '$hour:$minute AM';
    } else if (hour == 12) {
      return '12:$minute PM';
    } else {
      return '${hour - 12}:$minute PM';
    }
  }

  // Verificar si una clase ya pasó (solo aplica para el día de hoy)
  bool _hasClassPassed(String time24, DateTime classDate) {
    final now = DateTime.now();

    // Solo verificar si es hoy
    final isToday =
        classDate.year == now.year &&
        classDate.month == now.month &&
        classDate.day == now.day;

    if (!isToday) {
      return false; // Si no es hoy, la clase no ha pasado
    }

    // Parsear la hora de la clase
    final timeParts = time24.split(':');
    final classHour = int.parse(timeParts[0]);
    final classMinute = int.parse(timeParts[1]);

    // Crear DateTime de la clase de hoy
    final classDateTime = DateTime(
      now.year,
      now.month,
      now.day,
      classHour,
      classMinute,
    );

    // Verificar si la clase ya pasó
    return classDateTime.isBefore(now);
  }

  /// Chip del plan: ilimitado, o cuántas clases del mes lleva usadas.
  Widget _buildClassCounter() {
    final authVM = context.read<AuthViewModel>();
    final userId = authVM.perfilActivoId;

    if (userId == null) {
      return const SizedBox.shrink();
    }

    if (_limitFuture == null || _limitUid != userId) {
      _limitUid = userId;
      _limitFuture = _getClassLimitInfo(userId);
    }

    return FutureBuilder<Map<String, dynamic>>(
      key: ValueKey('class_counter_$userId'),
      future: _limitFuture,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const SizedBox.shrink();
        }

        final data = snapshot.data!;
        return AgendarPlanChip(
          // null = plan ilimitado
          clasesPorMes: data['classesPerMonth'] as int?,
          usadas: data['bookedThisMonth'] as int,
        );
      },
    );
  }

  Future<Map<String, dynamic>> _getClassLimitInfo(String userId) async {
    try {
      // Obtener información del usuario
      final userDoc = await (widget.firestore ?? FirebaseFirestore.instance)
          .collection('users')
          .doc(userId)
          .get();

      final classesPerMonth = userDoc.data()?['classesPerMonth'];

      if (!mounted) {
        return {'classesPerMonth': classesPerMonth, 'bookedThisMonth': 0};
      }

      // Obtener clases agendadas este mes
      final bookingVM = context.read<BookingViewModel>();
      final bookedThisMonth = await bookingVM.getUserBookedClassesThisMonth(
        userId,
        DateTime.now(),
      );

      return {
        'classesPerMonth': classesPerMonth,
        'bookedThisMonth': bookedThisMonth,
      };
    } catch (e) {
      debugPrint('Error obteniendo info de límite de clases: $e');
      return {'classesPerMonth': null, 'bookedThisMonth': 0};
    }
  }

  DateTime _ultimoDiaAgendable(DateTime hoy) =>
      DateTime(hoy.year, hoy.month, hoy.day + _diasAgendables);

  /// Selecciona [day] si está dentro del rango agendable (hoy a 90 días).
  void _selectDay(DateTime day) {
    final hoy = soloFecha(DateTime.now());
    final destino = soloFecha(day);
    if (!enRangoAgendable(destino, hoy, _ultimoDiaAgendable(hoy))) return;
    if (mismoDia(destino, _selectedDay)) return;
    setState(() {
      _selectedDay = destino;
    });
  }

  /// Cambia a la semana anterior (-1) o siguiente (+1) de la tira.
  void _moveWeek(int direccion) {
    final hoy = soloFecha(DateTime.now());
    final destino = semanaAdyacente(
      _selectedDay,
      direccion,
      hoy: hoy,
      ultimoDia: _ultimoDiaAgendable(hoy),
    );
    if (destino != null) _selectDay(destino);
  }

  Stream<Set<String>> _suspendedIdsFor(DateTime day) {
    final actual = _overridesStream;
    final diaActual = _overridesDay;
    if (actual != null && diaActual != null && mismoDia(diaActual, day)) {
      return actual;
    }
    final factory =
        widget.suspendedIdsForDate ??
        (_overrideService ??= ScheduleOverrideService())
            .disabledScheduleIdsForDate;
    _overridesDay = day;
    return _overridesStream = factory(day);
  }

  Future<void> _openMonthSheet() async {
    final hoy = soloFecha(DateTime.now());

    // El panel cae justo bajo el botón del mes.
    var top = MediaQuery.paddingOf(context).top + 66;
    final box = _monthButtonKey.currentContext?.findRenderObject();
    if (box is RenderBox && box.hasSize) {
      top = box.localToGlobal(Offset(0, box.size.height)).dy + 8;
    }

    final elegido = await showAgendarMonthSheet(
      context,
      top: top,
      selected: _selectedDay,
      today: hoy,
      lastDay: _ultimoDiaAgendable(hoy),
      hasClasses: (day) {
        final horarios = _schedules;
        return horarios != null && hayClasesEn(horarios, day);
      },
      hasBooking: (day) => _diasReservados.contains(soloFecha(day)),
    );

    if (elegido != null && mounted) _selectDay(elegido);
  }

  Future<void> _bookClass(ClassSchedule schedule) async {
    final authVM = context.read<AuthViewModel>();
    final bookingVM = context.read<BookingViewModel>();
    // Perfil activo: el propio alumno o el hijo que eligió el apoderado.
    final perfilId = authVM.perfilActivoId;

    if (perfilId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Debes iniciar sesión para reservar'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Verificar si ya tiene reserva
    final hasBooking = await bookingVM.hasBookingForClass(
      perfilId,
      schedule.id!,
      _selectedDay,
    );

    if (!mounted) return;

    if (hasBooking) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ya tienes una reserva para esta clase'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Mostrar diálogo de confirmación
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A2A2A),
        title: const Text(
          'Confirmar Reserva',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          '¿Deseas reservar ${schedule.type} con ${schedule.instructor} el ${DateFormat('dd/MM/yyyy', 'es_ES').format(_selectedDay)} a las ${_formatTime(schedule.time)}?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Colors.white70),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orangeAccent,
            ),
            child: const Text(
              'Confirmar',
              style: TextStyle(color: Colors.black),
            ),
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
        child: CircularProgressIndicator(color: Colors.orangeAccent),
      ),
    );

    // Normalizar la fecha seleccionada (solo año, mes, día)
    final normalizedDate = DateTime(
      _selectedDay.year,
      _selectedDay.month,
      _selectedDay.day,
    );

    debugPrint('🔍 BOOKING - Fecha seleccionada original: $_selectedDay');
    debugPrint('🔍 BOOKING - Fecha normalizada: $normalizedDate');

    // Crear la reserva
    final booking = Booking(
      userId: perfilId,
      userName: authVM.perfilActivoNombre,
      // Contacto: siempre el correo del apoderado (los hijos no tienen).
      userEmail: authVM.perfilActivoEmail,
      scheduleId: schedule.id!,
      scheduleTime: schedule.time,
      scheduleType: schedule.type,
      instructor: schedule.instructor,
      classDate: normalizedDate,
      createdAt: DateTime.now(),
    );

    final success = await bookingVM.createBooking(booking);

    if (!mounted) return;
    Navigator.pop(context); // Cerrar loading

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Clase "${schedule.type}" reservada exitosamente'),
          backgroundColor: Colors.green,
        ),
      );
      // Refrescar el contador del plan y que las tarjetas recarguen sus
      // cupos y su estado "agendada".
      setState(() {
        _limitFuture = null;
        _bookingRefresh++;
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(bookingVM.errorMessage ?? 'Error al reservar'),
          backgroundColor: Colors.red,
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
              AgendarHeader(title: 'Agendar clase'),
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

    final hoy = soloFecha(DateTime.now());
    final ultimoDia = _ultimoDiaAgendable(hoy);
    final auth = context.watch<AuthViewModel>();
    final perfilId = auth.perfilActivoId;
    final uid = auth.currentUser?.uid;
    _subscribeToBookings(perfilId);

    return MembershipGuard(
      pageName: 'Agendar',
      child: Scaffold(
        backgroundColor: DashColors.bg,
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                children: [
                  AgendarHeader(
                    title: 'Agendar clase',
                    action: KeyedSubtree(
                      key: _monthButtonKey,
                      child: AgendarMonthButton(
                        label: mesAnioCorto(_selectedDay),
                        onTap: _openMonthSheet,
                      ),
                    ),
                  ),
                  // Por quién se agenda (solo apoderados con hijos)
                  if (auth.tieneHijos && uid != null)
                    PerfilSelector(
                      padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                      opciones: opcionesDePerfil(
                        uid: uid,
                        nombrePropio: auth.perfilActivoEsHijo
                            ? (auth.currentUser?.displayName ?? '')
                            : auth.perfilActivoNombre,
                        hijos: auth.hijos,
                      ),
                      activoId: perfilId,
                      onSelect: auth.activarPerfil,
                    ),
                  // Horarios desde Firebase: alimentan la tira de días
                  // (puntos y días sin clases) y la lista del día.
                  Expanded(
                    child: StreamBuilder<List<ClassSchedule>>(
                      stream: _schedulesStream,
                      builder: (context, snapshot) {
                        if (snapshot.hasData) _schedules = snapshot.data;

                        return Column(
                          children: [
                            AgendarWeekStrip(
                              days: diasDeSemana(
                                seleccionado: _selectedDay,
                                hoy: hoy,
                                ultimoDia: ultimoDia,
                                horarios: snapshot.data,
                                diasReservados: _diasReservados,
                              ),
                              onSelect: _selectDay,
                              onPrevWeek: () => _moveWeek(-1),
                              onNextWeek: () => _moveWeek(1),
                            ),
                            AgendarDateBar(
                              fecha: dashFechaLarga(_selectedDay),
                              trailing: _buildClassCounter(),
                            ),
                            Expanded(child: _buildClases(snapshot)),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildClases(AsyncSnapshot<List<ClassSchedule>> snapshot) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const Center(
        child: CircularProgressIndicator(color: DashColors.orange),
      );
    }

    if (snapshot.hasError) {
      // Log detallado del error
      debugPrint('❌ ERROR EN AGENDAR_PAGE - StreamBuilder:');
      debugPrint('Error: ${snapshot.error}');
      debugPrint('StackTrace: ${snapshot.stackTrace}');

      return AgendarErrorState(mensaje: snapshot.error.toString());
    }

    final allSchedules = snapshot.data ?? [];
    final classes = _getSchedulesForDay(allSchedules, _selectedDay);

    if (classes.isEmpty) {
      return const AgendarEmptyState();
    }

    // Horarios del día: definen cuál es la primera clase (60 min) y cuáles
    // las demás (90 min).
    final horariosDelDia = classes.map((s) => s.time).toList();

    // Lista plana: cada franja (Mañana/Tarde/Noche) seguida de sus clases.
    final items = <Object>[
      for (final grupo in agruparPorFranja(classes)) ...[
        grupo.franja,
        ...grupo.clases,
      ],
    ];

    // Horarios suspendidos puntualmente en la fecha seleccionada
    return StreamBuilder<Set<String>>(
      stream: _suspendedIdsFor(_selectedDay),
      builder: (context, overridesSnapshot) {
        final suspendedIds = overridesSnapshot.data ?? const <String>{};

        return Stack(
          children: [
            ListView.builder(
              padding: EdgeInsets.fromLTRB(
                18,
                6,
                18,
                dashNavClearance(context, extra: 24),
              ),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                if (item is FranjaClase) {
                  return AgendarGrupoLabel(etiquetaFranja(item));
                }

                final schedule = item as ClassSchedule;
                final auth = context.read<AuthViewModel>();
                final perfil = auth.perfilAgendable;

                // Usar un widget con estado para evitar flickering
                return ClassScheduleCard(
                  key: ValueKey(
                    '${schedule.id}_${_selectedDay.toString()}_'
                    '${auth.perfilActivoId}',
                  ),
                  schedule: schedule,
                  selectedDay: _selectedDay,
                  onBook: () => _bookClass(schedule),
                  hasClassPassed: _hasClassPassed,
                  isSuspended: suspendedIds.contains(schedule.id),
                  duracionMin: duracionClaseMin(schedule.time, horariosDelDia),
                  refreshToken: _bookingRefresh,
                  motivoBloqueo: motivoBloqueo(perfil, schedule.publico),
                  nombreHijo: auth.hijoActivo?.nombre,
                );
              },
            ),
            // Difumina el final de la lista contra el fondo.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 40,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        DashColors.bg.withValues(alpha: 0),
                        DashColors.bg,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// Widget con estado para evitar flickering al hacer scroll
class ClassScheduleCard extends StatefulWidget {
  final ClassSchedule schedule;
  final DateTime selectedDay;
  final VoidCallback onBook;
  final bool Function(String, DateTime) hasClassPassed;
  final bool isSuspended; // Horario deshabilitado solo para esta fecha

  /// Duración de la clase en minutos (60 la primera del día, 90 las demás).
  final int duracionMin;

  /// Cambia tras una reserva exitosa para recargar cupos y estado.
  final int refreshToken;

  /// Motivo por el que este alumno no puede agendarla, o null si puede.
  final String? motivoBloqueo;

  /// Nombre del hijo activo: el botón dice "Agendar a Mateo".
  final String? nombreHijo;

  const ClassScheduleCard({
    super.key,
    required this.schedule,
    required this.selectedDay,
    required this.onBook,
    required this.hasClassPassed,
    this.isSuspended = false,
    this.duracionMin = 90,
    this.refreshToken = 0,
    this.motivoBloqueo,
    this.nombreHijo,
  });

  @override
  State<ClassScheduleCard> createState() => _ClassScheduleCardState();
}

class _ClassScheduleCardState extends State<ClassScheduleCard>
    with AutomaticKeepAliveClientMixin {
  int? _bookedCount;
  bool? _alreadyBooked;
  bool _isLoading = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didUpdateWidget(ClassScheduleCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Solo recargar si cambió el día seleccionado
    if (oldWidget.selectedDay != widget.selectedDay ||
        oldWidget.schedule.id != widget.schedule.id) {
      // Marcar como loading inmediatamente para evitar mostrar datos incorrectos
      setState(() {
        _isLoading = true;
      });
      _loadData();
    } else if (oldWidget.refreshToken != widget.refreshToken) {
      // Tras una reserva: recarga sin volver al estado de carga.
      _loadData();
    }
  }

  Future<void> _loadData() async {
    final bookingVM = context.read<BookingViewModel>();
    final authVM = context.read<AuthViewModel>();
    final userId = authVM.perfilActivoId ?? '';

    try {
      final results = await Future.wait([
        bookingVM.getBookedCount(widget.schedule.id!, widget.selectedDay),
        bookingVM.hasUserBookedSchedule(
          userId,
          widget.schedule.id!,
          widget.selectedDay,
        ),
      ]);

      if (mounted) {
        setState(() {
          _bookedCount = results[0] as int;
          _alreadyBooked = results[1] as bool;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error cargando datos de clase: $e');
      if (mounted) {
        setState(() {
          _bookedCount = 0;
          _alreadyBooked = false;
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // Required for AutomaticKeepAliveClientMixin

    // Usar valores por defecto mientras carga
    final enrolled = _bookedCount ?? 0;
    final cupos = cuposInfo(
      capacidad: widget.schedule.capacity,
      inscritos: enrolled,
    );
    final alreadyBooked = _alreadyBooked ?? false;
    // Una clase suspendida se muestra atenuada igual que una finalizada
    final hasPassed =
        widget.isSuspended ||
        widget.hasClassPassed(widget.schedule.time, widget.selectedDay);

    final accion = accionDeClase(
      cargando: _isLoading,
      suspendida: widget.isSuspended,
      pasada: hasPassed,
      llena: cupos.llena,
      agendada: alreadyBooked,
      bloqueada: widget.motivoBloqueo != null,
    );

    return AgendarClassTile(
      hora: horaCorta(widget.schedule.time),
      duracion: textoDuracion(widget.duracionMin),
      nombre: widget.schedule.type,
      instructor: widget.schedule.instructor,
      cupos: _isLoading ? null : cupos,
      accion: accion,
      motivoBloqueo: widget.motivoBloqueo,
      nombreHijo: widget.nombreHijo,
      onBook: widget.onBook,
    );
  }
}
