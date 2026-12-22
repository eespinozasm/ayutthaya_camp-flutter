import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../bookings/models/booking.dart';
import '../../../schedules/models/class_schedule.dart';
import '../../../schedules/models/schedule_override.dart';
import '../../../schedules/services/schedule_override_service.dart';
import '../../../../core/services/chilean_holidays.dart';
import '../../../../core/utils/student_accounts.dart';
import '../../../class_photos/models/class_photo.dart';
import '../../../class_photos/services/class_photo_service.dart';
import '../widgets/admin_alumnos_logic.dart';

class AdminClasesViewModel extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final ScheduleOverrideService _overrideService = ScheduleOverrideService();
  final ClassPhotoService _photoService = ClassPhotoService();

  DateTime _selectedDate = DateTime.now();
  DateTime get selectedDate => _selectedDate;

  bool loading = false;
  String? errorMsg;

  // Visibilidad de clases del admin logueado: 'all' ve todas; 'own' solo
  // aquellas donde class_schedules.instructor coincide con su instructorName.
  // Se resuelve una vez antes de emitir schedules (ver getSchedules).
  late final Future<void> _visibilityLoaded = _loadClassVisibility();
  String _classVisibility = 'all';
  String? _instructorName;

  Future<void> _loadClassVisibility() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      final data = doc.data();
      _classVisibility = data?['classVisibility'] ?? 'all';
      _instructorName = data?['instructorName'];
    } catch (e) {
      // Ante cualquier error se conserva 'all' para no ocultar clases al dueño
      debugPrint('⚠️ No se pudo cargar classVisibility: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Cambiar fecha seleccionada
  // ---------------------------------------------------------------------------
  void selectDate(DateTime date) {
    _selectedDate = date;
    notifyListeners();
  }

  void changeDate(int days) {
    _selectedDate = _selectedDate.add(Duration(days: days));
    notifyListeners();
  }

  void goToToday() {
    _selectedDate = DateTime.now();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Stream: Obtener horarios de clases (schedules) para la fecha seleccionada
  // ---------------------------------------------------------------------------
  Stream<List<ClassSchedule>> getSchedules() async* {
    // La visibilidad debe estar resuelta antes del primer emit para que un
    // admin restringido nunca vea (ni por un instante) clases ajenas.
    await _visibilityLoaded;
    yield* _schedulesStream();
  }

  Stream<List<ClassSchedule>> _schedulesStream() {
    // Obtener el día de la semana de la fecha seleccionada
    // weekday: 1=Lunes, 2=Martes, 3=Miércoles, 4=Jueves, 5=Viernes, 6=Sábado, 7=Domingo
    // Feriados de lunes a viernes usan el horario del sábado
    final weekday = ChileanHolidays.effectiveDayOfWeek(_selectedDate);
    final dayNames = [
      '',
      'Lunes',
      'Martes',
      'Miércoles',
      'Jueves',
      'Viernes',
      'Sábado',
      'Domingo',
    ];
    final dayName = dayNames[weekday];

    debugPrint('📡 Obteniendo schedules...');
    debugPrint('   - Fecha seleccionada: $_selectedDate');
    debugPrint('   - Día de la semana: $dayName (posición: $weekday)');

    return _firestore
        .collection('class_schedules')
        .where('daysOfWeek', arrayContains: weekday)
        .orderBy('time', descending: false)
        .snapshots()
        .handleError((error) {
          debugPrint('❌ ERROR obteniendo schedules: $error');

          // Si hay error de índice, intentar sin filtro por día
          if (error.toString().contains('index')) {
            debugPrint('');
            debugPrint('🔴 ¡FALTA ÍNDICE DE FIRESTORE!');
            debugPrint('   Colección: class_schedules');
            debugPrint('   Campos: daysOfWeek (array-contains) + time (ASC)');
            debugPrint('');
            debugPrint(
              '⚠️ FALLBACK: Obteniendo TODOS los schedules y filtrando en cliente...',
            );

            // Como alternativa, retornar todos los schedules sin filtro
            return _firestore
                .collection('class_schedules')
                .orderBy('time', descending: false)
                .snapshots();
          }

          errorMsg = 'Error cargando horarios: $error';
          notifyListeners();
        })
        .map((snapshot) {
          debugPrint('');
          debugPrint('═══════════════════════════════════════════════════════');
          debugPrint('📊 SCHEDULES RECIBIDOS DE FIRESTORE');
          debugPrint('═══════════════════════════════════════════════════════');
          debugPrint('Total de documentos: ${snapshot.docs.length}');
          debugPrint('Filtrando por día: $dayName (posición: $weekday)');
          debugPrint('');

          final schedules = <ClassSchedule>[];
          for (var doc in snapshot.docs) {
            final data = doc.data();
            final daysOfWeek = data['daysOfWeek'] as List<dynamic>?;

            debugPrint('Schedule ID: ${doc.id}');
            debugPrint('  - time: ${data['time']}');
            debugPrint('  - daysOfWeek: $daysOfWeek');
            debugPrint('  - capacity: ${data['capacity']}');
            debugPrint('  - instructor: ${data['instructor']}');
            debugPrint('');

            // Filtrar por día en cliente si el query no lo hizo
            if (daysOfWeek != null && !daysOfWeek.contains(weekday)) {
              debugPrint(
                '  ⚠️ SKIP: Schedule no incluye el día $weekday ($dayName)',
              );
              debugPrint('');
              continue;
            }

            try {
              final schedule = ClassSchedule.fromFirestore(doc);
              schedules.add(schedule);
            } catch (e) {
              debugPrint('❌ Error parseando schedule ${doc.id}: $e');
            }
          }

          debugPrint('Schedules parseados exitosamente: ${schedules.length}');

          // Admin restringido: solo sus propias clases
          if (_classVisibility == 'own' && _instructorName != null) {
            schedules.retainWhere((s) => s.instructor == _instructorName);
            debugPrint(
              'Filtro por instructor "$_instructorName": ${schedules.length} clases',
            );
          }

          debugPrint('═══════════════════════════════════════════════════════');
          debugPrint('');

          return schedules;
        });
  }

  // ---------------------------------------------------------------------------
  // Stream: Obtener bookings de una clase específica en la fecha seleccionada
  // ---------------------------------------------------------------------------
  Stream<List<Booking>> getClassBookings(String scheduleId) {
    // Normalizar la fecha seleccionada (solo año, mes, día)
    final startOfDay = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
    );
    final endOfDay = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      23,
      59,
      59,
    );

    debugPrint('📡 Obteniendo bookings para:');
    debugPrint('   - scheduleId: $scheduleId');
    debugPrint('   - Fecha: $startOfDay');

    return _firestore
        .collection('bookings')
        .where('scheduleId', isEqualTo: scheduleId)
        .where(
          'classDate',
          isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay),
        )
        .where('classDate', isLessThanOrEqualTo: Timestamp.fromDate(endOfDay))
        .orderBy('classDate', descending: false)
        .orderBy('userName', descending: false)
        .snapshots()
        .handleError((error) {
          debugPrint(
            '❌ ERROR obteniendo bookings para schedule $scheduleId: $error',
          );
          if (error.toString().contains('index')) {
            debugPrint('');
            debugPrint('🔴 ¡FALTA ÍNDICE DE FIRESTORE!');
            debugPrint('   Colección: bookings');
            debugPrint(
              '   Campos: scheduleId (==) + classDate (>=, <=) + userName (ASC)',
            );
            debugPrint('');
          }
        })
        .map((snapshot) {
          debugPrint(
            '✅ Bookings para schedule $scheduleId: ${snapshot.docs.length}',
          );
          if (snapshot.docs.isNotEmpty) {
            debugPrint('   Alumnos:');
            for (var doc in snapshot.docs) {
              final data = doc.data();
              debugPrint('   - ${data['userName']} (${data['status']})');
            }
          }
          return snapshot.docs
              .map((doc) => Booking.fromFirestore(doc))
              .toList();
        });
  }

  // ---------------------------------------------------------------------------
  // Overrides: deshabilitar/rehabilitar un horario en la fecha seleccionada
  // ---------------------------------------------------------------------------

  /// IDs de horarios deshabilitados en la fecha seleccionada (tiempo real).
  Stream<Set<String>> getDisabledScheduleIds() {
    return _overrideService.disabledScheduleIdsForDate(_selectedDate);
  }

  /// Override vigente para un horario en la fecha seleccionada (o null).
  Future<ScheduleOverride?> getOverride(String scheduleId) {
    return _overrideService.getOverride(scheduleId, _selectedDate);
  }

  /// Deshabilitar un horario solo para la fecha seleccionada.
  /// Las reservas existentes no se tocan; solo se bloquean las nuevas.
  Future<void> disableScheduleForSelectedDate(
    String scheduleId, {
    String? reason,
  }) async {
    final adminId = _auth.currentUser?.uid ?? 'unknown';
    await _overrideService.disableSchedule(
      scheduleId: scheduleId,
      date: _selectedDate,
      adminId: adminId,
      reason: reason,
    );
  }

  /// Rehabilitar un horario para la fecha seleccionada.
  Future<void> enableScheduleForSelectedDate(String scheduleId) async {
    await _overrideService.enableSchedule(scheduleId, _selectedDate);
  }

  // ---------------------------------------------------------------------------
  // Marcar asistencia de un alumno
  // ---------------------------------------------------------------------------
  Future<void> markAttendance(String bookingId) async {
    try {
      debugPrint('🔄 Marcando asistencia: $bookingId');

      final adminId = _auth.currentUser?.uid ?? 'unknown';

      await _firestore.collection('bookings').doc(bookingId).update({
        'status': BookingStatus.attended.name,
        'attendedAt': FieldValue.serverTimestamp(),
        'attendedBy': adminId,
        'attendedVia': AttendedVia.admin,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      debugPrint('✅ Asistencia marcada exitosamente');
    } catch (e) {
      debugPrint('❌ Error marcando asistencia: $e');
      rethrow;
    }
  }

  // ---------------------------------------------------------------------------
  // Marcar NO asistencia de un alumno
  // ---------------------------------------------------------------------------
  Future<void> markNoShow(String bookingId) async {
    try {
      debugPrint('🔄 Marcando no asistencia: $bookingId');

      final adminId = _auth.currentUser?.uid ?? 'unknown';

      await _firestore.collection('bookings').doc(bookingId).update({
        'status': BookingStatus.noShow.name,
        'attendedBy': adminId,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      debugPrint('✅ No asistencia marcada exitosamente');
    } catch (e) {
      debugPrint('❌ Error marcando no asistencia: $e');
      rethrow;
    }
  }

  // ---------------------------------------------------------------------------
  // Agregar a la clase a un alumno registrado que fue sin reservar
  // ---------------------------------------------------------------------------

  /// Alumnos registrados, por nombre.
  Future<List<AlumnoItem>> getAlumnos() async {
    final snapshot = await _firestore
        .collection('users')
        .where(filtroCuentasDeAlumno())
        .get();
    return buildAlumnos(snapshot.docs.map((d) => MapEntry(d.id, d.data())))
      ..sort(
        (a, b) =>
            normalizeSearchText(a.name).compareTo(normalizeSearchText(b.name)),
      );
  }

  /// Crea la reserva ya asistida en la fecha seleccionada.
  Future<void> addAttendee(ClassSchedule schedule, AlumnoItem alumno) async {
    final adminId = _auth.currentUser?.uid ?? 'unknown';
    final now = DateTime.now();
    await _firestore
        .collection('bookings')
        .add(
          Booking(
            userId: alumno.id,
            userName: alumno.name,
            userEmail: alumno.rawEmail,
            scheduleId: schedule.id!,
            scheduleTime: schedule.time,
            scheduleType: schedule.type,
            instructor: schedule.instructor,
            classDate: DateTime(
              _selectedDate.year,
              _selectedDate.month,
              _selectedDate.day,
            ),
            status: BookingStatus.attended,
            createdAt: now,
            attendedAt: now,
            attendedBy: adminId,
            attendedVia: AttendedVia.admin,
            addedBy: adminId,
          ).toMap(),
        );
  }

  // ---------------------------------------------------------------------------
  // Foto de la clase
  // ---------------------------------------------------------------------------
  Stream<ClassPhoto?> getClassPhoto(String scheduleId, DateTime date) =>
      _photoService.watch(scheduleId, date);

  Future<void> uploadClassPhoto(
    ClassSchedule schedule,
    DateTime date,
    Uint8List bytes,
    String contentType,
  ) => _photoService.upload(
    schedule: schedule,
    date: date,
    bytes: bytes,
    contentType: contentType,
    admin: _auth.currentUser!,
  );

  Future<void> removeClassPhoto(ClassPhoto photo) =>
      _photoService.remove(photo);

  // ---------------------------------------------------------------------------
  // Confirmar como asistidos a todos los alumnos sin marcar. Los ya marcados
  // (attended, noShow) y las canceladas no se tocan.
  // ---------------------------------------------------------------------------
  Future<void> markAllAttended(List<Booking> bookings) async {
    try {
      debugPrint(
        '🔄 Confirmando todos como asistidos: ${bookings.length} bookings',
      );

      final adminId = _auth.currentUser?.uid ?? 'unknown';
      final batch = _firestore.batch();

      for (var booking in bookings) {
        // Solo reservas aún sin decisión de asistencia
        if (booking.status == BookingStatus.confirmed ||
            booking.status == BookingStatus.pendingApproval) {
          final docRef = _firestore.collection('bookings').doc(booking.id);
          batch.update(docRef, {
            'status': BookingStatus.attended.name,
            'attendedAt': FieldValue.serverTimestamp(),
            'attendedBy': adminId,
            'attendedVia': AttendedVia.admin,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }

      await batch.commit();
      debugPrint('✅ Todos confirmados como asistidos');
    } catch (e) {
      debugPrint('❌ Error confirmando todos: $e');
      rethrow;
    }
  }

  // ---------------------------------------------------------------------------
  // Obtener estado de la clase
  // ---------------------------------------------------------------------------
  String getClassStatus(String time) {
    final now = DateTime.now();
    final classTime = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      int.parse(time.split(':')[0]),
      int.parse(time.split(':')[1]),
    );

    // Si no es el día de hoy
    if (_selectedDate.year != now.year ||
        _selectedDate.month != now.month ||
        _selectedDate.day != now.day) {
      return _selectedDate.isBefore(now) ? 'completed' : 'scheduled';
    }

    // Si es hoy, verificar la hora
    if (now.isAfter(classTime.add(const Duration(hours: 1)))) {
      return 'completed';
    } else if (now.isAfter(classTime.subtract(const Duration(minutes: 15))) &&
        now.isBefore(classTime.add(const Duration(hours: 1)))) {
      return 'in_progress';
    } else {
      return 'scheduled';
    }
  }
}
