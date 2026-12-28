import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ayutthaya_camp/features/familia/services/familia_service.dart';
import 'package:ayutthaya_camp/features/schedules/models/publico_clase.dart';

void main() {
  late FakeFirebaseFirestore db;
  late FamiliaService service;

  setUp(() {
    db = FakeFirebaseFirestore();
    service = FamiliaService(firestore: db);
  });

  test('crearHijo escribe un dependiente colgado del apoderado', () async {
    final id = await service.crearHijo(
      guardianUid: 'ana',
      schoolId: 'ayutthaya',
      nombre: ' Mateo ',
      apellido: 'Rojas',
      sexo: SexoAlumno.hombre,
      birthDate: DateTime(2018, 3, 14),
    );
    final data = (await db.collection('users').doc(id).get()).data()!;
    expect(id, isNot('ana'));
    expect(data['accountType'], 'dependent');
    expect(data['guardianUid'], 'ana');
    expect(data['role'], 'student');
    expect(data['name'], 'Mateo Rojas');
    expect(data['nombre'], 'Mateo');
    expect(data['apellido'], 'Rojas');
    expect(data['searchKey'], 'mateo rojas');
    expect(data['sex'], 'male');
    expect(data['schoolId'], 'ayutthaya');
    expect(data.containsKey('email'), isFalse);
    expect((data['birthDate'] as Timestamp).toDate(), DateTime(2018, 3, 14));
    expect(data['membershipStatus'], isIn(['active', 'none']));
    expect(data['createdAt'], isNotNull);
  });

  test('watchHijos entrega solo los hijos del apoderado, por nombre', () async {
    await service.crearHijo(
      guardianUid: 'ana',
      schoolId: 's',
      nombre: 'Mateo',
      apellido: '',
      sexo: SexoAlumno.hombre,
      birthDate: DateTime(2018, 3, 14),
    );
    await service.crearHijo(
      guardianUid: 'ana',
      schoolId: 's',
      nombre: 'Antonia',
      apellido: '',
      sexo: SexoAlumno.mujer,
      birthDate: DateTime(2019, 3, 14),
    );
    await service.crearHijo(
      guardianUid: 'otro',
      schoolId: 's',
      nombre: 'Ajeno',
      apellido: '',
      sexo: SexoAlumno.hombre,
      birthDate: DateTime(2019, 3, 14),
    );
    final hijos = await service.watchHijos('ana').first;
    expect(hijos.map((h) => h.nombre), ['Antonia', 'Mateo']);
  });

  test('editarHijo cambia nombre, apellido, sexo y nacimiento', () async {
    final id = await service.crearHijo(
      guardianUid: 'ana',
      schoolId: 's',
      nombre: 'Mateo',
      apellido: 'Rojas',
      sexo: SexoAlumno.hombre,
      birthDate: DateTime(2018, 3, 14),
    );
    await service.editarHijo(
      id,
      nombre: 'Mateo Ignacio',
      apellido: 'Rojas Pérez',
      sexo: SexoAlumno.hombre,
      birthDate: DateTime(2018, 3, 15),
    );
    final data = (await db.collection('users').doc(id).get()).data()!;
    expect(data['name'], 'Mateo Ignacio Rojas Pérez');
    expect(data['searchKey'], 'mateo ignacio rojas pérez');
    expect(data['accountType'], 'dependent');
    expect((data['birthDate'] as Timestamp).toDate(), DateTime(2018, 3, 15));
  });
}
