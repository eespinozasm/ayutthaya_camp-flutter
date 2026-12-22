import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../../core/ui/dash_style.dart';
import '../../../bookings/models/booking.dart';
import '../widgets/admin_historial_logic.dart';
import '../widgets/admin_historial_widgets.dart';

/// Historial de clases de un alumno (vista admin).
///
/// Muestra todas sus reservas (pasadas y futuras) agrupadas por mes con su
/// estado, más un resumen: rango actual del ranking, asistidas, no asistidas
/// y pendientes.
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

  @override
  Widget build(BuildContext context) {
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

        return AdminHistorialContent(bookings: snapshot.data!);
      },
    );
  }
}
