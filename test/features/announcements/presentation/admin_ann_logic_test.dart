import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/announcements/models/announcement.dart';
import 'package:ayutthaya_camp/features/announcements/presentation/widgets/admin_ann_logic.dart';

Announcement _anuncio({String author = 'admin', DateTime? fecha}) =>
    Announcement(
      id: 'a1',
      title: 'T',
      message: 'M',
      createdBy: 'u1',
      authorName: author,
      createdAt: fecha,
    );

void main() {
  group('tipos de anuncio', () {
    test('los valores y colores son los que usa el banner del alumno', () {
      expect(announcementTypeStyles.map((s) => s.value), [
        'general',
        'suspension',
        'producto',
      ]);
      expect(announcementTypeStyle('general').color, DashColors.orange);
      expect(announcementTypeStyle('suspension').color, DashColors.red);
      expect(announcementTypeStyle('producto').color, DashColors.green);
    });

    test('etiquetas del selector', () {
      expect(announcementTypeStyles.map((s) => s.label), [
        'Aviso',
        'Suspensión',
        'Venta',
      ]);
    });

    test('cada tipo tiene un icono propio', () {
      expect(announcementTypeStyle('general').icon, Icons.campaign);
      expect(announcementTypeStyle('suspension').icon, Icons.event_busy);
      expect(announcementTypeStyle('producto').icon, Icons.local_offer);
    });

    test('un tipo desconocido se ve como Aviso', () {
      expect(announcementTypeStyle('otra-cosa').value, 'general');
      expect(announcementTypeStyle('').value, 'general');
    });
  });

  group('validaciones', () {
    test('título obligatorio', () {
      expect(validateAnnouncementTitle(null), 'Ingresa un título');
      expect(validateAnnouncementTitle('   '), 'Ingresa un título');
      expect(validateAnnouncementTitle('Hola'), isNull);
    });

    test('mensaje obligatorio', () {
      expect(validateAnnouncementMessage(null), 'Ingresa el mensaje');
      expect(validateAnnouncementMessage(''), 'Ingresa el mensaje');
      expect(validateAnnouncementMessage('Hola'), isNull);
    });

    test('largos máximos', () {
      expect(annTitleMax, 60);
      expect(annMessageMax, 300);
    });
  });

  group('fechas del historial', () {
    test('adminAnnFecha usa dd/MM/yyyy', () {
      expect(adminAnnFecha(DateTime(2026, 12, 18)), '18/12/2026');
      expect(adminAnnFecha(DateTime(2026, 3, 5)), '05/03/2026');
    });

    test('adminAnnAutorFecha une autor y fecha', () {
      expect(
        adminAnnAutorFecha(_anuncio(fecha: DateTime(2026, 12, 15))),
        'admin · 15/12/2026',
      );
    });

    test(
      'sin fecha (aún no resuelta por el servidor) solo muestra el autor',
      () {
        expect(adminAnnAutorFecha(_anuncio()), 'admin');
      },
    );
  });
}
