import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/schedules/models/publico_clase.dart';

void main() {
  group('PublicoClase.fromKey', () {
    test('lee las claves de Firestore y cae en todos si falta o es rara', () {
      expect(PublicoClase.fromKey('all'), PublicoClase.todos);
      expect(PublicoClase.fromKey('women'), PublicoClase.mujeres);
      expect(PublicoClase.fromKey('kids'), PublicoClase.ninos);
      expect(PublicoClase.fromKey(null), PublicoClase.todos);
      expect(PublicoClase.fromKey('otra'), PublicoClase.todos);
    });

    test('key es la inversa de fromKey', () {
      for (final p in PublicoClase.values) {
        expect(PublicoClase.fromKey(p.key), p);
      }
    });
  });

  group('SexoAlumno.fromKey', () {
    test('lee female/male y null para lo demás', () {
      expect(SexoAlumno.fromKey('female'), SexoAlumno.mujer);
      expect(SexoAlumno.fromKey('male'), SexoAlumno.hombre);
      expect(SexoAlumno.fromKey(null), isNull);
      expect(SexoAlumno.fromKey(''), isNull);
    });
  });

  group('motivoBloqueo', () {
    const hombre = PerfilAgendable(sexo: SexoAlumno.hombre);
    const mujer = PerfilAgendable(sexo: SexoAlumno.mujer);
    const sinSexo = PerfilAgendable();
    const nino = PerfilAgendable(sexo: SexoAlumno.hombre, esNino: true);

    test('tabla de la spec', () {
      // Adulto hombre
      expect(motivoBloqueo(hombre, PublicoClase.todos), isNull);
      expect(motivoBloqueo(hombre, PublicoClase.mujeres), 'Solo para peleadoras');
      expect(motivoBloqueo(hombre, PublicoClase.ninos), 'Solo para niños');
      // Adulto mujer
      expect(motivoBloqueo(mujer, PublicoClase.todos), isNull);
      expect(motivoBloqueo(mujer, PublicoClase.mujeres), isNull);
      expect(motivoBloqueo(mujer, PublicoClase.ninos), 'Solo para niños');
      // Hijo
      expect(motivoBloqueo(nino, PublicoClase.todos), 'Solo adultos');
      expect(motivoBloqueo(nino, PublicoClase.mujeres), 'Solo adultos');
      expect(motivoBloqueo(nino, PublicoClase.ninos), isNull);
    });

    test('adulto sin sexo declarado: todos sí, mujeres no', () {
      expect(motivoBloqueo(sinSexo, PublicoClase.todos), isNull);
      expect(motivoBloqueo(sinSexo, PublicoClase.mujeres), 'Solo para peleadoras');
    });

    test('puedeAgendar es motivoBloqueo == null', () {
      expect(puedeAgendar(mujer, PublicoClase.mujeres), isTrue);
      expect(puedeAgendar(hombre, PublicoClase.mujeres), isFalse);
    });
  });

  group('perfilDeUsuario', () {
    test('lee sex y accountType del documento', () {
      final p = perfilDeUsuario({'sex': 'female', 'accountType': 'dependent'});
      expect(p.sexo, SexoAlumno.mujer);
      expect(p.esNino, isTrue);
    });

    test('documento sin campos o nulo: adulto sin sexo', () {
      expect(perfilDeUsuario(null), const PerfilAgendable());
      expect(perfilDeUsuario({}), const PerfilAgendable());
    });
  });
}
