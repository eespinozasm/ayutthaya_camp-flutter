import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/booking.dart';
import 'qr_checkin_rules.dart';
import '../../schedules/models/publico_clase.dart';
import '../../schedules/models/schedule_override.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/config/app_constants.dart';
import '../../../core/services/attendance_window.dart';
import '../../../core/services/chilean_holidays.dart';

class BookingService {
  final FirebaseFirestore _firestore;

  /// [firestore] inyectable para tests (default: instancia real).
  BookingService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Generar clave única para tracking de capacidad (formato: YYYY-MM-DD)
  String _getDateKey(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  /// Crear una reserva con transacción atómica para evitar race conditions
  Future<String> createBooking(Booking booking) async {
    try {
      // Verificar que no sea una hora pasada
      final now = DateTime.now();
      final isToday =
          booking.classDate.year == now.year &&
          booking.classDate.month == now.month &&
          booking.classDate.day == now.day;

      if (isToday) {
        // Parsear la hora de la clase (formato "HH:mm" como "07:00")
        final timeParts = booking.scheduleTime.split(':');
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

        // Si la clase ya pasó, no permitir la reserva
        if (classDateTime.isBefore(now)) {
          throw Exception('No puedes agendar una clase que ya comenzó');
        }
      }

      // Verificar límite de clases del plan del usuario
      await _checkClassLimit(booking.userId, booking.classDate);

      // Verificar que la clase sea para este alumno (mujeres / niños)
      await _checkPublico(booking);

      // Verificar que no haya duplicados (mismo usuario, mismo horario, misma fecha)
      final existingBookings = await _firestore
          .collection('bookings')
          .where('userId', isEqualTo: booking.userId)
          .where('scheduleId', isEqualTo: booking.scheduleId)
          .where('status', isEqualTo: BookingStatus.confirmed.name)
          .get();

      // Verificar manualmente si hay una reserva para la misma fecha (solo día, mes, año)
      for (var doc in existingBookings.docs) {
        final data = doc.data();
        final existingDate = (data['classDate'] as Timestamp).toDate();

        if (existingDate.year == booking.classDate.year &&
            existingDate.month == booking.classDate.month &&
            existingDate.day == booking.classDate.day) {
          throw Exception(
            'Ya tienes una reserva para esta clase en esta fecha',
          );
        }
      }

      // 🔒 TRANSACCIÓN ATÓMICA: Verificar capacidad y crear booking
      String? bookingId;

      await _firestore.runTransaction((transaction) async {
        // Obtener referencia al schedule para capacidad máxima
        final scheduleRef = _firestore
            .collection('class_schedules')
            .doc(booking.scheduleId);
        final scheduleSnapshot = await transaction.get(scheduleRef);

        if (!scheduleSnapshot.exists) {
          throw Exception('Horario de clase no encontrado');
        }

        // Horario deshabilitado puntualmente para esa fecha (ej: evento):
        // se bloquean solo las reservas nuevas. Validado dentro de la
        // transacción para cubrir también apps con UI desactualizada.
        final overrideRef = _firestore
            .collection('schedule_overrides')
            .doc(
              ScheduleOverride.docIdFor(booking.scheduleId, booking.classDate),
            );
        final overrideSnapshot = await transaction.get(overrideRef);
        if (overrideSnapshot.exists &&
            (overrideSnapshot.data()?['disabled'] ?? false) == true) {
          throw Exception(
            'Esta clase no está disponible para esta fecha (horario suspendido)',
          );
        }

        final maxCapacity = scheduleSnapshot.data()?['capacity'] ?? 30;

        // Crear clave única para el contador de capacidad (formato: scheduleId_YYYY-MM-DD)
        final dateKey = _getDateKey(booking.classDate);
        final capacityRef = _firestore
            .collection('class_schedules')
            .doc(booking.scheduleId)
            .collection('capacity_tracking')
            .doc(dateKey);

        // Obtener contador actual
        final capacitySnapshot = await transaction.get(capacityRef);

        int currentBookings = 0;
        if (capacitySnapshot.exists) {
          currentBookings = capacitySnapshot.data()?['currentBookings'] ?? 0;
        }

        // Verificar si hay espacio disponible
        if (currentBookings >= maxCapacity) {
          throw Exception(
            'Esta clase está llena ($currentBookings/$maxCapacity)',
          );
        }

        // Crear la reserva
        final bookingRef = _firestore.collection('bookings').doc();
        transaction.set(bookingRef, booking.toMap());
        bookingId = bookingRef.id;

        // Incrementar contador de capacidad
        transaction.set(capacityRef, {
          'currentBookings': currentBookings + 1,
          'maxCapacity': maxCapacity,
          'lastUpdated': FieldValue.serverTimestamp(),
          'scheduleId': booking.scheduleId,
          'classDate': Timestamp.fromDate(booking.classDate),
        }, SetOptions(merge: true));

        debugPrint(
          '✅ Booking creado: $bookingId (${currentBookings + 1}/$maxCapacity)',
        );
      });

      if (bookingId == null) {
        throw Exception('Error: No se pudo crear la reserva');
      }

      final docRef = _firestore.collection('bookings').doc(bookingId);

      // Programar el recordatorio de la clase
      try {
        final notificationService = NotificationService();

        await notificationService.scheduleClassReminder(
          bookingId: docRef.id,
          userId: booking.userId,
          className: booking.scheduleType,
          classTime: booking.scheduleTime,
          classDate: booking.classDate,
        );

        // Los avisos al terminar la clase y el de los admins los generan las
        // Cloud Functions closeAttendance y notifyAdminsOnBookingCreated.
      } catch (e) {
        debugPrint('⚠️ Error programando el recordatorio: $e');
        // No lanzar error, la reserva ya se creó
      }

      return docRef.id;
    } catch (e) {
      throw Exception('Error al crear reserva: $e');
    }
  }

  /// Obtener capacidad disponible para una clase (usando contador optimizado)
  Future<int> _getAvailableCapacity(
    String scheduleId,
    DateTime classDate,
  ) async {
    // Obtener el horario para saber la capacidad máxima
    final scheduleDoc = await _firestore
        .collection('class_schedules')
        .doc(scheduleId)
        .get();
    if (!scheduleDoc.exists) {
      throw Exception('Horario no encontrado');
    }

    final maxCapacity = scheduleDoc.data()?['capacity'] ?? 30;

    // Obtener contador de capacidad
    final dateKey = _getDateKey(classDate);
    final capacityDoc = await _firestore
        .collection('class_schedules')
        .doc(scheduleId)
        .collection('capacity_tracking')
        .doc(dateKey)
        .get();

    int bookedCount = 0;
    if (capacityDoc.exists) {
      bookedCount = capacityDoc.data()?['currentBookings'] ?? 0;
    }

    return maxCapacity - bookedCount;
  }

  /// Obtener número de reservas confirmadas para una clase (usando contador optimizado)
  Future<int> getBookedCount(String scheduleId, DateTime classDate) async {
    final dateKey = _getDateKey(classDate);
    final capacityDoc = await _firestore
        .collection('class_schedules')
        .doc(scheduleId)
        .collection('capacity_tracking')
        .doc(dateKey)
        .get();

    if (capacityDoc.exists) {
      return capacityDoc.data()?['currentBookings'] ?? 0;
    }

    return 0;
  }

  /// Obtener reservas de un usuario
  Stream<List<Booking>> getUserBookings(String userId) {
    return _firestore
        .collection('bookings')
        .where('userId', isEqualTo: userId)
        .orderBy('classDate', descending: false)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => Booking.fromFirestore(doc))
              .toList();
        });
  }

  /// Obtener reservas futuras de un usuario
  Stream<List<Booking>> getUserUpcomingBookings(String userId) {
    final today = DateTime.now();
    final startOfToday = DateTime(today.year, today.month, today.day);

    return _firestore
        .collection('bookings')
        .where('userId', isEqualTo: userId)
        .where(
          'classDate',
          isGreaterThanOrEqualTo: Timestamp.fromDate(startOfToday),
        )
        .where('status', isEqualTo: BookingStatus.confirmed.name)
        .orderBy('classDate', descending: false)
        .orderBy('scheduleTime', descending: false)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => Booking.fromFirestore(doc))
              .toList();
        });
  }

  /// Obtener reservas de una clase específica (para admin)
  Stream<List<Booking>> getClassBookings(
    String scheduleId,
    DateTime classDate,
  ) {
    return _firestore
        .collection('bookings')
        .where('scheduleId', isEqualTo: scheduleId)
        .where('classDate', isEqualTo: Timestamp.fromDate(classDate))
        .orderBy('userName', descending: false)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => Booking.fromFirestore(doc))
              .toList();
        });
  }

  /// Obtener todas las reservas de un día (para admin)
  Stream<List<Booking>> getBookingsByDate(DateTime date) {
    final startOfDay = DateTime(date.year, date.month, date.day);
    final endOfDay = DateTime(date.year, date.month, date.day, 23, 59, 59);

    return _firestore
        .collection('bookings')
        .where(
          'classDate',
          isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay),
        )
        .where('classDate', isLessThanOrEqualTo: Timestamp.fromDate(endOfDay))
        .orderBy('classDate', descending: false)
        .orderBy('scheduleTime', descending: false)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs
              .map((doc) => Booking.fromFirestore(doc))
              .toList();
        });
  }

  /// Cancelar una reserva (usuario) con decremento atómico del contador
  Future<void> cancelBooking(String bookingId, String reason) async {
    try {
      // 🔒 TRANSACCIÓN ATÓMICA: Cancelar booking y decrementar contador.
      // Firestore exige TODAS las lecturas antes de cualquier escritura.
      await _firestore.runTransaction((transaction) async {
        // Lectura 1: el booking (para saber scheduleId y classDate)
        final bookingRef = _firestore.collection('bookings').doc(bookingId);
        final bookingSnapshot = await transaction.get(bookingRef);

        if (!bookingSnapshot.exists) {
          throw Exception('Reserva no encontrada');
        }

        final bookingData = bookingSnapshot.data()!;
        final scheduleId = bookingData['scheduleId'] as String;
        final classDate = (bookingData['classDate'] as Timestamp).toDate();
        final currentStatus = bookingData['status'] as String;

        // Solo decrementar si el estado actual es 'confirmed'
        if (currentStatus != BookingStatus.confirmed.name) {
          throw Exception('Solo se pueden cancelar reservas confirmadas');
        }

        // Lectura 2: el contador de capacidad
        final dateKey = _getDateKey(classDate);
        final capacityRef = _firestore
            .collection('class_schedules')
            .doc(scheduleId)
            .collection('capacity_tracking')
            .doc(dateKey);
        final capacitySnapshot = await transaction.get(capacityRef);

        // Escritura 1: actualizar el booking a cancelado
        transaction.update(bookingRef, {
          'status': BookingStatus.cancelled.name,
          'cancelledAt': FieldValue.serverTimestamp(),
          'cancellationReason': reason,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        // Escritura 2: decrementar contador de capacidad
        if (capacitySnapshot.exists) {
          final currentBookings =
              capacitySnapshot.data()?['currentBookings'] ?? 0;

          // Evitar números negativos
          final newCount = currentBookings > 0 ? currentBookings - 1 : 0;

          transaction.update(capacityRef, {
            'currentBookings': newCount,
            'lastUpdated': FieldValue.serverTimestamp(),
          });

          debugPrint('✅ Booking cancelado: $bookingId (Capacidad: $newCount)');
        }
      });

      // Cancelar recordatorios programados (fuera de la transacción)
      try {
        await NotificationService().cancelClassReminders(bookingId);
        debugPrint('✅ Recordatorios cancelados para booking: $bookingId');
      } catch (e) {
        debugPrint('⚠️ Error cancelando recordatorios: $e');
        // No lanzar error, la cancelación ya se hizo
      }
    } catch (e) {
      throw Exception('Error al cancelar reserva: $e');
    }
  }

  /// Marcar asistencia (admin)
  Future<void> markAttendance(String bookingId, String adminId) async {
    try {
      await _firestore.collection('bookings').doc(bookingId).update({
        'status': BookingStatus.attended.name,
        'attendedAt': FieldValue.serverTimestamp(),
        'attendedBy': adminId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Error al marcar asistencia: $e');
    }
  }

  /// Marcar no asistencia (admin)
  Future<void> markNoShow(String bookingId, String adminId) async {
    try {
      await _firestore.collection('bookings').doc(bookingId).update({
        'status': BookingStatus.noShow.name,
        'attendedBy': adminId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Error al marcar no asistencia: $e');
    }
  }

  /// Confirmar asistencia (usuario): queda asistida de inmediato.
  Future<void> confirmAttendance(String bookingId) async {
    try {
      final ref = _firestore.collection('bookings').doc(bookingId);
      await _firestore.runTransaction((transaction) async {
        final data = (await transaction.get(ref)).data();
        final status = data?['status'];
        if (status == BookingStatus.attended.name) return;
        // El admin pudo marcarla como no asistida mientras tanto: manda él.
        if (status != BookingStatus.confirmed.name) {
          throw Exception('Esta reserva ya no se puede confirmar');
        }
        transaction.update(ref, _camposAsistencia(AttendedVia.app));
      });
    } catch (e) {
      throw Exception('Error al confirmar asistencia: $e');
    }
  }

  /// Campos que escribe el propio alumno al registrar su asistencia.
  Map<String, dynamic> _camposAsistencia(String via) => {
    'status': BookingStatus.attended.name,
    'attendedAt': FieldValue.serverTimestamp(),
    'attendedVia': via,
    'userConfirmedAttendance': true,
    'attendanceConfirmedAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  };

  /// Verificar si un usuario ya tiene reserva para una clase
  Future<bool> hasBookingForClass(
    String userId,
    String scheduleId,
    DateTime classDate,
  ) async {
    // Buscar todas las reservas del usuario para ese scheduleId
    final bookings = await _firestore
        .collection('bookings')
        .where('userId', isEqualTo: userId)
        .where('scheduleId', isEqualTo: scheduleId)
        .where('status', isEqualTo: BookingStatus.confirmed.name)
        .get();

    // Verificar manualmente si hay una reserva para la misma fecha (solo día, mes, año)
    for (var doc in bookings.docs) {
      final data = doc.data();
      final existingDate = (data['classDate'] as Timestamp).toDate();

      if (existingDate.year == classDate.year &&
          existingDate.month == classDate.month &&
          existingDate.day == classDate.day) {
        return true;
      }
    }

    return false;
  }

  /// Obtener estadísticas de asistencia de un usuario
  Future<Map<String, int>> getUserAttendanceStats(String userId) async {
    final bookings = await _firestore
        .collection('bookings')
        .where('userId', isEqualTo: userId)
        .get();

    int total = 0;
    int attended = 0;
    int noShow = 0;
    int cancelled = 0;

    for (var doc in bookings.docs) {
      final booking = Booking.fromFirestore(doc);
      total++;

      switch (booking.status) {
        case BookingStatus.attended:
          attended++;
          break;
        case BookingStatus.noShow:
        case BookingStatus.rejected:
          noShow++;
          break;
        case BookingStatus.cancelled:
          cancelled++;
          break;
        default:
          break;
      }
    }

    return {
      'total': total,
      'attended': attended,
      'noShow': noShow,
      'cancelled': cancelled,
      'confirmed': total - attended - noShow - cancelled,
    };
  }

  /// Lanza si el público de la clase excluye al alumno (p. ej. Muay Ying y
  /// un hombre, o una clase de adultos y un hijo). La lista de Agendar ya la
  /// muestra bloqueada; esto cubre a las versiones viejas de la app y
  /// cualquier otro camino. Siempre lee el perfil: un hijo tampoco puede
  /// reservar las clases "para todos".
  Future<void> _checkPublico(Booking booking) async {
    final horario = await _firestore
        .collection('class_schedules')
        .doc(booking.scheduleId)
        .get();
    final publico = PublicoClase.fromKey(
      horario.data()?['audience'] as String?,
    );
    final usuario = await _firestore
        .collection('users')
        .doc(booking.userId)
        .get();
    final motivo = motivoBloqueo(perfilDeUsuario(usuario.data()), publico);
    if (motivo != null) {
      throw Exception('No puedes agendar esta clase: ${motivo.toLowerCase()}');
    }
  }

  Future<void> _checkClassLimit(String userId, DateTime classDate) async {
    try {
      // Obtener información del usuario
      final userDoc = await _firestore.collection('users').doc(userId).get();

      if (!userDoc.exists) {
        throw Exception('Usuario no encontrado');
      }

      final userData = userDoc.data()!;
      final classesPerMonth = userData['classesPerMonth'];

      // Si classesPerMonth es null, es plan ilimitado
      if (classesPerMonth == null) {
        return; // Plan ilimitado, no hay límite
      }

      // Contar clases agendadas en el mes actual
      final bookedThisMonth = await getUserBookedClassesThisMonth(
        userId,
        classDate,
      );

      debugPrint('🔍 Verificando límite de clases:');
      debugPrint('   - Plan permite: $classesPerMonth clases/mes');
      debugPrint('   - Usuario ha agendado: $bookedThisMonth clases este mes');

      // Verificar si superó el límite
      if (bookedThisMonth >= classesPerMonth) {
        throw Exception(
          'Has alcanzado el límite de $classesPerMonth clases de tu plan. '
          'Ya has agendado $bookedThisMonth clases este mes.',
        );
      }
    } catch (e) {
      // Re-lanzar excepciones conocidas
      if (e.toString().contains('límite')) {
        rethrow;
      }
      // Otras excepciones
      throw Exception('Error al verificar límite de clases: $e');
    }
  }

  /// Contar cuántas clases ha agendado el usuario en el mes de la fecha dada
  Future<int> getUserBookedClassesThisMonth(
    String userId,
    DateTime referenceDate,
  ) async {
    try {
      // Obtener primer y último día del mes
      final firstDayOfMonth = DateTime(
        referenceDate.year,
        referenceDate.month,
        1,
      );
      final lastDayOfMonth = DateTime(
        referenceDate.year,
        referenceDate.month + 1,
        0,
        23,
        59,
        59,
      );

      debugPrint('📅 Contando clases del mes:');
      debugPrint('   - Desde: $firstDayOfMonth');
      debugPrint('   - Hasta: $lastDayOfMonth');

      // Buscar todas las reservas confirmadas del usuario en ese mes
      final bookings = await _firestore
          .collection('bookings')
          .where('userId', isEqualTo: userId)
          .where(
            'classDate',
            isGreaterThanOrEqualTo: Timestamp.fromDate(firstDayOfMonth),
          )
          .where(
            'classDate',
            isLessThanOrEqualTo: Timestamp.fromDate(lastDayOfMonth),
          )
          .where('status', isEqualTo: BookingStatus.confirmed.name)
          .get();

      debugPrint('   - Total clases agendadas: ${bookings.docs.length}');

      return bookings.docs.length;
    } catch (e) {
      debugPrint('❌ Error al contar clases del mes: $e');
      throw Exception('Error al contar clases del mes: $e');
    }
  }

  /// Procesar check-in por código QR genérico del gimnasio.
  ///
  /// Registra la asistencia de la clase cuya ventana esté abierta (ver
  /// [AttendanceWindow]: desde 15 min antes y hasta 20 min después de que
  /// termina), con o sin reserva previa. Si la clase reservada ya cerró queda
  /// como no asistida y se le indica que hable con el Kru.
  Future<Map<String, dynamic>> processQRCheckIn({
    required String userId,
    required String userName,
    required String userEmail,
    @visibleForTesting DateTime? ahora,
  }) async {
    try {
      // ✅ FIX #1 y #2: Validar membresía activa y límite de clases
      // Fase 1 (acceso libre): se omite la validación de membresía.
      if (!AppFlags.freeAccessPhase &&
          MembershipConstants.requireActiveMembershipForQR) {
        // Obtener datos del usuario
        final userDoc = await _firestore.collection('users').doc(userId).get();

        if (!userDoc.exists) {
          return {
            'success': false,
            'message': 'Usuario no encontrado',
            'action': 'user_not_found',
          };
        }

        final userData = userDoc.data()!;
        final membershipStatus = userData['membershipStatus'] ?? 'none';

        // Validar estado de membresía
        if (membershipStatus != 'active') {
          return {
            'success': false,
            'message': _getMembershipBlockMessage(membershipStatus),
            'action': 'membership_required',
            'membershipStatus': membershipStatus,
          };
        }

        // Validar límite de clases del plan
        if (MembershipConstants.enforcePlanLimits) {
          final plan = userData['plan'];
          if (plan != null && plan['classesPerMonth'] != null) {
            final classesThisMonth = await _getAttendedClassesThisMonth(userId);
            final limit = plan['classesPerMonth'] as int;

            if (classesThisMonth >= limit) {
              return {
                'success': false,
                'message':
                    'Has alcanzado tu límite de $limit clases este mes.\n\n'
                    'Actualiza tu plan para continuar entrenando.',
                'action': 'limit_reached',
                'classesUsed': classesThisMonth,
                'classesLimit': limit,
              };
            }

            debugPrint('✅ Clases usadas este mes: $classesThisMonth/$limit');
          }
        }
      }

      final now = ahora ?? DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      // Solo las clases que este alumno puede tomar (mujeres / niños).
      final perfilDoc = await _firestore.collection('users').doc(userId).get();
      final perfil = perfilDeUsuario(perfilDoc.data());
      final clases = [
        for (final c in await _clasesDeHoy(now, today))
          if (puedeAgendar(perfil, c.publico)) c,
      ];
      if (clases.isEmpty) {
        throw Exception('No hay clases programadas para hoy');
      }

      final reservasSnapshot = await _firestore
          .collection('bookings')
          .where('userId', isEqualTo: userId)
          .where('classDate', isEqualTo: Timestamp.fromDate(today))
          .get();
      final reservas = reservaPorHorario(
        reservasSnapshot.docs.map(Booking.fromFirestore),
      );

      final clase = claseParaEscaneo(clases, reservas, now);
      if (clase == null) {
        return _escaneoFueraDeVentana(clases, reservas, now);
      }

      Map<String, dynamic> respuesta(String action, String message) => {
        'success': true,
        'message': message,
        'action': action,
        'classTime': clase.time,
        'classType': clase.type,
      };

      final reserva = reservas[clase.id];
      if (reserva?.status == BookingStatus.attended) {
        return respuesta(
          'already_attended',
          'Ya tienes registrada tu asistencia a ${clase.type} de las ${clase.time}',
        );
      }
      if (reserva?.status == BookingStatus.noShow &&
          reserva?.attendedBy != null) {
        return respuesta(
          'already_no_show',
          'El Kru marcó esta clase como no asistida. Si es un error, háblalo con él.',
        );
      }

      if (reserva != null) {
        await _firestore
            .collection('bookings')
            .doc(reserva.id)
            .update(_camposAsistencia(AttendedVia.qr));
        return respuesta(
          'marked_attended',
          'Asistencia registrada exitosamente',
        );
      }

      // Sin reserva previa: se crea ya asistida.
      if (await _getAvailableCapacity(clase.id, today) <= 0) {
        throw Exception(
          'La clase de ${clase.type} a las ${clase.time} está llena',
        );
      }
      await _firestore
          .collection('bookings')
          .add(
            Booking(
              userId: userId,
              userName: userName,
              userEmail: userEmail,
              scheduleId: clase.id,
              scheduleTime: clase.time,
              scheduleType: clase.type,
              instructor: clase.instructor,
              classDate: today,
              status: BookingStatus.attended,
              createdAt: now,
              userConfirmedAttendance: true,
              attendanceConfirmedAt: now,
              attendedAt: now,
              attendedVia: AttendedVia.qr,
            ).toMap(),
          );
      return respuesta(
        'created_and_attended',
        'Asistencia registrada exitosamente',
      );
    } catch (e) {
      debugPrint('❌ Error en QR check-in: $e');
      return {
        'success': false,
        'message': e.toString().replaceAll('Exception: ', ''),
        'action': 'error',
      };
    }
  }

  /// Clases que se dictan hoy, sin las suspendidas. Los feriados de lunes a
  /// viernes usan el horario del sábado.
  Future<List<ClaseDeHoy>> _clasesDeHoy(DateTime now, DateTime today) async {
    final diaSemana = ChileanHolidays.effectiveDayOfWeek(now);
    final horarios = await _firestore
        .collection('class_schedules')
        .where('active', isEqualTo: true)
        .get();
    final deHoy = horarios.docs
        .where(
          (d) =>
              List<int>.from(d.data()['daysOfWeek'] ?? []).contains(diaSemana),
        )
        .toList();

    final overrides = await _firestore
        .collection('schedule_overrides')
        .where('dateKey', isEqualTo: ScheduleOverride.dateKeyFor(today))
        .where('disabled', isEqualTo: true)
        .get();
    final suspendidos = {
      for (final d in overrides.docs) d.data()['scheduleId'] as String? ?? '',
    };

    final horas = [for (final d in deHoy) d.data()['time'] as String];
    return [
      for (final d in deHoy)
        if (!suspendidos.contains(d.id))
          _claseDeHoy(d.id, d.data(), today, horas),
    ];
  }

  ClaseDeHoy _claseDeHoy(
    String id,
    Map<String, dynamic> data,
    DateTime today,
    List<String> horas,
  ) {
    final time = data['time'] as String;
    final partes = time.split(':');
    return ClaseDeHoy(
      id: id,
      time: time,
      type: data['type'] as String,
      instructor: data['instructor'] as String,
      inicio: DateTime(
        today.year,
        today.month,
        today.day,
        int.parse(partes[0]),
        int.parse(partes[1]),
      ),
      esPrimeraDelDia: AttendanceWindow.esPrimeraClaseDelDia(time, horas),
      publico: PublicoClase.fromKey(data['audience'] as String?),
    );
  }

  /// Respuesta cuando no hay ninguna clase abierta para registrar.
  Future<Map<String, dynamic>> _escaneoFueraDeVentana(
    List<ClaseDeHoy> clases,
    Map<String, Booking> reservas,
    DateTime now,
  ) async {
    final clase = claseCerradaConReserva(clases, reservas, now);
    if (clase == null) {
      return {
        'success': false,
        'message':
            'No hay ninguna clase abierta para registrar tu asistencia. Puedes '
            'escanear desde 15 minutos antes y hasta 20 minutos después de que '
            'termine.',
        'action': 'no_active_class',
      };
    }

    final reserva = reservas[clase.id]!;
    final datos = {
      'success': true,
      'classTime': clase.time,
      'classType': clase.type,
    };
    if (reserva.status == BookingStatus.attended) {
      return {
        ...datos,
        'action': 'already_attended',
        'message':
            'Tu asistencia a ${clase.type} de las ${clase.time} ya estaba registrada',
      };
    }
    if (reserva.status == BookingStatus.confirmed) {
      await _firestore.collection('bookings').doc(reserva.id).update({
        'status': BookingStatus.noShow.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    return {
      ...datos,
      'action': reserva.status == BookingStatus.confirmed
          ? 'marked_no_show'
          : 'already_no_show',
      'message':
          'El plazo para confirmar ${clase.type} de las ${clase.time} ya cerró. '
          'Si fuiste, pídele al Kru que la corrija.',
    };
  }

  /// Obtiene el mensaje de bloqueo según el estado de membresía
  String _getMembershipBlockMessage(String status) {
    switch (status) {
      case 'none':
        return AppMessages.membershipNone;
      case 'pending':
        return AppMessages.membershipPending;
      case 'inactive':
        return AppMessages.membershipInactive;
      default:
        return AppMessages.membershipUnknown;
    }
  }

  /// Cuenta las clases a las que el usuario asistió este mes
  Future<int> _getAttendedClassesThisMonth(String userId) async {
    try {
      final now = DateTime.now();
      final startOfMonth = DateTime(now.year, now.month, 1);
      final endOfMonth = DateTime(now.year, now.month + 1, 0, 23, 59, 59);

      final snapshot = await _firestore
          .collection('bookings')
          .where('userId', isEqualTo: userId)
          .where('status', isEqualTo: BookingStatus.attended.name)
          .where(
            'classDate',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth),
          )
          .where(
            'classDate',
            isLessThanOrEqualTo: Timestamp.fromDate(endOfMonth),
          )
          .get();

      return snapshot.docs.length;
    } catch (e) {
      debugPrint('❌ Error contando clases del mes: $e');
      return 0;
    }
  }
}
