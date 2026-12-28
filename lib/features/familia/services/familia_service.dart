import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/config/app_constants.dart';
import '../../schedules/models/publico_clase.dart';
import '../models/hijo.dart';

/// Hijos a cargo de un apoderado: documentos de `users` con
/// `accountType: 'dependent'` y `guardianUid`. Los crea y edita el propio
/// apoderado desde su perfil.
class FamiliaService {
  final FirebaseFirestore _firestore;

  FamiliaService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Hijos del apoderado, ordenados por nombre. Sin índice compuesto: un
  /// solo `where`.
  Stream<List<Hijo>> watchHijos(String guardianUid) {
    return _firestore
        .collection('users')
        .where('guardianUid', isEqualTo: guardianUid)
        .snapshots()
        .map((snap) {
          final hijos = snap.docs
              .map((d) => Hijo.fromDoc(d.id, d.data()))
              .toList();
          hijos.sort(
            (a, b) => a.nombreCompleto.toLowerCase().compareTo(
              b.nombreCompleto.toLowerCase(),
            ),
          );
          return hijos;
        });
  }

  /// Crea el dependiente y devuelve su id (generado, nunca un uid de Auth).
  Future<String> crearHijo({
    required String guardianUid,
    required String? schoolId,
    required String nombre,
    required String apellido,
    required SexoAlumno sexo,
    required DateTime birthDate,
  }) async {
    final ref = _firestore.collection('users').doc();
    await ref.set({
      ..._camposDeNombre(nombre, apellido),
      'sex': sexo.key,
      'birthDate': Timestamp.fromDate(birthDate),
      'accountType': 'dependent',
      'guardianUid': guardianUid,
      'role': 'student',
      // Misma regla que un alumno adulto al registrarse: en la fase de
      // acceso libre nace activo para poder agendar.
      'membershipStatus': AppFlags.freeAccessPhase ? 'active' : 'none',
      if (schoolId != null) 'schoolId': schoolId,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> editarHijo(
    String id, {
    required String nombre,
    required String apellido,
    required SexoAlumno sexo,
    required DateTime birthDate,
  }) {
    return _firestore.collection('users').doc(id).update({
      ..._camposDeNombre(nombre, apellido),
      'sex': sexo.key,
      'birthDate': Timestamp.fromDate(birthDate),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Map<String, dynamic> _camposDeNombre(String nombre, String apellido) {
    final n = nombre.trim();
    final a = apellido.trim();
    final completo = a.isEmpty ? n : '$n $a';
    return {
      'name': completo,
      'nombre': n,
      'apellido': a,
      // El buscador del panel no lo usa, pero se mantiene por consistencia
      // con los demás documentos de users (ahí es el correo).
      'searchKey': completo.toLowerCase(),
    };
  }
}
