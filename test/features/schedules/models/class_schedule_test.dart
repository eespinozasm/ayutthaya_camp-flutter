import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/schedules/models/class_schedule.dart';
import 'package:ayutthaya_camp/features/schedules/models/publico_clase.dart';

void main() {
  Future<DocumentSnapshot> doc(Map<String, dynamic> data) async {
    final db = FakeFirebaseFirestore();
    await db.collection('class_schedules').doc('h1').set({
      'time': '15:00',
      'instructor': 'Dante',
      'type': 'Muay Ying',
      'capacity': 20,
      'daysOfWeek': [6],
      'active': true,
      'displayOrder': 13,
      'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      ...data,
    });
    return db.collection('class_schedules').doc('h1').get();
  }

  group('ClassSchedule.publico', () {
    test('lee audience de Firestore', () async {
      final s = ClassSchedule.fromFirestore(await doc({'audience': 'women'}));
      expect(s.publico, PublicoClase.mujeres);
    });

    test('sin audience es para todos (horarios existentes)', () async {
      final s = ClassSchedule.fromFirestore(await doc({}));
      expect(s.publico, PublicoClase.todos);
    });

    test('toMap escribe audience con la clave de Firestore', () {
      final s = ClassSchedule(
        time: '09:00',
        instructor: 'Francisco Poveda',
        type: 'Muay Thai Kids · Intermedio',
        daysOfWeek: const [6],
        publico: PublicoClase.ninos,
        createdAt: DateTime(2026, 1, 1),
      );
      expect(s.toMap()['audience'], 'kids');
    });

    test('por defecto el constructor es para todos', () {
      final s = ClassSchedule(
        time: '07:00',
        instructor: 'Francisco Poveda',
        type: 'Muay Thai',
        daysOfWeek: const [1],
        createdAt: DateTime(2026, 1, 1),
      );
      expect(s.publico, PublicoClase.todos);
      expect(s.toMap()['audience'], 'all');
    });
  });
}
