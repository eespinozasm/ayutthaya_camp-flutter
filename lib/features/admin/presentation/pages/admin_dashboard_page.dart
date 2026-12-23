import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import '../../../auth/presentation/viewmodels/auth_viewmodel.dart';
import '../../../notifications/presentation/admin_notificaciones.dart';
import '../viewmodels/admin_dashboard_viewmodel.dart';
import '../widgets/admin_home_logic.dart';
import '../widgets/admin_home_screen.dart';
import 'admin_qr_codes_page.dart';

/// Inicio del panel admin. Los datos salen de [AdminDashboardViewModel]; la
/// presentación vive en `AdminHomeScreen`.
class AdminDashboardPage extends StatefulWidget {
  /// Adónde ir cuando se toca una alerta o "Ver todas". Si es null esos
  /// toques no hacen nada (como antes, cuando eran un TODO).
  final ValueChanged<AdminHomeDestino>? onNavigate;

  const AdminDashboardPage({super.key, this.onNavigate});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  Timer? _reloj;

  /// Ya se mostró contenido alguna vez. Mientras tanto un `reload()` del
  /// ViewModel pone `loading = true` y no vuelve a false hasta que lleguen
  /// nuevos snapshots; sin esto el pull-to-refresh dejaba la pantalla en
  /// carga indefinida.
  bool _cargadoAlgunaVez = false;

  @override
  void initState() {
    super.initState();
    // Otras pantallas admin (p. ej. Códigos QR) formatean fechas en es_ES
    // sin inicializarlo por su cuenta: se hace aquí, como antes.
    unawaited(initializeDateFormatting('es_ES', null));
    // Refresca el estado de las clases (EN CURSO / LISTA) con el paso del
    // tiempo aunque no lleguen datos nuevos.
    _reloj = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  /// Los avisos de pagos son solo para quien puede resolverlos.
  AdminHomeData _datosDe(
    AdminDashboardViewModel vm, {
    required bool conPagos,
  }) => AdminHomeData(
    asistenciasHoy: vm.totalAsistencias,
    capacidadHoy: vm.capacidadTotalHoy,
    clasesCompletadas: vm.clasesCompletadas,
    clasesTotales: vm.clasesTotales,
    nuevosAlumnos: vm.alumnosNuevos,
    ingresos: vm.pagosRecibidos,
    pagosPendientes: conPagos ? vm.pendingPayments : 0,
    // Un pago por revisar y su alumno pendiente son el mismo aviso.
    alumnosPorAprobar: conPagos && vm.pendingPayments == 0
        ? vm.pendingUsers
        : 0,
    membresiasPorVencer: conPagos ? vm.expiringMemberships : 0,
    clases: construirClasesHoy(
      vm.scheduleStats,
      capacidadTotalHoy: vm.capacidadTotalHoy,
      clasesTotales: vm.clasesTotales,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final uid = auth.currentUser?.uid;
    final soloInstructor = auth.seesOnlyOwnClasses ? auth.instructorName : null;

    return ChangeNotifierProvider(
      create: (_) => AdminDashboardViewModel(),
      child: Consumer<AdminDashboardViewModel>(
        builder: (context, viewModel, child) {
          if (!viewModel.loading) _cargadoAlgunaVez = true;

          return AdminHomeScreen(
            loading: viewModel.loading && !_cargadoAlgunaVez,
            errorMsg: viewModel.errorMsg,
            data: _datosDe(viewModel, conPagos: auth.canManagePayments),
            now: DateTime.now(),
            onRefresh: viewModel.reload,
            onNavigate: widget.onNavigate,
            onOpenQr: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const AdminQRCodesPage(),
                ),
              );
            },
            campana: uid == null
                ? null
                : AdminNotificacionesBell(
                    uid: uid,
                    soloInstructor: soloInstructor,
                  ),
          );
        },
      ),
    );
  }
}
