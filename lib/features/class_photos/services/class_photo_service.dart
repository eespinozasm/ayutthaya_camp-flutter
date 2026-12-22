import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../../schedules/models/class_schedule.dart';
import '../../schedules/models/schedule_override.dart';
import '../models/class_photo.dart';

/// Fotos de clase: la imagen va en Storage y su ficha en Firestore. Quién
/// puede verla (`attendees`) lo escribe una Cloud Function, nunca la app.
class ClassPhotoService {
  final FirebaseFirestore _firestore;
  final FirebaseStorage? _storageOverride;

  ClassPhotoService({FirebaseFirestore? firestore, FirebaseStorage? storage})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _storageOverride = storage;

  FirebaseStorage get _storage => _storageOverride ?? FirebaseStorage.instance;

  CollectionReference<Map<String, dynamic>> get _photos =>
      _firestore.collection('class_photos');

  Reference _file(String id) => _storage.ref('class_photos/$id.jpg');

  /// Foto de una clase, o null si no tiene (admin).
  Stream<ClassPhoto?> watch(String scheduleId, DateTime date) => _photos
      .doc(ClassPhoto.idFor(scheduleId, date))
      .snapshots()
      .map((d) => ClassPhoto.fromMap(d.id, d.data()));

  /// Fotos de las clases a las que asistió el alumno, por id.
  Stream<Map<String, ClassPhoto>> watchAttended(String uid) => _photos
      .where('attendees', arrayContains: uid)
      .snapshots()
      .map(
        (snap) => {
          for (final d in snap.docs)
            if (ClassPhoto.fromMap(d.id, d.data()) case final foto?) d.id: foto,
        },
      );

  /// Sube la foto o reemplaza la que hubiera.
  Future<void> upload({
    required ClassSchedule schedule,
    required DateTime date,
    required Uint8List bytes,
    required String contentType,
    required User admin,
  }) async {
    final id = ClassPhoto.idFor(schedule.id!, date);
    final file = _file(id);
    await file.putData(bytes, SettableMetadata(contentType: contentType));

    await _photos.doc(id).set({
      'url': await file.getDownloadURL(),
      'scheduleId': schedule.id,
      'scheduleTime': schedule.time,
      'scheduleType': schedule.type,
      'instructor': schedule.instructor,
      'dateKey': ScheduleOverride.dateKeyFor(date),
      'uploadedBy': admin.uid,
      'uploadedByName': admin.displayName ?? '',
      'uploadedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> remove(ClassPhoto photo) async {
    await _photos.doc(photo.id).delete();
    try {
      await _file(photo.id).delete();
    } on FirebaseException catch (e) {
      if (e.code != 'object-not-found') rethrow;
    }
  }
}
