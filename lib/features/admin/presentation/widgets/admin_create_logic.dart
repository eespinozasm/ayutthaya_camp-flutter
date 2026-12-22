import 'package:cloud_functions/cloud_functions.dart';

/// Lógica pura de "Crear administrador".

typedef AdminSchool = ({String id, String name});

/// Escuelas a partir de los documentos de la colección `schools`. El nombre es
/// `name`, luego `nombre` y, si faltan ambos, el id del documento.
List<AdminSchool> adminCreateSchoolsFrom(
  Iterable<MapEntry<String, Map<String, dynamic>>> docs,
) {
  return docs
      .map(
        (doc) => (
          id: doc.key,
          name: (doc.value['name'] ?? doc.value['nombre'] ?? doc.key)
              .toString(),
        ),
      )
      .toList();
}

/// Mensaje que se muestra al admin cuando falla la Cloud Function.
String adminCreateErrorMessage(FirebaseFunctionsException e) {
  return switch (e.code) {
    'already-exists' => 'Ya existe una cuenta con ese correo',
    'permission-denied' =>
      'Solo un administrador puede crear otros administradores',
    'invalid-argument' => e.message ?? 'Datos inválidos',
    _ => adminCreateGenericError,
  };
}

const adminCreateGenericError =
    'No se pudo crear el administrador. Intenta de nuevo.';
