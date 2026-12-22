import 'package:cloud_firestore/cloud_firestore.dart';

/// ¿La cuenta cuenta como alumno? Los de rol `student` y los admins que
/// también entrenan (`alsoStudent`, p. ej. los coaches).
bool esCuentaDeAlumno(Map<String, dynamic> user) =>
    (user['role'] ?? 'student') == 'student' || user['alsoStudent'] == true;

/// La misma regla como filtro de una consulta a `users`.
Filter filtroCuentasDeAlumno() => Filter.or(
  Filter('role', isEqualTo: 'student'),
  Filter('alsoStudent', isEqualTo: true),
);
