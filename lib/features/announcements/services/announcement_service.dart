import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../core/services/fcm_tokens.dart';
import '../../../core/utils/student_accounts.dart';
import '../models/announcement.dart';

/// Publica anuncios y genera las push a todos los alumnos reutilizando la
/// colección `notifications` (enviada por la Cloud Function existente).
///
/// El fan-out se hace desde el cliente ADMIN, que sí puede leer `users`
/// según las reglas (a diferencia de los alumnos).
class AnnouncementService {
  final FirebaseFirestore _firestore;

  AnnouncementService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  static const _typeEmoji = {
    'general': '📢',
    'suspension': '🚫',
    'producto': '🛍️',
  };

  /// Crea el anuncio y una notificación push por cada alumno con token.
  /// Devuelve el id del anuncio creado.
  Future<String> publish(Announcement announcement) async {
    final doc = await _firestore
        .collection('announcements')
        .add(announcement.toMap());

    try {
      final students = await _firestore
          .collection('users')
          .where(filtroCuentasDeAlumno())
          .get();

      final emoji = _typeEmoji[announcement.type] ?? '📢';
      for (final student in students.docs) {
        // Los hijos no tienen dispositivos y su apoderado ya recibe el
        // anuncio por su propia cuenta: evita repetirlo por cada hijo.
        if (student.data()['accountType'] == 'dependent') continue;
        await createPushForUser(
          _firestore,
          userId: student.id,
          userData: student.data(),
          title: '$emoji ${announcement.title}',
          body: announcement.message,
          data: {'type': 'announcement', 'announcementId': doc.id},
        );
      }
    } catch (e) {
      // El anuncio ya quedó publicado en la app; solo falló el push.
      debugPrint('❌ Error generando push del anuncio: $e');
    }

    return doc.id;
  }

  /// Anuncios activos, más recientes primero (filtra en cliente para no
  /// requerir índice compuesto).
  Stream<List<Announcement>> streamActive({int limit = 20}) {
    return _firestore
        .collection('announcements')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => Announcement.fromMap(d.id, d.data()))
              .where((a) => a.active)
              .toList(),
        );
  }

  /// Historial completo (para el admin).
  Stream<List<Announcement>> streamAll({int limit = 50}) {
    return _firestore
        .collection('announcements')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => Announcement.fromMap(d.id, d.data()))
              .toList(),
        );
  }

  Future<void> deactivate(String id) {
    return _firestore.collection('announcements').doc(id).update({
      'active': false,
    });
  }
}
