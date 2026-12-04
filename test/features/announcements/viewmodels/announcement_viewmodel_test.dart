import 'package:flutter_test/flutter_test.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:ayutthaya_camp/features/announcements/services/announcement_service.dart';
import 'package:ayutthaya_camp/features/announcements/presentation/viewmodels/announcement_viewmodel.dart';

void main() {
  group('AnnouncementViewModel', () {
    late FakeFirebaseFirestore fake;
    late AnnouncementViewModel vm;

    setUp(() {
      fake = FakeFirebaseFirestore();
      vm = AnnouncementViewModel(
        service: AnnouncementService(firestore: fake),
      );
    });

    test('publish válido crea el anuncio y limpia el estado', () async {
      final ok = await vm.publish(
        title: 'Aviso',
        message: 'Mensaje de prueba',
        type: 'general',
        createdBy: 'admin1',
        authorName: 'Exequiel',
      );
      expect(ok, true);
      expect(vm.isPublishing, false);
      expect(vm.error, isNull);
      final docs = await fake.collection('announcements').get();
      expect(docs.docs.length, 1);
    });

    test('publish con título vacío falla con error y no escribe', () async {
      final ok = await vm.publish(
        title: '   ',
        message: 'Mensaje',
        type: 'general',
        createdBy: 'admin1',
        authorName: 'Exequiel',
      );
      expect(ok, false);
      expect(vm.error, isNotNull);
      final docs = await fake.collection('announcements').get();
      expect(docs.docs, isEmpty);
    });
  });
}
