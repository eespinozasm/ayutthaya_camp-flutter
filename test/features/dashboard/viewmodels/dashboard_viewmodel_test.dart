import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/dashboard/presentation/viewmodels/dashboard_viewmodel.dart';

class _FakeUser extends Fake implements User {
  @override
  final String uid;
  _FakeUser(this.uid);
  @override
  String? get email => '$uid@a.cl';
  @override
  String? get displayName => 'Ana Rojas';
  @override
  bool get emailVerified => true;
}

class _FakeAuth extends Fake implements FirebaseAuth {
  @override
  User? currentUser;
  _FakeAuth(String uid) : currentUser = _FakeUser(uid);
}

void main() {
  late FakeFirebaseFirestore db;

  setUp(() async {
    db = FakeFirebaseFirestore();
    await db.collection('users').doc('ana').set({
      'name': 'Ana Rojas',
      'role': 'student',
      'membershipStatus': 'active',
    });
    await db.collection('users').doc('h1').set({
      'nombre': 'Mateo',
      'name': 'Mateo Rojas',
      'role': 'student',
      'accountType': 'dependent',
      'guardianUid': 'ana',
      'membershipStatus': 'none',
    });
  });

  Future<void> cargado(DashboardViewModel vm) async {
    for (var i = 0; i < 50 && vm.loading; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(vm.loading, isFalse, reason: 'debería haber terminado de cargar');
  }

  test('carga el perfil activo y cambia al hijo sin crearle perfil', () async {
    final vm = DashboardViewModel(auth: _FakeAuth('ana'), firestore: db);
    vm.usarPerfil('ana');
    await cargado(vm);
    expect(vm.nombreAlumno, 'Ana Rojas');
    expect(vm.membershipStatus, 'active');

    vm.usarPerfil('h1');
    await cargado(vm);
    expect(vm.nombreAlumno, 'Mateo');
    expect(vm.membershipStatus, 'none');
    expect(vm.errorMsg, isNull);

    // Un hijo borrado no se recrea como cuenta del apoderado.
    await db.collection('users').doc('h1').delete();
    vm.usarPerfil('ana');
    await cargado(vm);
    vm.usarPerfil('h1');
    await cargado(vm);
    expect(vm.errorMsg, 'Este perfil ya no existe');
    expect((await db.collection('users').doc('h1').get()).exists, isFalse);
    vm.dispose();
  });

  test('sin perfil deja de cargar y queda vacío', () async {
    final vm = DashboardViewModel(auth: _FakeAuth('ana'), firestore: db);
    vm.usarPerfil('ana');
    await cargado(vm);
    vm.usarPerfil(null);
    expect(vm.loading, isFalse);
    expect(vm.nombreAlumno, isNull);
    vm.dispose();
  });
}
