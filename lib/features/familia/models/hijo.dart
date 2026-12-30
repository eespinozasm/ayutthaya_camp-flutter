import 'package:cloud_firestore/cloud_firestore.dart';

import '../../schedules/models/publico_clase.dart';

/// Perfil dependiente: un documento de `users` sin cuenta de Auth, colgado
/// del apoderado por `guardianUid`.
class Hijo {
  final String id;
  final String nombre;
  final String apellido;
  final SexoAlumno? sexo;
  final DateTime? birthDate;
  final String membershipStatus;
  final String? planName;
  final DateTime? expirationDate;
  final String? photoUrl;
  final Map<String, dynamic> data;

  const Hijo({
    required this.id,
    required this.nombre,
    this.apellido = '',
    this.sexo,
    this.birthDate,
    this.membershipStatus = 'none',
    this.planName,
    this.expirationDate,
    this.photoUrl,
    this.data = const {},
  });

  factory Hijo.fromDoc(String id, Map<String, dynamic> data) {
    final birth = data['birthDate'];
    final vence = data['expirationDate'];
    final nombre = '${data['nombre'] ?? data['name'] ?? ''}'.trim();
    return Hijo(
      id: id,
      nombre: nombre,
      apellido: '${data['apellido'] ?? ''}'.trim(),
      sexo: SexoAlumno.fromKey(data['sex'] as String?),
      birthDate: birth is Timestamp ? birth.toDate() : null,
      membershipStatus: '${data['membershipStatus'] ?? 'none'}',
      planName: data['planName'] as String?,
      expirationDate: vence is Timestamp ? vence.toDate() : null,
      photoUrl: data['photoUrl'] as String?,
      data: data,
    );
  }

  String get nombreCompleto =>
      apellido.isEmpty ? nombre : '$nombre $apellido'.trim();

  /// Primera letra del nombre y del apellido (o las dos del nombre).
  String get iniciales {
    final partes = nombreCompleto
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (partes.isEmpty) return '';
    if (partes.length == 1) {
      return partes.first.substring(0, 1).toUpperCase();
    }
    return (partes[0].substring(0, 1) + partes[1].substring(0, 1))
        .toUpperCase();
  }

  /// Edad cumplida en [hoy]; null si no hay fecha de nacimiento.
  int? edadEn(DateTime hoy) {
    final nacimiento = birthDate;
    if (nacimiento == null) return null;
    return edadCumplida(nacimiento, hoy);
  }

  bool get membresiaActiva => membershipStatus == 'active';

  PerfilAgendable get perfilAgendable =>
      PerfilAgendable(sexo: sexo, esNino: true);
}

/// Años cumplidos entre [nacimiento] y [hoy].
int edadCumplida(DateTime nacimiento, DateTime hoy) {
  var edad = hoy.year - nacimiento.year;
  final cumplio =
      hoy.month > nacimiento.month ||
      (hoy.month == nacimiento.month && hoy.day >= nacimiento.day);
  if (!cumplio) edad--;
  return edad;
}

/// Mensaje de error del formulario de hijo/a, o null si los datos sirven.
String? validarDatosHijo({
  required String nombre,
  required DateTime? nacimiento,
  required SexoAlumno? sexo,
  required DateTime hoy,
}) {
  if (nombre.trim().isEmpty) return 'Escribe el nombre';
  if (nacimiento == null) return 'Elige la fecha de nacimiento';
  if (edadCumplida(nacimiento, hoy) >= 18) {
    return 'Un hijo/a debe ser menor de 18 años';
  }
  if (sexo == null) return 'Elige su peleador';
  return null;
}
