import 'dart:async';
import 'dart:typed_data';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/class_photos/models/class_photo.dart';
import 'package:ayutthaya_camp/features/class_photos/services/class_photo_service.dart';
import 'package:ayutthaya_camp/features/schedules/models/class_schedule.dart';

class _FakeUser extends Fake implements User {
  @override
  String get uid => 'felipe';

  @override
  String? get displayName => 'Felipe Román';
}

class _FakeUpload extends Fake implements UploadTask {
  @override
  Future<S> then<S>(
    FutureOr<S> Function(TaskSnapshot) onValue, {
    Function? onError,
  }) async => onValue(_FakeSnapshot());
}

class _FakeSnapshot extends Fake implements TaskSnapshot {}

class _FakeStorage extends Fake implements FirebaseStorage {
  final archivos = <String, String>{};
  int subidas = 0;

  @override
  Reference ref([String? path]) => _FakeRef(this, path!);
}

class _FakeRef extends Fake implements Reference {
  final _FakeStorage storage_;
  final String path;

  _FakeRef(this.storage_, this.path);

  @override
  UploadTask putData(Uint8List data, [SettableMetadata? metadata]) {
    storage_.subidas++;
    storage_.archivos[path] = metadata!.contentType!;
    return _FakeUpload();
  }

  @override
  Future<String> getDownloadURL() async =>
      'https://x/$path?token=${storage_.subidas}';

  @override
  Future<void> delete() async {
    if (storage_.archivos.remove(path) == null) {
      throw FirebaseException(
        plugin: 'firebase_storage',
        code: 'object-not-found',
      );
    }
  }
}

void main() {
  final fecha = DateTime(2026, 12, 21, 20, 3);
  const id = 's1_2026-12-21';
  final horario = ClassSchedule(
    id: 's1',
    time: '20:00',
    instructor: 'Felipe Roman',
    type: 'Muay Thai',
    capacity: 30,
    daysOfWeek: const [1],
    createdAt: DateTime(2026),
  );

  late FakeFirebaseFirestore db;
  late _FakeStorage storage;
  late ClassPhotoService service;

  setUp(() {
    db = FakeFirebaseFirestore();
    storage = _FakeStorage();
    service = ClassPhotoService(firestore: db, storage: storage);
  });

  Future<void> subir() => service.upload(
    schedule: horario,
    date: fecha,
    bytes: Uint8List(3),
    contentType: 'image/jpeg',
    admin: _FakeUser(),
  );

  test('sube la imagen y deja la ficha sin decidir quién la ve', () async {
    expect(await service.watch('s1', fecha).first, isNull);
    await subir();

    expect(storage.archivos, {'class_photos/$id.jpg': 'image/jpeg'});
    final foto = await service.watch('s1', fecha).first;
    expect(foto!.id, id);
    expect(foto.url, contains('token=1'));
    expect(foto.uploadedByName, 'Felipe Román');

    final data = (await db.collection('class_photos').doc(id).get()).data()!;
    expect(data['dateKey'], '2026-12-21');
    expect(data['uploadedBy'], 'felipe');
    expect(data.containsKey('attendees'), isFalse);
  });

  test('cambiarla actualiza la URL y conserva a los asistentes', () async {
    await subir();
    await db.collection('class_photos').doc(id).update({
      'attendees': ['ana'],
    });
    await subir();

    final data = (await db.collection('class_photos').doc(id).get()).data()!;
    expect(data['url'], contains('token=2'));
    expect(data['attendees'], ['ana']);
  });

  test('el alumno solo recibe las fotos donde figura', () async {
    await subir();
    await db.collection('class_photos').doc(id).update({
      'attendees': ['ana'],
    });
    await db.collection('class_photos').doc('s2_2026-12-21').set({
      'url': 'https://x/otra',
      'attendees': ['beto'],
    });

    expect((await service.watchAttended('ana').first).keys, [id]);
    expect(await service.watchAttended('caro').first, isEmpty);
  });

  test('quitarla borra ficha e imagen, aunque la imagen ya no esté', () async {
    await subir();
    final foto = (await service.watch('s1', fecha).first)!;
    await service.remove(foto);
    expect(storage.archivos, isEmpty);
    expect(await service.watch('s1', fecha).first, isNull);

    await service.remove(foto);
  });

  test('una ficha sin URL no cuenta como foto', () {
    expect(ClassPhoto.fromMap(id, null), isNull);
    expect(
      ClassPhoto.fromMap(id, const {
        'attendees': ['ana'],
      }),
      isNull,
    );
  });
}
