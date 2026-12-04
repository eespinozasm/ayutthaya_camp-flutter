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
      await fake
          .collection('users')
          .doc('s1')
          .set({'role': 'student', 'fcmToken': 'tok1', 'email': 's1@t.com'});
      await fake
          .collection('users')
          .doc('s2')
          .set({'role': 'student', 'fcmToken': 'tok2', 'email': 's2@t.com'});
      await fake
          .collection('users')
          .doc('s3')
          .set({'role': 'student', 'email': 's3@t.com'}); // sin token
      await fake
          .collection('users')
          .doc('a1')
          .set({'role': 'admin', 'fcmToken': 'tokAdmin', 'email': 'a@t.com'});
      service = AnnouncementService(firestore: fake);
    });

    test('publish crea el anuncio y una notificación por alumno con token',
        () async {
      final id = await service.publish(anuncio());

      final saved = await fake.collection('announcements').doc(id).get();
      expect(saved.exists, true);
      expect(saved.data()!['title'], 'Venta de guantes');
      expect(saved.data()!['active'], true);

      final notifs = await fake.collection('notifications').get();
      expect(notifs.docs.length, 2); // s1 y s2; ni s3 (sin token) ni admin
      final userIds = notifs.docs.map((d) => d.data()['userId']).toSet();
      expect(userIds, {'s1', 's2'});
      expect(notifs.docs.first.data()['sent'], false);
    });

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
