import 'package:flutter_test/flutter_test.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ayutthaya_camp/features/announcements/models/announcement.dart';

void main() {
  group('Announcement', () {
    test('toMap/fromMap round-trip conserva los campos', () {
      final a = Announcement(
        title: 'Sin clases el sábado',
        message: 'Por pesajes no habrá clases este sábado.',
        type: 'suspension',
        active: true,
        createdBy: 'uid123',
        authorName: 'Exequiel',
      );

      final map = a.toMap();
      expect(map['title'], 'Sin clases el sábado');
      expect(map['type'], 'suspension');
      expect(map['active'], true);
      expect(map['createdAt'], isA<FieldValue>());

      final restored = Announcement.fromMap('doc1', {
        ...map,
        'createdAt': Timestamp.fromDate(DateTime(2026, 12, 4)),
      });
      expect(restored.id, 'doc1');
      expect(restored.title, a.title);
      expect(restored.message, a.message);
      expect(restored.type, a.type);
      expect(restored.active, true);
      expect(restored.createdAt, DateTime(2026, 12, 4));
      expect(restored.createdBy, 'uid123');
      expect(restored.authorName, 'Exequiel');
    });

    test('fromMap tolera campos faltantes', () {
      final a = Announcement.fromMap('x', {'title': 'Hola'});
      expect(a.title, 'Hola');
      expect(a.message, '');
      expect(a.type, 'general');
      expect(a.active, true);
      expect(a.createdAt, isNull);
    });
  });
}
