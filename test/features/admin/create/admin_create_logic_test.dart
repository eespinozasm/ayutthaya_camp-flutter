import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_create_logic.dart';

/// El constructor de [FirebaseFunctionsException] es protegido: se usa vía
/// subclase.
class _FnError extends FirebaseFunctionsException {
  _FnError(String code, String message) : super(code: code, message: message);
}

void main() {
  group('adminCreateSchoolsFrom', () {
    test('toma `name`, luego `nombre` y por último el id', () {
      final escuelas = adminCreateSchoolsFrom([
        const MapEntry('s1', {'name': 'Ayutthaya Camp · Santiago'}),
        const MapEntry('s2', {'nombre': 'Sede Providencia'}),
        const MapEntry('s3', <String, dynamic>{}),
      ]);

      expect(escuelas, [
        (id: 's1', name: 'Ayutthaya Camp · Santiago'),
        (id: 's2', name: 'Sede Providencia'),
        (id: 's3', name: 's3'),
      ]);
    });

    test('`name` tiene prioridad sobre `nombre`', () {
      final escuelas = adminCreateSchoolsFrom([
        const MapEntry('s1', {'name': 'A', 'nombre': 'B'}),
      ]);
      expect(escuelas.single.name, 'A');
    });

    test('sin documentos devuelve una lista vacía', () {
      expect(adminCreateSchoolsFrom(const []), isEmpty);
    });
  });

  group('adminCreateErrorMessage', () {
    test('mensajes por código', () {
      expect(
        adminCreateErrorMessage(_FnError('already-exists', 'x')),
        'Ya existe una cuenta con ese correo',
      );
      expect(
        adminCreateErrorMessage(_FnError('permission-denied', 'x')),
        'Solo un administrador puede crear otros administradores',
      );
    });

    test('invalid-argument muestra el mensaje del backend', () {
      expect(
        adminCreateErrorMessage(
          _FnError('invalid-argument', 'Nombre inválido'),
        ),
        'Nombre inválido',
      );
    });

    test('cualquier otro código usa el mensaje genérico', () {
      expect(
        adminCreateErrorMessage(_FnError('internal', 'boom')),
        'No se pudo crear el administrador. Intenta de nuevo.',
      );
      expect(
        adminCreateGenericError,
        'No se pudo crear el administrador. Intenta de nuevo.',
      );
    });
  });
}
