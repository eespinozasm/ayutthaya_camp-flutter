import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/config/app_constants.dart';

/// Crea el perfil de una cuenta que no lo tiene y devuelve sus datos.
///
/// Va en una transacción porque esa lee del servidor: la caché puede decir que
/// no existe cuando sí, y crearlo encima borraría los datos del usuario. Si ya
/// existía, lo devuelve sin tocarlo. Siempre nace como alumno: los admins los
/// crea la Cloud Function createAdminUser.
Future<Map<String, dynamic>> crearPerfilSiFalta(
  FirebaseFirestore firestore, {
  required String uid,
  required String email,
  required String nombre,
}) {
  final perfil = firestore.collection('users').doc(uid);
  return firestore.runTransaction((tx) async {
    final actual = (await tx.get(perfil)).data();
    if (actual != null) return actual;

    final nuevo = <String, dynamic>{
      'email': email,
      'searchKey': email.toLowerCase(),
      'name': nombre,
      'role': 'student',
      'membershipStatus': AppFlags.freeAccessPhase ? 'active' : 'none',
    };
    tx.set(perfil, {
      ...nuevo,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return nuevo;
  });
}
