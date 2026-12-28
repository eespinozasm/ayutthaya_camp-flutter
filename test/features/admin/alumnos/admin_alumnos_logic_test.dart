import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_alumnos_logic.dart';

AlumnoItem _item(
  String id,
  String name, {
  String email = '',
  AlumnoStatus status = AlumnoStatus.registered,
}) => AlumnoItem(
  id: id,
  name: name,
  email: email.isEmpty ? 'Sin email' : email,
  rawEmail: email,
  status: status,
);

void main() {
  group('alumnoStatusFromRaw', () {
    test('clasifica los estados conocidos', () {
      expect(alumnoStatusFromRaw('pending'), AlumnoStatus.pending);
      expect(alumnoStatusFromRaw('active'), AlumnoStatus.active);
      expect(alumnoStatusFromRaw('inactive'), AlumnoStatus.inactive);
      expect(alumnoStatusFromRaw('expired'), AlumnoStatus.inactive);
      expect(alumnoStatusFromRaw('frozen'), AlumnoStatus.inactive);
    });

    test('none, ausente y valores desconocidos son registrados', () {
      expect(alumnoStatusFromRaw('none'), AlumnoStatus.registered);
      expect(alumnoStatusFromRaw(null), AlumnoStatus.registered);
      expect(alumnoStatusFromRaw('rarisimo'), AlumnoStatus.registered);
      expect(alumnoStatusFromRaw(42), AlumnoStatus.registered);
    });
  });

  group('normalizeSearchText', () {
    test('minúsculas, sin tildes ni ñ y sin espacios en los bordes', () {
      expect(normalizeSearchText('  Nicolás Lizama  '), 'nicolas lizama');
      expect(normalizeSearchText('MUÑOZ'), 'munoz');
      expect(normalizeSearchText('Ünico Ángel'), 'unico angel');
    });

    test('deja intactos correos y dígitos', () {
      expect(normalizeSearchText('Probe1@Example.com'), 'probe1@example.com');
    });
  });

  group('buildAlumnos', () {
    Map<String, dynamic> user(
      String name, {
      String? role,
      Object? status,
      DateTime? created,
    }) => {
      'name': name,
      'email': '${name.toLowerCase().replaceAll(' ', '.')}@mail.com',
      'role': ?role,
      'membershipStatus': ?status,
      if (created != null) 'createdAt': Timestamp.fromDate(created),
    };

    test('excluye admins que no entrenan y asume student sin rol', () {
      final items = buildAlumnos([
        MapEntry('a', user('Ana')),
        MapEntry('b', user('Beto', role: 'admin')),
        MapEntry('f', {...user('Felipe', role: 'admin'), 'alsoStudent': true}),
        MapEntry('c', user('Caro', role: 'student')),
      ]);
      expect(items.map((e) => e.id), unorderedEquals(['a', 'c', 'f']));
    });

    test('ordena por registro más reciente y deja sin fecha al final', () {
      final items = buildAlumnos([
        MapEntry('sinFecha', user('Sin Fecha')),
        MapEntry('vieja', user('Vieja', created: DateTime(2026, 1, 1))),
        MapEntry('nueva', user('Nueva', created: DateTime(2026, 11, 1))),
      ]);
      expect(items.map((e) => e.id), ['nueva', 'vieja', 'sinFecha']);
    });

    test('lee fechas y estado del documento', () {
      final items = buildAlumnos([
        MapEntry('x', {
          'name': 'Xavi',
          'email': 'x@mail.com',
          'membershipStatus': 'active',
          'expirationDate': Timestamp.fromDate(DateTime(2027, 1, 12)),
        }),
      ]);
      expect(items.single.status, AlumnoStatus.active);
      expect(items.single.expirationDate, DateTime(2027, 1, 12));
      expect(items.single.createdAt, isNull);
    });
  });

  group('AlumnoItem.fromData', () {
    test('nombre cae en la parte local del email o en "Sin nombre"', () {
      expect(
        AlumnoItem.fromData('1', {
          'name': '  ',
          'email': 'juan.p@mail.com',
        }).name,
        'juan.p',
      );
      expect(AlumnoItem.fromData('2', {}).name, 'Sin nombre');
      expect(AlumnoItem.fromData('2', {}).email, 'Sin email');
    });

    test('dialogName conserva el valor del documento o "Usuario"', () {
      expect(AlumnoItem.fromData('1', {'name': 'Ana'}).dialogName, 'Ana');
      expect(AlumnoItem.fromData('1', {}).dialogName, 'Usuario');
    });
  });

  group('countAlumnos', () {
    test('cuenta cada estado y la suma coincide con el total', () {
      final items = [
        _item('1', 'A', status: AlumnoStatus.registered),
        _item('2', 'B', status: AlumnoStatus.registered),
        _item('3', 'C', status: AlumnoStatus.pending),
        _item('4', 'D', status: AlumnoStatus.active),
        _item('5', 'E', status: AlumnoStatus.active),
        _item('6', 'F', status: AlumnoStatus.active),
        _item('7', 'G', status: AlumnoStatus.inactive),
      ];
      final c = countAlumnos(items);
      expect(c.total, 7);
      expect(c.registered, 2);
      expect(c.pending, 1);
      expect(c.active, 3);
      expect(c.inactive, 1);
      expect(c.registered + c.pending + c.active + c.inactive, c.total);
      expect(c.of(AlumnosFilter.todos), 7);
      expect(c.of(AlumnosFilter.sinMembresia), 2);
      expect(c.of(AlumnosFilter.activos), 3);
    });

    test('lista vacía da ceros', () {
      final c = countAlumnos(const []);
      expect(c.total, 0);
      expect(c.of(AlumnosFilter.pendientes), 0);
    });
  });

  group('hijos a cargo', () {
    final hoy = DateTime(2026, 12, 28);

    test('buildAlumnos resuelve el apoderado y la edad del hijo', () {
      final items = buildAlumnos([
        MapEntry('ana', {'name': 'Ana Rojas', 'email': 'ana@mail.com'}),
        MapEntry('h1', {
          'name': 'Mateo Rojas',
          'role': 'student',
          'accountType': 'dependent',
          'guardianUid': 'ana',
          'birthDate': Timestamp.fromDate(DateTime(2018, 3, 14)),
        }),
      ], hoy: hoy);
      final hijo = items.singleWhere((e) => e.id == 'h1');
      expect(hijo.esHijo, isTrue);
      expect(hijo.guardianName, 'Ana Rojas');
      expect(hijo.edad, 8);
      expect(hijo.subtitulo, '8 años · Apoderado: Ana Rojas');
      final ana = items.singleWhere((e) => e.id == 'ana');
      expect(ana.esHijo, isFalse);
      expect(ana.subtitulo, 'ana@mail.com');
    });

    test('se busca también por el nombre del apoderado', () {
      final items = [
        AlumnoItem(
          id: 'h1',
          name: 'Mateo',
          email: 'Sin email',
          status: AlumnoStatus.active,
          esHijo: true,
          guardianName: 'Ana Rojas',
        ),
        _item('2', 'Beto', email: 'beto@mail.com'),
      ];
      expect(filterAlumnos(items, query: 'rojas').map((e) => e.id), ['h1']);
    });
  });

  group('filterAlumnos', () {
    final items = [
      _item(
        '1',
        'Nicolás Lizama',
        email: 'nico@gmail.com',
        status: AlumnoStatus.active,
      ),
      _item(
        '2',
        'Diego Merino',
        email: 'diegomerinos@hotmail.com',
        status: AlumnoStatus.registered,
      ),
      _item(
        '3',
        'Valentina Soto',
        email: 'vale.soto@gmail.com',
        status: AlumnoStatus.pending,
      ),
      _item(
        '4',
        'Camila Rojas',
        email: 'camila@gmail.com',
        status: AlumnoStatus.inactive,
      ),
    ];

    test('sin filtro ni búsqueda devuelve todo en el mismo orden', () {
      expect(filterAlumnos(items).map((e) => e.id), ['1', '2', '3', '4']);
    });

    test('cada chip filtra por su estado', () {
      List<String> ids(AlumnosFilter f) =>
          filterAlumnos(items, filter: f).map((e) => e.id).toList();
      expect(ids(AlumnosFilter.activos), ['1']);
      expect(ids(AlumnosFilter.sinMembresia), ['2']);
      expect(ids(AlumnosFilter.pendientes), ['3']);
      expect(ids(AlumnosFilter.inactivos), ['4']);
      expect(ids(AlumnosFilter.todos), hasLength(4));
    });

    test('busca por nombre sin tildes ni mayúsculas', () {
      expect(filterAlumnos(items, query: 'NICOLAS').map((e) => e.id), ['1']);
      expect(filterAlumnos(items, query: 'nicolás').map((e) => e.id), ['1']);
    });

    test('busca por correo', () {
      expect(filterAlumnos(items, query: 'hotmail').map((e) => e.id), ['2']);
      expect(filterAlumnos(items, query: 'GMAIL'), hasLength(3));
    });

    test('combina estado y texto', () {
      final r = filterAlumnos(
        items,
        filter: AlumnosFilter.pendientes,
        query: 'gmail',
      );
      expect(r.map((e) => e.id), ['3']);
      expect(
        filterAlumnos(items, filter: AlumnosFilter.activos, query: 'diego'),
        isEmpty,
      );
    });

    test('un correo faltante no se busca como "sin email"', () {
      final sinCorreo = [_item('9', 'Pedro')];
      expect(filterAlumnos(sinCorreo, query: 'sin email'), isEmpty);
    });

    test('búsqueda en blanco no filtra', () {
      expect(filterAlumnos(items, query: '   '), hasLength(4));
    });
  });

  group('formato', () {
    test('iniciales', () {
      expect(alumnoInitials('Probe Tester'), 'PT');
      expect(alumnoInitials('diego merino'), 'DM');
      expect(alumnoInitials('Camila'), 'CA');
      expect(alumnoInitials('A'), 'A');
      expect(alumnoInitials('  '), '?');
      expect(alumnoInitials('María José López'), 'MJ');
    });

    test('fecha corta dd/MM/yy', () {
      expect(alumnoShortDate(DateTime(2026, 11, 4)), '04/11/26');
      expect(alumnoShortDate(DateTime(2027, 1, 12)), '12/01/27');
    });
  });
}
