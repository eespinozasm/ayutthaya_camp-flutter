import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/config/app_constants.dart';
import '../../../../core/services/attendance_window.dart';
import '../viewmodels/dashboard_viewmodel.dart';
import 'perfil_page.dart';
import '../../../auth/presentation/viewmodels/auth_viewmodel.dart';
import '../../../bookings/viewmodels/booking_viewmodel.dart';
import '../../../bookings/models/booking.dart';
import '../../../schedules/viewmodels/class_schedule_viewmodel.dart';
import '../../../../core/services/chilean_holidays.dart';
import '../../../announcements/presentation/widgets/announcements_banner.dart';
import '../../../growth/presentation/viewmodels/growth_viewmodel.dart';
import '../../../notifications/presentation/alumno_notificaciones.dart';
import '../../../onboarding/onboarding_tours.dart';
import '../../domain/dashboard_logic.dart';
import '../widgets/class_summary_card.dart';
import '../widgets/dashboard_plan_card.dart';
import '../widgets/dashboard_top_bar.dart';
import 'package:ayutthaya_camp/core/ui/coach_tour.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import '../widgets/mini_camino_card.dart';
import '../widgets/next_class_hero.dart';
import '../widgets/week_strip.dart';
import 'package:ayutthaya_camp/core/ui/dash_components.dart';

// TODO: ajusta el import a la página real donde el alumno elige escuela/plan/sube comprobante
// import '../../seleccion_escuela/presentation/pages/seleccion_escuela_page.dart';

class DashboardPage extends StatefulWidget {
  final VoidCallback? onNavigateToPagos;
  final VoidCallback? onNavigateToAgendar;
  final VoidCallback? onNavigateToMisClases;

  const DashboardPage({
    super.key,
    this.onNavigateToPagos,
    this.onNavigateToAgendar,
    this.onNavigateToMisClases,
  });

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  bool _isRefreshing = false;

  // Horarios de las clases de hoy: permiten saber si una reserva es de la
  // primera clase del día (dura 60 min) o de las demás (90 min), lo que
  // define la ventana del botón "Confirmar Asistencia".
  List<String> _horariosHoy = const [];

  @override
  void initState() {
    super.initState();
    _loadHorariosHoy();
    WidgetsBinding.instance.addPostFrameCallback((_) => _cargarCamino());
  }

  /// Carga (o refresca en silencio) el progreso de Mi Camino que resume el
  /// inicio. El ViewModel conserva el contenido anterior mientras recarga.
  Future<void> _cargarCamino() async {
    if (!mounted) return;
    final uid = context.read<AuthViewModel>().currentUser?.uid;
    final growth = context.read<GrowthViewModel>();
    if (uid != null && !growth.loading) await growth.cargar(uid);
  }

  Future<void> _loadHorariosHoy() async {
    try {
      final schedules = await context
          .read<ClassScheduleViewModel>()
          .getSchedulesForDay(
            ChileanHolidays.effectiveDayOfWeek(DateTime.now()),
          )
          .first;
      if (mounted) {
        setState(() {
          _horariosHoy = schedules.map((s) => s.time).toList();
        });
      }
    } catch (e) {
      debugPrint('No se pudieron cargar los horarios de hoy: $e');
    }
  }

