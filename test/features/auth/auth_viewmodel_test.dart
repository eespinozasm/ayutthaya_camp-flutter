import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ayutthaya_camp/features/auth/presentation/viewmodels/auth_viewmodel.dart';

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
}
