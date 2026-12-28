import 'package:flutter_test/flutter_test.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:ayutthaya_camp/features/announcements/models/announcement.dart';
import 'package:ayutthaya_camp/features/announcements/services/announcement_service.dart';

void main() {
  group('AnnouncementService', () {
    late FakeFirebaseFirestore fake;
    late AnnouncementService service;

    Announcement anuncio() => const Announcement(
      title: 'Venta de guantes',
      message: 'Guantes nuevos disponibles en recepción.',
      type: 'producto',
      createdBy: 'admin1',
      authorName: 'Exequiel',
    );

    setUp(() async {
      fake = FakeFirebaseFirestore();
      // 2 alumnos con token, 1 sin token, 1 admin (no debe recibir)
      await fake.collection('users').doc('s1').set({
        'role': 'student',
        'fcmToken': 'tok1',
        'email': 's1@t.com',
      });
      await fake.collection('users').doc('s2').set({
        'role': 'student',
        'fcmToken': 'tok2',
        'email': 's2@t.com',
      });
      await fake.collection('users').doc('s3').set({
        'role': 'student',
        'email': 's3@t.com',
      }); // sin token
      // s4: teléfono + web en el mapa multi-dispositivo (sin legacy)
      await fake.collection('users').doc('s4').set({
        'role': 'student',
        'email': 's4@t.com',
        'fcmTokens': {
          'tok4ios': {'platform': 'ios'},
          'tok4web': {'platform': 'web'},
        },
      });
      await fake.collection('users').doc('a1').set({
        'role': 'admin',
        'fcmToken': 'tokAdmin',
        'email': 'a@t.com',
      });
      // Coach: admin que también entrena
      await fake.collection('users').doc('coach').set({
        'role': 'admin',
        'alsoStudent': true,
        'fcmToken': 'tokCoach',
        'email': 'c@t.com',
      });
      // Hijo de s1: sin dispositivos; su apoderado ya recibe el anuncio
      await fake.collection('users').doc('h1').set({
        'role': 'student',
        'nombre': 'Mateo',
        'accountType': 'dependent',
        'guardianUid': 's1',
      });
      service = AnnouncementService(firestore: fake);
    });

    test(
      'publish crea el anuncio y una notificación por alumno con token',
      () async {
        final id = await service.publish(anuncio());

        final saved = await fake.collection('announcements').doc(id).get();
        expect(saved.exists, true);
        expect(saved.data()!['title'], 'Venta de guantes');
        expect(saved.data()!['active'], true);

        final notifs = await fake.collection('notifications').get();
        expect(
          notifs.docs.length,
          4,
        ); // s1, s2, s4 y coach; ni s3 (sin token), ni el admin, ni el
        // hijo h1 (su apoderado s1 ya lo recibe una vez)
        final userIds = notifs.docs.map((d) => d.data()['userId']).toSet();
        expect(userIds, {'s1', 's2', 's4', 'coach'});
        expect(notifs.docs.first.data()['sent'], false);
      },
    );

    test(
      'publish incluye TODOS los dispositivos del alumno en la push',
      () async {
        await service.publish(anuncio());

        final notifs = await fake
            .collection('notifications')
            .where('userId', isEqualTo: 's4')
            .get();
        expect(notifs.docs.length, 1); // un solo doc, varios tokens
        final doc = notifs.docs.first.data();
        expect((doc['tokens'] as List).toSet(), {'tok4ios', 'tok4web'});
        expect(doc['fcmToken'], isNotNull); // compat con función antigua
      },
    );

    test('deactivate apaga el anuncio y streamActive lo excluye', () async {
      final id = await service.publish(anuncio());
      await service.deactivate(id);

      final active = await service.streamActive().first;
      expect(active, isEmpty);

      final all = await service.streamAll().first;
      expect(all.length, 1);
      expect(all.first.active, false);
    });
  });
}
