import 'package:flutter/material.dart';

import 'package:ayutthaya_camp/core/ui/dash_style.dart';

import '../../models/announcement.dart';

/// Lógica y constantes compartidas entre el formulario de anuncios del admin
/// y el banner que ve el alumno.

/// Largo máximo del título y del mensaje.
const annTitleMax = 60;
const annMessageMax = 300;

/// Aspecto de un tipo de anuncio: se usa en el selector del admin, en la
/// vista previa y en el banner del alumno para que los tres coincidan.
class AnnouncementTypeStyle {
  /// Valor guardado en Firestore (`general`, `suspension`, `producto`).
  final String value;
  final String label;
  final IconData icon;
  final Color color;

  const AnnouncementTypeStyle(this.value, this.label, this.icon, this.color);
}

const _aviso = AnnouncementTypeStyle(
  'general',
  'Aviso',
  Icons.campaign,
  DashColors.orange,
);
const _suspension = AnnouncementTypeStyle(
  'suspension',
  'Suspensión',
  Icons.event_busy,
  DashColors.red,
);
const _venta = AnnouncementTypeStyle(
  'producto',
  'Venta',
  Icons.local_offer,
  DashColors.green,
);

/// Tipos que el admin puede publicar, en el orden del selector.
const announcementSelectableTypes = [_aviso, _suspension];

/// Tipos que se saben mostrar. 'producto' ya no se publica desde aquí, pero
/// las versiones 1.0.3 y anteriores de la app todavía pueden crearlo.
const announcementTypeStyles = [_aviso, _suspension, _venta];

/// Estilo de [type]; un tipo desconocido se ve como "Aviso".
AnnouncementTypeStyle announcementTypeStyle(String type) {
  for (final style in announcementTypeStyles) {
    if (style.value == type) return style;
  }
  return announcementTypeStyles.first;
}

String? validateAnnouncementTitle(String? value) =>
    (value == null || value.trim().isEmpty) ? 'Ingresa un título' : null;

String? validateAnnouncementMessage(String? value) =>
    (value == null || value.trim().isEmpty) ? 'Ingresa el mensaje' : null;

/// "18/12/2026".
String adminAnnFecha(DateTime fecha) {
  final d = fecha.day.toString().padLeft(2, '0');
  final m = fecha.month.toString().padLeft(2, '0');
  return '$d/$m/${fecha.year}';
}

/// "admin · 18/12/2026" (sin la fecha si el anuncio aún no la tiene).
String adminAnnAutorFecha(Announcement anuncio) {
  final fecha = anuncio.createdAt;
  return fecha == null
      ? anuncio.authorName
      : '${anuncio.authorName} · ${adminAnnFecha(fecha)}';
}