  /// Función para actualizar el dashboard
  Future<void> _refreshData() async {
    setState(() => _isRefreshing = true);

    final vm = context.read<DashboardViewModel>();
    await Future.wait([vm.reload(), _cargarCamino()]);

    if (!mounted) return;
    setState(() => _isRefreshing = false);

    // Mostrar mensaje de actualización
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              Icon(Icons.check_circle, color: Colors.white, size: 20),
              SizedBox(width: 12),
              Text('Dashboard actualizado'),
            ],
          ),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 1),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<DashboardViewModel>();

    if (vm.loading) {
      return const Scaffold(
        backgroundColor: Color(0xFF0F0F0F),
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFFFF6A00)),
        ),
      );
    }

    if (vm.errorMsg != null) {
      return Scaffold(
        backgroundColor: const Color(0xFF0F0F0F),
        body: Center(
          child: Text(
            vm.errorMsg!,
            style: const TextStyle(color: Color(0xFFEF4444)),
          ),
        ),
      );
    }

    final uid = context.watch<AuthViewModel>().currentUser?.uid;

    // Datos del alumno / plan
    final planNombre = vm.planNombre ?? 'Sin plan';
    final clasesRestantes = vm.clasesRestantes ?? 0;
    final vigenciaHasta = vm.vigenciaHastaStr ?? '–';

    final agendadas = vm.resumenAgendadas ?? 0;
    final asistidas = vm.resumenAsistidas ?? 0;
    final noAsistidas = vm.resumenNoAsistidas ?? 0;

    final ultimos3Pagos = vm.ultimos3Pagos;

    // Estado de activación del alumno
    final bool estaActivo = vm.estaActivo;

    // Debug logs
    debugPrint('📊 DASHBOARD - Estado actual:');
    debugPrint('   membershipStatus: ${vm.membershipStatus}');
    debugPrint('   estaActivo: $estaActivo');
    debugPrint('   expirationDate: ${vm.expirationDate}');
    debugPrint('   ultimos3Pagos count: ${ultimos3Pagos.length}');
    if (ultimos3Pagos.isNotEmpty) {
      debugPrint('   Primer pago: ${ultimos3Pagos[0]}');
    }

    return Scaffold(
      backgroundColor: DashColors.bg,
      appBar: DashboardTopBar(
        nombre: vm.nombreAlumno,
        actualizando: _isRefreshing,
        campana: uid == null
            ? null
            : TourTarget(
                id: TourIds.campana,
                child: AlumnoNotificacionesBell(uid: uid),
              ),
        perfil: TourTarget(
          id: TourIds.perfil,
          child: _ProfileButton(photoUrl: vm.photoUrl, onTap: _abrirPerfil),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _refreshData,
          color: DashColors.orange,
          backgroundColor: DashColors.surface,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              18,
              8,
              18,
              dashNavClearance(context, extra: 24),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ANUNCIOS DEL GIMNASIO
                    const AnnouncementsBanner(),

                    // BANNER DE ACTIVACIÓN DE CUENTA
                    // (oculto en Fase 1 de acceso libre)
                    if (!AppFlags.freeAccessPhase &&
                        !estaActivo &&
                        vm.membershipStatus != 'pending') ...[
                      _AccountActivationCard(
                        onActivate: () => widget.onNavigateToPagos?.call(),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // HEADER DEL PLAN (oculto en Fase 1 de acceso libre)
                    if (!AppFlags.freeAccessPhase) ...[
                      DashboardPlanCard(
                        planNombre: planNombre,
                        clasesRestantes: clasesRestantes,
                        vigenciaHasta: vigenciaHasta,
                        estaActivo: estaActivo,
                        membershipStatus: vm.membershipStatus,
                        onEstadoTap: () => widget.onNavigateToPagos?.call(),
                      ),
                      const SizedBox(height: 14),
                    ],

                    // PRÓXIMA CLASE + SEMANA
                    _AgendaSection(
                      horariosHoy: _horariosHoy,
                      primeraVez: asistidas == 0,
                      onAgendar: () => widget.onNavigateToAgendar?.call(),
                    ),
                    const SizedBox(height: 14),

                    // RESUMEN DE CLASES
                    TourTarget(
                      id: TourIds.resumenClases,
                      child: ClassSummaryCard(
                        asistidas: asistidas,
                        agendadas: agendadas,
                        noAsistidas: noAsistidas,
                        onVerHistorial: widget.onNavigateToMisClases,
                      ),
                    ),
                    const SizedBox(height: 14),

                    // MI CAMINO (rango, progreso y racha)
                    TourTarget(
                      id: TourIds.miCamino,
                      child: MiniCaminoCard(onTap: _abrirPerfil),
                    ),

                    // ÚLTIMOS 3 PAGOS (oculto en Fase 1 de acceso libre)
                    if (!AppFlags.freeAccessPhase) ...[
                      const SizedBox(height: 14),
                      _Ultimos3PagosCard(
                        pagos: ultimos3Pagos,
                        onVerTodos: () => widget.onNavigateToPagos?.call(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _abrirPerfil() async {
    final repetirRecorrido = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const PerfilPage()));
    if (repetirRecorrido == true && mounted) {
      TourHost.maybeOf(context)?.iniciar();
    }
  }
}

// -----------------------------------------------------------------------------
// WIDGET: BANNER DE ACTIVACIÓN (CTA "Matricularme ahora")
// -----------------------------------------------------------------------------
class _AccountActivationCard extends StatelessWidget {
  final VoidCallback onActivate;

  const _AccountActivationCard({required this.onActivate});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFFFF6A00).withValues(alpha: 0.25),
            const Color(0xFFFF8534).withValues(alpha: 0.15),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFF6A00), width: 2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF6A00).withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFF6A00), Color(0xFFFF8534)],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFF6A00).withValues(alpha: 0.4),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.warning_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Activa tu Membresía',
                      style: TextStyle(
                        color: Color(0xFFFF6A00),
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Completa tu matrícula para empezar',
                      style: TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF6A00),
                foregroundColor: Colors.white,
                elevation: 0,
                shadowColor: const Color(0xFFFF6A00).withValues(alpha: 0.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: onActivate,
              child: const Text(
                'MATRICULARME AHORA',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// últimos 3 pagos
class _Ultimos3PagosCard extends StatelessWidget {
  final List<Map<String, dynamic>> pagos;
  final VoidCallback onVerTodos;

  const _Ultimos3PagosCard({required this.pagos, required this.onVerTodos});

  @override
  Widget build(BuildContext context) {
    debugPrint('🎨 _Ultimos3PagosCard.build - pagos.length: ${pagos.length}');
    if (pagos.isNotEmpty) {
      debugPrint('   Pagos: $pagos');
    }

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFFF6A00).withValues(alpha: 0.3),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF6A00).withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.payments, color: Color(0xFFFF6A00), size: 24),
                  SizedBox(width: 12),
                  Text(
                    'Últimos Pagos',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: onVerTodos,
                child: const Text(
                  'Ver todos',
                  style: TextStyle(
                    color: Color(0xFFFF6A00),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (pagos.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(20.0),
                child: Text(
                  'No hay pagos registrados',
                  style: TextStyle(color: Colors.white60, fontSize: 14),
                ),
              ),
            )
          else
            ...pagos.map((pago) {
              debugPrint('   🎨 Renderizando pago individual: $pago');
              final statusColor = pago['statusColor'] == 'green'
                  ? Colors.green
                  : pago['statusColor'] == 'orange'
                  ? Colors.orange
                  : Colors.red;
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F0F0F),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.3),
                    width: 1.5,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pago['plan'],
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '\$${pago['amount']}',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            statusColor,
                            statusColor.withValues(alpha: 0.8),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: statusColor.withValues(alpha: 0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        pago['status'],
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// PLACEHOLDER TEMPORAL PARA LA PANTALLA DE MATRÍCULA
// (para que compile hasta que metas tu flujo real)
// -----------------------------------------------------------------------------

// -----------------------------------------------------------------------------
// WIDGET: BOTÓN DE PERFIL
// -----------------------------------------------------------------------------
class _ProfileButton extends StatelessWidget {
  final String? photoUrl;
  final VoidCallback onTap;

  const _ProfileButton({required this.photoUrl, required this.onTap});

  @override
  Widget build(BuildContext context) {
    const fallback = Icon(
      Icons.person_rounded,
      color: Colors.white70,
      size: 24,
    );
    return Tooltip(
      message: 'Mi Perfil',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: DashColors.surface,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.14),
              width: 1.5,
            ),
          ),
          child: ClipOval(
            child: (photoUrl == null || photoUrl!.isEmpty)
                ? fallback
                : Image.network(
                    photoUrl!,
                    fit: BoxFit.cover,
                    width: 46,
                    height: 46,
                    errorBuilder: (context, error, stackTrace) => fallback,
                  ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// WIDGET: CLASE DESTACADA + MÁS CLASES DE HOY + SEMANA
// Un solo stream de reservas alimenta las tres piezas.
// -----------------------------------------------------------------------------
class _AgendaSection extends StatefulWidget {
  /// Horarios de hoy, para saber si cada reserva es de la primera clase
  /// del día (define la duración de la ventana de confirmación).
  final List<String> horariosHoy;
  final bool primeraVez;
  final VoidCallback onAgendar;

  const _AgendaSection({
    required this.horariosHoy,
    required this.primeraVez,
    required this.onAgendar,
  });

  @override
  State<_AgendaSection> createState() => _AgendaSectionState();
}

class _AgendaSectionState extends State<_AgendaSection> {
  Stream<List<Booking>>? _stream;

  @override
  void initState() {
    super.initState();
    final uid = context.read<AuthViewModel>().currentUser?.uid;
    if (uid != null) {
      _stream = context.read<BookingViewModel>().getUserBookings(uid);
    }
  }

  Future<void> _confirmar(Booking booking) async {
    final bookingVM = context.read<BookingViewModel>();
    final success = await bookingVM.confirmAttendance(booking.id!);
    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Asistencia confirmada'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final stream = _stream;
    if (stream == null) return const SizedBox.shrink();

    return StreamBuilder<List<Booking>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('Error cargando reservas del inicio: ${snapshot.error}');
          return const DashCard(
            padding: EdgeInsets.all(20),
            child: Text(
              'No pudimos cargar tus clases. Desliza hacia abajo para reintentar.',
              style: TextStyle(color: Colors.white70),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const DashCard(
            child: SizedBox(
              height: 200,
              child: Center(
                child: CircularProgressIndicator(color: DashColors.orange),
              ),
            ),
          );
        }

        final todas = snapshot.data!;
        final now = DateTime.now();
        final agenda = agendaDeHoy(todas, now, horariosHoy: widget.horariosHoy);
        final destacada = agenda.destacada;
        final mostrar = destacada ?? proximaClase(todas, now);
        final semana = semanaActual(
          todas,
          now,
          horariosHoy: widget.horariosHoy,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TourTarget(
              id: TourIds.proximaClase,
              child: NextClassHero(
                booking: mostrar,
                esHoy: destacada != null,
                esPrimeraClaseDelDia: mostrar == null
                    ? false
                    : AttendanceWindow.esPrimeraClaseDelDia(
                        mostrar.scheduleTime,
                        widget.horariosHoy,
                      ),
                primeraVez: widget.primeraVez,
                onConfirm: () => _confirmar(mostrar!),
                onAgendar: widget.onAgendar,
              ),
            ),
            if (agenda.resto.isNotEmpty) ...[
              const SizedBox(height: 14),
              DashLabel(
                destacada != null ? 'Más clases de hoy' : 'Clases de hoy',
              ),
              const SizedBox(height: 10),
              for (final b in agenda.resto)
                _TodayClassCard(
                  booking: b,
                  esPrimeraClaseDelDia: AttendanceWindow.esPrimeraClaseDelDia(
                    b.scheduleTime,
                    widget.horariosHoy,
                  ),
                  onConfirm: () => _confirmar(b),
                ),
            ],
            const SizedBox(height: 14),
            WeekStrip(dias: semana),
          ],
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// WIDGET: TARJETA DE CLASE DEL DÍA
// -----------------------------------------------------------------------------
class _TodayClassCard extends StatelessWidget {
  final Booking booking;
  final VoidCallback onConfirm;
  final bool esPrimeraClaseDelDia;

  const _TodayClassCard({
    required this.booking,
    required this.onConfirm,
    this.esPrimeraClaseDelDia = false,
  });

  String _formatTime(String time24) => horaCorta(time24);

  Color _getStatusColor() {
    if (booking.status == BookingStatus.pendingApproval) return Colors.amber;
    if (booking.status == BookingStatus.rejected) return Colors.red;
    if (booking.userConfirmedAttendance) return Colors.green;
    if (booking.canConfirmAttendance(
      esPrimeraClaseDelDia: esPrimeraClaseDelDia,
    )) {
      return Colors.orange;
    }
    if (booking.missedConfirmationWindow(
      esPrimeraClaseDelDia: esPrimeraClaseDelDia,
    )) {
      return Colors.red;
    }
    return Colors.grey;
  }

  IconData _getStatusIcon() {
    if (booking.status == BookingStatus.pendingApproval) {
      return Icons.hourglass_top;
    }
    if (booking.status == BookingStatus.rejected) return Icons.block;
    if (booking.userConfirmedAttendance) return Icons.check_circle;
    if (booking.canConfirmAttendance(
      esPrimeraClaseDelDia: esPrimeraClaseDelDia,
    )) {
      return Icons.schedule;
    }
    if (booking.missedConfirmationWindow(
      esPrimeraClaseDelDia: esPrimeraClaseDelDia,
    )) {
      return Icons.cancel;
    }
    return Icons.event;
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _getStatusColor();
    final canConfirm = booking.canConfirmAttendance(
      esPrimeraClaseDelDia: esPrimeraClaseDelDia,
    );
    final confirmed = booking.userConfirmedAttendance;
    // Clase de hoy aún sin abrir su ventana: botón visible pero deshabilitado
    // indicando desde cuándo se puede confirmar.
    final preVentana =
        !confirmed &&
        booking.status == BookingStatus.confirmed &&
        !canConfirm &&
        !booking.missedConfirmationWindow(
          esPrimeraClaseDelDia: esPrimeraClaseDelDia,
        );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DashColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: statusColor.withValues(alpha: 0.3),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 70,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF6A00).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _formatTime(booking.scheduleTime),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.orangeAccent,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.scheduleType,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.person,
                          size: 14,
                          color: Colors.white60,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          booking.instructor,
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(_getStatusIcon(), color: statusColor, size: 28),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(Icons.info_outline, size: 16, color: statusColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  booking.getConfirmationStatusText(
                    esPrimeraClaseDelDia: esPrimeraClaseDelDia,
                  ),
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          if ((canConfirm || preVentana) && !confirmed) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: canConfirm ? onConfirm : null,
                icon: Icon(
                  canConfirm ? Icons.check : Icons.lock_clock,
                  size: 20,
                ),
                label: Text(
                  canConfirm
                      ? 'Confirmar Asistencia'
                      : 'Disponible desde las ${_formatTime('${booking.confirmationOpensAt().hour.toString().padLeft(2, '0')}:${booking.confirmationOpensAt().minute.toString().padLeft(2, '0')}')}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orangeAccent,
                  foregroundColor: Colors.black,
                  disabledBackgroundColor: Colors.white12,
                  disabledForegroundColor: Colors.white54,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
