import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/perfil_logic.dart';

void main() {
  // FieldValue cachea su fábrica en el primer uso: la instalada por el fake
  // debe existir antes de que cualquier test arme `perfilActualizacion`.
  setUpAll(() => FakeFirebaseFirestore());

  group('perfilNombreCompleto', () {
    test('une nombre y apellido', () {
      expect(
        perfilNombreCompleto({'nombre': 'Exequiel', 'apellido': 'Espinoza'}),
        'Exequiel Espinoza',
      );
    });

    test('sin apellido usa solo el nombre', () {
      expect(perfilNombreCompleto({'nombre': 'Exequiel'}), 'Exequiel');
    });

    test('cae a name cuando no hay nombre', () {
      expect(
        perfilNombreCompleto({'name': 'Valentina Soto'}),
        'Valentina Soto',
      );
    });

    test('sin datos devuelve vacío', () {
      expect(perfilNombreCompleto({}), '');
    });

    test('apellido vacío no deja espacios sobrantes', () {
      expect(perfilNombreCompleto({'nombre': 'Ana ', 'apellido': ''}), 'Ana');
    });
  });

  group('perfilInicial', () {
    test('primera letra en mayúscula', () {
      expect(perfilInicial('exequiel espinoza'), 'E');
    });

    test('ignora espacios iniciales', () {
      expect(perfilInicial('  álvaro'), 'Á');
    });

    test('vacío si no hay nombre', () {
      expect(perfilInicial(''), '');
      expect(perfilInicial('   '), '');
    });
  });

  test('perfilFormatoFecha usa dd/MM/yyyy', () {
    expect(perfilFormatoFecha(DateTime(1992, 3, 4)), '04/03/1992');
  });

  group('validaciones', () {
    test('correo requerido', () {
      expect(validarCorreoPerfil(''), perfilMsgCorreoRequerido);
      expect(validarCorreoPerfil(null), perfilMsgCorreoRequerido);
      expect(validarCorreoPerfil('a@b.cl'), isNull);
    });

    test('contraseña nueva: mínimo 6 caracteres', () {
      expect(
        validarPasswordNueva('12345'),
        'La contraseña debe tener al menos 6 caracteres',
      );
      expect(validarPasswordNueva(''), perfilMsgPasswordCorta);
      expect(validarPasswordNueva(null), perfilMsgPasswordCorta);
      expect(validarPasswordNueva('123456'), isNull);
    });

    test('confirmación debe coincidir', () {
      expect(
        validarConfirmacionPassword('abcdef', 'abcdeg'),
        'Las contraseñas no coinciden',
      );
      expect(validarConfirmacionPassword('', 'abcdef'), isNotNull);
      expect(validarConfirmacionPassword('abcdef', 'abcdef'), isNull);
    });
  });

  group('mensajes de error', () {
    test('subida de foto: un texto por código y uno genérico', () {
      expect(
        mensajeErrorSubidaFoto('unauthorized'),
        startsWith('No tienes permiso'),
      );
      expect(mensajeErrorSubidaFoto('canceled'), 'Subida cancelada.');
      expect(
        mensajeErrorSubidaFoto('quota-exceeded'),
        contains('límite de almacenamiento'),
      );
      expect(
        mensajeErrorSubidaFoto('retry-limit-exceeded'),
        contains('tardó demasiado'),
      );
      expect(
        mensajeErrorSubidaFoto('cualquier-otro'),
        'No se pudo subir la foto, inténtalo de nuevo.',
      );
    });

    test('cambio de contraseña: no filtra el detalle técnico', () {
      expect(
        mensajeErrorCambioPassword('requires-recent-login'),
        perfilMsgPasswordReLogin,
      );
      expect(
        mensajeErrorCambioPassword('weak-password'),
        perfilMsgErrorPassword,
      );
      expect(mensajeErrorCambioPassword(), perfilMsgErrorPassword);
    });

    test('eliminación: respeta el texto del servicio y oculta lo demás', () {
      expect(
        mensajeErrorEliminacion(Exception('Debes iniciar sesión primero')),
        'Debes iniciar sesión primero',
      );
      expect(
        mensajeErrorEliminacion(StateError('boom interno')),
        perfilMsgErrorEliminacion,
      );
    });
  });

  group('perfilActualizacion', () {
    test('incluye dirección recortada, updatedAt y fecha si hay', () {
      final datos = perfilActualizacion(
        address: '  Av. Providencia 1234  ',
        birthDate: DateTime(1992, 3, 14),
      );

      expect(datos.keys.toSet(), {'address', 'updatedAt', 'birthDate'});
      expect(datos['address'], 'Av. Providencia 1234');
      expect(datos['birthDate'], Timestamp.fromDate(DateTime(1992, 3, 14)));
    });

    test('sin fecha elegida no escribe birthDate', () {
      final datos = perfilActualizacion(address: 'Calle 1');

      expect(datos.keys.toSet(), {'address', 'updatedAt'});
    });

    test(
      'al guardar solo cambian dirección y nacimiento del usuario',
      () async {
        final fake = FakeFirebaseFirestore();
        await fake.collection('users').doc('u1').set({
          'nombre': 'Exequiel',
          'email': 'e@correo.cl',
          'photoUrl': 'https://x/y.jpg',
          'address': 'vieja',
        });

        await fake
            .collection('users')
            .doc('u1')
            .update(
              perfilActualizacion(
                address: 'nueva 123',
                birthDate: DateTime(1990, 1, 2),
              ),
            );

        final doc = (await fake.collection('users').doc('u1').get()).data()!;
        expect(doc['address'], 'nueva 123');
        expect(doc['birthDate'], Timestamp.fromDate(DateTime(1990, 1, 2)));
        expect(doc['updatedAt'], isNotNull);
        expect(doc['nombre'], 'Exequiel');
        expect(doc['email'], 'e@correo.cl');
        expect(doc['photoUrl'], 'https://x/y.jpg');
      },
    );
  });
}
