import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ayutthaya_camp/features/onboarding/onboarding_service.dart';
import 'package:ayutthaya_camp/features/onboarding/onboarding_tours.dart';

void main() {
  late FakeFirebaseFirestore fake;
  late OnboardingService service;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    fake = FakeFirebaseFirestore();
    service = OnboardingService(firestore: fake);
    await fake.collection('users').doc('u1').set({
      'role': 'admin',
      'email': 'u1@t.com',
    });
  });

  test('una cuenta nueva no lo ha visto', () async {
    expect(await service.yaVisto('u1', OnboardingTour.alumno), false);
    expect(await service.yaVisto('u1', OnboardingTour.admin), false);
  });

  test('guarda en la cuenta quién lo vio, sin tocar el resto', () async {
    await service.marcarVisto('u1', OnboardingTour.admin, saltado: true);

    final data = (await fake.collection('users').doc('u1').get()).data()!;
    final admin = (data['onboarding'] as Map)['admin'] as Map;
    expect(admin['saltado'], true);
    expect(admin['vistoEn'], isNotNull);
    expect(data['role'], 'admin');
    expect(data['email'], 'u1@t.com');
  });

  test('alumno y admin se guardan por separado', () async {
    await service.marcarVisto('u1', OnboardingTour.admin, saltado: false);
    expect(await service.yaVisto('u1', OnboardingTour.admin), true);
    expect(await service.yaVisto('u1', OnboardingTour.alumno), false);

    await service.marcarVisto('u1', OnboardingTour.alumno, saltado: false);
    final data = (await fake.collection('users').doc('u1').get()).data()!;
    expect((data['onboarding'] as Map).keys.toSet(), {'admin', 'alumno'});
  });

  test('en otro teléfono tampoco se repite', () async {
    await service.marcarVisto('u1', OnboardingTour.alumno, saltado: false);
    SharedPreferences.setMockInitialValues({});
    expect(await service.yaVisto('u1', OnboardingTour.alumno), true);
  });

  test('otra cuenta en el mismo teléfono sí lo ve', () async {
    await service.marcarVisto('u1', OnboardingTour.alumno, saltado: false);
    await fake.collection('users').doc('u2').set({'role': 'student'});
    expect(await service.yaVisto('u2', OnboardingTour.alumno), false);
  });

  test('los recorridos no repiten elementos y sus textos son cortos', () {
    for (final tour in OnboardingTour.values) {
      final ids = [for (final p in tour.pasos) p.objetivo];
      expect(ids.toSet().length, ids.length);
      expect(tour.pasos.every((p) => p.titulo.isNotEmpty), true);
      expect(tour.pasos.every((p) => p.texto.length <= 150), true);
    }
  });
}
