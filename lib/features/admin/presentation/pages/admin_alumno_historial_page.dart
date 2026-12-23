import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import '../../../auth/presentation/viewmodels/auth_viewmodel.dart';
import '../../../bookings/models/booking.dart';
import '../../../payments/viewmodels/payment_viewmodel.dart';
import '../../../plans/viewmodels/plan_viewmodel.dart';
import '../widgets/admin_historial_logic.dart';
import '../widgets/admin_historial_widgets.dart';
import '../widgets/admin_registrar_pago.dart';

/// Historial de clases de un alumno (vista admin).
///
/// Muestra todas sus reservas (pasadas y futuras) agrupadas por mes con su
/// estado, más un resumen: rango actual del ranking, asistidas, no asistidas
/// y pendientes. Los dueños ven además su membresía y registran pagos.
class AdminAlumnoHistorialPage extends StatefulWidget {
  final String userId;
  final String userName;
  final String userEmail;

  /// Solo para tests; por defecto usa `FirebaseFirestore.instance`.
  final FirebaseFirestore? firestore;

  const AdminAlumnoHistorialPage({
    super.key,
    required this.userId,
    required this.userName,
    required this.userEmail,
    this.firestore,
  });

  @override
  State<AdminAlumnoHistorialPage> createState() =>
      _AdminAlumnoHistorialPageState();
}

class _AdminAlumnoHistorialPageState extends State<AdminAlumnoHistorialPage> {
  late final Stream<List<Booking>> _bookings;
  Stream<MembresiaAlumno?>? _membresia;

  @override
  void initState() {
    super.initState();
    _bookings = _bookingsStream();
  }

  /// Query por userId + createdAt: usa el índice compuesto existente.
  /// El orden por fecha de clase se resuelve en cliente (volúmenes chicos).
  Stream<List<Booking>> _bookingsStream() {
    final firestore = widget.firestore ?? FirebaseFirestore.instance;
    return firestore
        .collection('bookings')
        .where('userId', isEqualTo: widget.userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => ordenarReservasHistorial(
            snapshot.docs.map((doc) => Booking.fromFirestore(doc)),
          ),
        );
  }

  Stream<MembresiaAlumno?> _membresiaStream() =>
      (widget.firestore ?? FirebaseFirestore.instance)
          .collection('users')
          .doc(widget.userId)
          .snapshots()
          .map((doc) {
            final data = doc.data();
            if (data == null) return null;
            return MembresiaAlumno(
              estado: data['membershipStatus'] ?? 'none',
              plan: data['planName'],
              vence: (data['expirationDate'] as Timestamp?)?.toDate(),
            );
          });

  Future<void> _registrarPago(MembresiaAlumno membresia) async {
    final pagos = context.read<PaymentViewModel>();
    final planes = context.read<PlanViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    // Un id por hoja: si el envío se repite, el servidor lo reconoce.
    final requestId = pagos.nuevoId();
    final planesActivos = planes.getActivePlans();

    final listo = await showDashSheet<bool>(
      context,
      builder: (_) => AdminRegistrarPagoSheet(
        alumno: widget.userName,
        membresia: membresia,
        planes: planesActivos,
        precioMatricula: planes.getRegistrationPrice,
        onRegistrar: (pago) => pagos.registerPayment(
          requestId: requestId,
          userId: widget.userId,
          planId: pago.plan.id!,
          method: pago.medio,
          conMatricula: pago.conMatricula,
        ),
      ),
    );
    if (listo == true) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Pago de ${widget.userName} registrado'),
          backgroundColor: DashColors.green,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Null solo en pruebas que no montan la sesión.
    final auth = context.watch<AuthViewModel?>();
    if (auth?.canManagePayments ?? false) _membresia ??= _membresiaStream();

    return Scaffold(
      backgroundColor: DashColors.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AdminHistorialHeader(
                  title: widget.userName,
                  subtitle: widget.userEmail,
                ),
                Expanded(child: _buildBody()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    return StreamBuilder<List<Booking>>(
      stream: _bookings,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('Error al cargar historial: ${snapshot.error}');
          return const SingleChildScrollView(
            child: AdminHistorialMessage(
              icon: Icons.error_outline_rounded,
              title: 'No se pudo cargar',
              message:
                  'Error al cargar historial. Revisa tu conexión e inténtalo '
                  'de nuevo en unos minutos.',
            ),
          );
        }

        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: DashColors.orange),
          );
        }

        return StreamBuilder<MembresiaAlumno?>(
          stream: _membresia,
          builder: (context, m) {
            final membresia = m.data;
            return AdminHistorialContent(
              bookings: snapshot.data!,
              encabezado: membresia == null
                  ? null
                  : AdminMembresiaCard(
                      membresia: membresia,
                      onRegistrarPago: () => _registrarPago(membresia),
                    ),
            );
          },
        );
      },
    );
  }
}
