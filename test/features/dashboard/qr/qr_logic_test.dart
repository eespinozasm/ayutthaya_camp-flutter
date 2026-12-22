import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/qr_logic.dart';

String _qr(Map<String, dynamic> data) => jsonEncode(data);

void main() {
  group('parseGymQr', () {
    test('acepta los tres tipos del gimnasio y devuelve sus datos', () {
      for (final tipo in [
        'gym_checkin',
        'attendance_checkin',
        'quick_booking',
      ]) {
        final r = parseGymQr(_qr({'gym': 'Ayutthaya Camp', 'type': tipo}));
        expect(r, isA<QrAccepted>(), reason: tipo);
        final data = (r as QrAccepted).data;
        expect(data['type'], tipo);
        expect(data['gym'], 'Ayutthaya Camp');
      }
    });

    test('conserva los demás campos del QR', () {
      final r = parseGymQr(
        _qr({'gym': 'Ayutthaya Camp', 'type': 'gym_checkin', 'v': 2}),
      );
      expect((r as QrAccepted).data['v'], 2);
    });

    test('tipo desconocido: Tipo de código QR no reconocido', () {
      final r = parseGymQr(_qr({'gym': 'Ayutthaya Camp', 'type': 'otro'}));
      expect(r, isA<QrRejected>());
      expect((r as QrRejected).message, 'Tipo de código QR no reconocido');
    });

    test('sin tipo también es tipo desconocido', () {
      final r = parseGymQr(_qr({'gym': 'Ayutthaya Camp'}));
      expect((r as QrRejected).message, 'Tipo de código QR no reconocido');
    });

    test('otro gimnasio: no es válido para Ayutthaya Camp', () {
      final r = parseGymQr(_qr({'gym': 'Otro Gym', 'type': 'gym_checkin'}));
      expect(
        (r as QrRejected).message,
        'Este código QR no es válido para Ayutthaya Camp',
      );
    });

    test('contenido que no es JSON de objeto: Código QR no reconocido', () {
      for (final raw in [
        'hola',
        '',
        'https://ayutthaya.cl',
        '[1,2,3]',
        '42',
        '"texto"',
        '{roto',
      ]) {
        final r = parseGymQr(raw);
        expect(r, isA<QrRejected>(), reason: raw);
        expect((r as QrRejected).message, 'Código QR no reconocido');
      }
    });
  });

  group('esQrDeCheckIn', () {
    test('acepta el tipo nuevo y el antiguo', () {
      expect(esQrDeCheckIn({'type': 'gym_checkin'}), isTrue);
      expect(esQrDeCheckIn({'type': 'attendance_checkin'}), isTrue);
    });

    test('rechaza quick_booking y otros', () {
      expect(esQrDeCheckIn({'type': 'quick_booking'}), isFalse);
      expect(esQrDeCheckIn({'type': 'otro'}), isFalse);
      expect(esQrDeCheckIn(const {}), isFalse);
    });
  });

  group('qrResultInfo', () {
    test('un título, icono y tono por cada acción', () {
      final casos = <String, (String, QrTone, bool)>{
        'marked_attended': ('Asistencia Registrada', QrTone.green, false),
        'created_and_attended': ('Asistencia Registrada', QrTone.green, false),
        'already_attended': ('Ya Registrado', QrTone.blue, false),
        'marked_no_show': ('No Asistencia Registrada', QrTone.red, true),
        'created_no_show': ('No Asistencia Registrada', QrTone.red, true),
        'already_no_show': ('Ya Marcada Como No Asistida', QrTone.orange, true),
        'booked_next_class': (
          'Agendado en Siguiente Clase',
          QrTone.orange,
          false,
        ),
        'already_booked_next': ('Ya Agendado', QrTone.blue, false),
      };
      casos.forEach((accion, esperado) {
        final info = qrResultInfo(accion);
        expect(info.title, esperado.$1, reason: accion);
        expect(info.tone, esperado.$2, reason: accion);
        expect(info.noShow, esperado.$3, reason: accion);
      });
    });

    test('acción desconocida o nula: Éxito en verde', () {
      for (final accion in [null, 'pending_approval', 'algo_nuevo']) {
        final info = qrResultInfo(accion);
        expect(info.title, 'Éxito', reason: '$accion');
        expect(info.tone, QrTone.green, reason: '$accion');
        expect(info.noShow, isFalse);
      }
    });

    test('el check lleva icono de visto y la inasistencia de cruz', () {
      expect(qrResultInfo('marked_attended').icon, Icons.check_rounded);
      expect(qrResultInfo('marked_no_show').icon, Icons.close_rounded);
    });
  });
}
