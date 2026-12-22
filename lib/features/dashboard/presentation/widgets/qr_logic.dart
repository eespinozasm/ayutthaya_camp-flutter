import 'dart:convert';

import 'package:flutter/material.dart';

/// Lógica pura del check-in por QR: interpretar el código leído y describir
/// el resultado del registro. Sin cámara ni Firebase, para poder probarla.

// ---------------------------------------------------------------------------
// Lectura del QR
// ---------------------------------------------------------------------------

sealed class QrParseResult {
  const QrParseResult();
}

/// QR del gimnasio con un tipo reconocido: se devuelven sus datos.
class QrAccepted extends QrParseResult {
  final Map<String, dynamic> data;

  const QrAccepted(this.data);
}

/// QR que no sirve; [message] es lo que se le muestra al alumno.
class QrRejected extends QrParseResult {
  final String message;

  const QrRejected(this.message);
}

const qrTiposValidos = {'quick_booking', 'attendance_checkin', 'gym_checkin'};

/// Interpreta el contenido de un QR: debe ser un JSON del gimnasio
/// ("Ayutthaya Camp") con un tipo conocido.
QrParseResult parseGymQr(String raw) {
  try {
    final data = jsonDecode(raw);
    if (data is! Map) return const QrRejected('Código QR no reconocido');

    if (data['gym'] == 'Ayutthaya Camp') {
      if (qrTiposValidos.contains(data['type'])) {
        return QrAccepted(Map<String, dynamic>.from(data));
      }
      return const QrRejected('Tipo de código QR no reconocido');
    }
    return const QrRejected('Este código QR no es válido para Ayutthaya Camp');
  } catch (_) {
    // No es un JSON válido o error al parsear
    return const QrRejected('Código QR no reconocido');
  }
}

/// ¿El QR sirve para el check-in de asistencia? (acepta el tipo nuevo y el
/// antiguo).
bool esQrDeCheckIn(Map<String, dynamic> qr) =>
    qr['type'] == 'gym_checkin' || qr['type'] == 'attendance_checkin';

const mensajeQrNoValidoParaCheckIn =
    'Este código QR no es válido para check-in de asistencia';

// ---------------------------------------------------------------------------
// Resultado del registro
// ---------------------------------------------------------------------------

enum QrTone { green, blue, red, orange }

class QrResultInfo {
  final String title;
  final IconData icon;
  final QrTone tone;

  /// Resultados de no asistencia: el bloque de la clase se tiñe de rojo.
  final bool noShow;

  const QrResultInfo({
    required this.title,
    required this.icon,
    required this.tone,
    this.noShow = false,
  });
}

/// Título, icono y tono de la hoja según la acción que devolvió el registro.
QrResultInfo qrResultInfo(Object? action) {
  switch (action) {
    case 'marked_attended':
    case 'created_and_attended':
      return const QrResultInfo(
        title: 'Asistencia Registrada',
        icon: Icons.check_rounded,
        tone: QrTone.green,
      );
    case 'already_attended':
      return const QrResultInfo(
        title: 'Ya Registrado',
        icon: Icons.info_outline_rounded,
        tone: QrTone.blue,
      );
    case 'marked_no_show':
    case 'created_no_show':
      return const QrResultInfo(
        title: 'No Asistencia Registrada',
        icon: Icons.close_rounded,
        tone: QrTone.red,
        noShow: true,
      );
    case 'already_no_show':
      return const QrResultInfo(
        title: 'Ya Marcada Como No Asistida',
        icon: Icons.info_outline_rounded,
        tone: QrTone.orange,
        noShow: true,
      );
    case 'booked_next_class':
      return const QrResultInfo(
        title: 'Agendado en Siguiente Clase',
        icon: Icons.calendar_today_rounded,
        tone: QrTone.orange,
      );
    case 'already_booked_next':
      return const QrResultInfo(
        title: 'Ya Agendado',
        icon: Icons.info_outline_rounded,
        tone: QrTone.blue,
      );
    default:
      return const QrResultInfo(
        title: 'Éxito',
        icon: Icons.check_rounded,
        tone: QrTone.green,
      );
  }
}
