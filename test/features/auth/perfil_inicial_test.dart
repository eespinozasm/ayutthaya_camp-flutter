import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/services/fcm_tokens.dart';
import 'package:ayutthaya_camp/features/auth/perfil_inicial.dart';

void main() {
  late FakeFirebaseFirestore db;

  setUp(() => db = FakeFirebaseFirestore());

  Future<Map<String, dynamic>> crear({String email = 'Ana@T.cl'}) =>
      crearPerfilSiFalta(db, uid: 'u1', email: email, nombre: 'Ana');

  test('sin perfil: lo crea como alumno', () async {
    final data = await crear();
    expect(data['role'], 'student');

    final guardado = (await db.collection('users').doc('u1').get()).data()!;
    expect(guardado['role'], 'student');
    expect(guardado['searchKey'], 'ana@t.cl');
    expect(guardado['createdAt'], isNotNull);
  });

  test('un correo que empieza con admin también nace alumno', () async {
    expect((await crear(email: 'admin@otro.cl'))['role'], 'student');
  });

  test('si ya existe lo devuelve sin tocar sus datos', () async {
    final original = {
      'role': 'admin',
      'photoUrl': 'https://foto',
      'address': 'Ñuñoa',
    };
    await db.collection('users').doc('u1').set(original);

    expect(await crear(), original);
    expect((await db.collection('users').doc('u1').get()).data(), original);
  });

  test('guardar el token o el diagnóstico no crea un perfil', () async {
    await saveFcmToken(db, userId: 'u1', token: 't', platform: 'ios');
    await savePushDiag(db, userId: 'u1', diag: {'platform': 'ios'});
    expect((await db.collection('users').doc('u1').get()).exists, isFalse);
  });
}
