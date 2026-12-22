import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../bookings/models/booking.dart';
import 'notificaciones_logic.dart';

/// Datos de la campana. Las inscripciones se leen directo de `bookings`: la
/// colección `notifications` es solo la cola de envío de push y las reglas no
/// permiten leerla.
class NotificacionesService {
  final FirebaseFirestore _firestore;

  NotificacionesService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Últimas inscripciones a clases. El filtro por instructor se hace en
  /// cliente para no requerir un índice compuesto.
  Stream<List<Booking>> inscripciones({
    String? soloInstructor,
    int limit = 100,
  }) {
    return _firestore
        .collection('bookings')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => inscripcionesPara(
            snap.docs.map(leerReserva).whereType<Booking>(),
            soloInstructor: soloInstructor,
          ),
        );
  }

  /// Lee una reserva, o null si el documento está mal formado: uno malo no
  /// debe dejar la lista entera en error.
  static Booking? leerReserva(DocumentSnapshot doc) {
    try {
      return Booking.fromFirestore(doc);
    } catch (e) {
      debugPrint('⚠️ Reserva ${doc.id} ilegible: $e');
      return null;
    }
  }

  static String _prefsKey(String clave) => 'notificaciones_visto_$clave';

  /// Última vez que se abrió la campana en este dispositivo.
  static Future<DateTime?> leerVisto(String clave) async {
    final prefs = await SharedPreferences.getInstance();
    final ms = prefs.getInt(_prefsKey(clave));
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  static Future<void> guardarVisto(String clave, DateTime fecha) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefsKey(clave), fecha.millisecondsSinceEpoch);
  }
}
