import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ayutthaya_camp/features/auth/presentation/viewmodels/auth_viewmodel.dart';
import 'package:ayutthaya_camp/features/schedules/models/publico_clase.dart';

class _FakeUser extends Fake implements User {
  @override
  final String uid;

  _FakeUser(this.uid);

  @override
  String? get email => '$uid@a.cl';

  @override
  Future<void> reload() async {}
}

class _FakeAuth extends Fake implements FirebaseAuth {
  @override
  User? currentUser;

  _FakeAuth(String uid) : currentUser = _FakeUser(uid);

  @override
  Stream<User?> authStateChanges() => const Stream.empty();

  @override
  Future<void> signOut() async => currentUser = null;
}

void main() {
  late FakeFirebaseFirestore db;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = FakeFirebaseFirestore();
    await db.collection('users').doc('felipe').set({
      'role': 'admin',
      'alsoStudent': true,
    });
    await db.collection('users').doc('kru').set({'role': 'admin'});
    await db.collection('users').doc('ana').set({'role': 'student'});
  });

  Future<AuthViewModel> abrir(String uid) async {
    final vm = AuthViewModel(auth: _FakeAuth(uid), firestore: db);
    await vm.checkSession();
    return vm;
  }

  test(
    'admin que también es alumno: parte en el panel y puede alternar',
    () async {
      final vm = await abrir('felipe');
      expect(vm.isAdmin, isTrue);
      expect(vm.canSwitchView, isTrue);
      expect(vm.showsAdminPanel, isTrue);

      await vm.setStudentView(true);
      expect(vm.showsAdminPanel, isFalse);
      expect(vm.isAdmin, isTrue, reason: 'sigue siendo admin');

      // Al volver a abrir la app se conserva la vista elegida.
      expect((await abrir('felipe')).showsAdminPanel, isFalse);

      await vm.setStudentView(false);
      expect((await abrir('felipe')).showsAdminPanel, isTrue);
    },
  );

  test('solo admin: siempre el panel, sin alternar', () async {
    final vm = await abrir('kru');
    expect(vm.canSwitchView, isFalse);
    await vm.setStudentView(true);
    expect(vm.showsAdminPanel, isTrue);
  });

  test('alumno: nunca ve el panel, aunque tuviera alsoStudent', () async {
    await db.collection('users').doc('ana').update({'alsoStudent': true});
    final vm = await abrir('ana');
    expect(vm.canSwitchView, isFalse);
    await vm.setStudentView(false);
    expect(vm.showsAdminPanel, isFalse);
  });

  test('si le quitan alsoStudent vuelve al panel', () async {
    await (await abrir('felipe')).setStudentView(true);
    await db.collection('users').doc('felipe').update({'alsoStudent': false});
    expect((await abrir('felipe')).showsAdminPanel, isTrue);
  });

  group('perfil activo (hijos)', () {
    Future<void> hijo(String id, String guardian, String nombre) =>
        db.collection('users').doc(id).set({
          'nombre': nombre,
          'name': nombre,
          'sex': 'male',
          'role': 'student',
          'accountType': 'dependent',
          'guardianUid': guardian,
          'membershipStatus': 'active',
        });

    Future<void> esperarStream() =>
        Future<void>.delayed(const Duration(milliseconds: 20));

    test('sin hijos: el perfil activo es el propio alumno', () async {
      await db.collection('users').doc('ana').update({'sex': 'female'});
      final vm = await abrir('ana');
      await esperarStream();
      expect(vm.tieneHijos, isFalse);
      expect(vm.perfilActivoId, 'ana');
      expect(vm.perfilActivoEsHijo, isFalse);
      expect(vm.perfilActivoSexo, SexoAlumno.mujer);
      expect(vm.perfilAgendable, const PerfilAgendable(sexo: SexoAlumno.mujer));
    });

    test('activar a un hijo cambia el perfil y se recuerda', () async {
      await db.collection('users').doc('ana').update({
        'sex': 'female',
        'name': 'Ana Rojas',
        'schoolId': 'ayutthaya',
      });
      await hijo('h1', 'ana', 'Mateo');
      await hijo('h2', 'otro', 'Ajeno');
      final vm = await abrir('ana');
      await esperarStream();
      expect(vm.hijos.map((h) => h.id), ['h1']);
      expect(vm.schoolId, 'ayutthaya');

      await vm.activarPerfil('h1');
      expect(vm.perfilActivoId, 'h1');
      expect(vm.perfilActivoEsHijo, isTrue);
      expect(vm.perfilActivoNombre, 'Mateo');
      expect(vm.perfilActivoSexo, SexoAlumno.hombre, reason: 'sexo del hijo');
      expect(vm.perfilActivoEmail, 'ana@a.cl', reason: 'contacto = apoderado');
      expect(
        vm.perfilAgendable,
        const PerfilAgendable(sexo: SexoAlumno.hombre, esNino: true),
      );

      // Al reabrir la app sigue activo el hijo.
      final otra = await abrir('ana');
      await esperarStream();
      expect(otra.perfilActivoId, 'h1');

      await otra.activarPerfil('ana');
      expect(otra.perfilActivoId, 'ana');
      expect(otra.perfilActivoNombre, 'Ana Rojas');
      expect((await abrir('ana')).perfilActivoId, 'ana');
    });

    test('si el hijo recordado ya no existe, vuelve al apoderado', () async {
      await hijo('h1', 'ana', 'Mateo');
      final vm = await abrir('ana');
      await esperarStream();
      await vm.activarPerfil('h1');
      await db.collection('users').doc('h1').delete();
      await esperarStream();
      expect(vm.perfilActivoId, 'ana');
      expect(vm.perfilActivoEsHijo, isFalse);
    });

    test('cerrar sesión limpia hijos y perfil activo', () async {
      await hijo('h1', 'ana', 'Mateo');
      final vm = await abrir('ana');
      await esperarStream();
      await vm.activarPerfil('h1');
      await vm.logout();
      expect(vm.hijos, isEmpty);
      expect(vm.perfilActivoId, isNull);
    });
  });
}
