import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ayutthaya_camp/features/familia/models/hijo.dart';
import 'package:ayutthaya_camp/features/schedules/models/publico_clase.dart';

void main() {
  group('Hijo', () {
    final hoy = DateTime(2026, 12, 28);

    test('se arma desde el documento de users', () {
      final hijo = Hijo.fromDoc('h1', {
        'nombre': 'Mateo',
        'apellido': 'Rojas',
        'name': 'Mateo Rojas',
        'sex': 'male',
        'birthDate': Timestamp.fromDate(DateTime(2018, 3, 14)),
        'membershipStatus': 'active',
        'planName': 'Plan Niños',
        'accountType': 'dependent',
        'guardianUid': 'ana',
      });
      expect(hijo.id, 'h1');
      expect(hijo.nombre, 'Mateo');
      expect(hijo.apellido, 'Rojas');
      expect(hijo.nombreCompleto, 'Mateo Rojas');
      expect(hijo.sexo, SexoAlumno.hombre);
      expect(hijo.edadEn(hoy), 8);
      expect(hijo.membershipStatus, 'active');
      expect(hijo.planName, 'Plan Niños');
      expect(hijo.iniciales, 'MR');
    });

    test('la edad cuenta cumpleaños no cumplidos', () {
      final hijo = Hijo.fromDoc('h', {
        'nombre': 'Antonia',
        'birthDate': Timestamp.fromDate(DateTime(2019, 12, 30)),
      });
      expect(hijo.edadEn(hoy), 6);
      expect(hijo.edadEn(DateTime(2026, 12, 30)), 7);
    });

    test('sin fecha de nacimiento no hay edad', () {
      final hijo = Hijo.fromDoc('h', {'nombre': 'Antonia'});
      expect(hijo.edadEn(hoy), isNull);
      expect(hijo.iniciales, 'A');
    });

    test('el perfil agendable es de niño', () {
      final hijo = Hijo.fromDoc('h', {'nombre': 'Antonia', 'sex': 'female'});
      expect(
        hijo.perfilAgendable,
        const PerfilAgendable(sexo: SexoAlumno.mujer, esNino: true),
      );
    });
  });

  group('validarDatosHijo', () {
    final hoy = DateTime(2026, 12, 28);

    test('acepta un menor con nombre y sexo', () {
      expect(
        validarDatosHijo(
          nombre: 'Mateo',
          nacimiento: DateTime(2018, 3, 14),
          sexo: SexoAlumno.hombre,
          hoy: hoy,
        ),
        isNull,
      );
    });

    test('exige nombre', () {
      expect(
        validarDatosHijo(
          nombre: '  ',
          nacimiento: DateTime(2018, 3, 14),
          sexo: SexoAlumno.hombre,
          hoy: hoy,
        ),
        'Escribe el nombre',
      );
    });

    test('exige fecha de nacimiento y sexo', () {
      expect(
        validarDatosHijo(
          nombre: 'Mateo',
          nacimiento: null,
          sexo: SexoAlumno.hombre,
          hoy: hoy,
        ),
        'Elige la fecha de nacimiento',
      );
      expect(
        validarDatosHijo(
          nombre: 'Mateo',
          nacimiento: DateTime(2018, 3, 14),
          sexo: null,
          hoy: hoy,
        ),
        'Elige su peleador',
      );
    });

    test('rechaza a un mayor de edad', () {
      expect(
        validarDatosHijo(
          nombre: 'Pedro',
          nacimiento: DateTime(2008, 12, 28),
          sexo: SexoAlumno.hombre,
          hoy: hoy,
        ),
        'Un hijo/a debe ser menor de 18 años',
      );
    });
  });
}
