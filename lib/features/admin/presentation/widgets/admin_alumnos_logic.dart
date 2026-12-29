import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../familia/models/hijo.dart';

import '../../../../core/utils/student_accounts.dart';

/// Lógica pura de la pantalla Gestión de Alumnos (admin): clasificación por
/// estado, búsqueda y conteos. Sin Flutter ni Firestore real, para poder
/// testearla en aislamiento.

/// Estado de un alumno tal como lo muestra la pantalla.
enum AlumnoStatus { registered, pending, active, inactive }

/// Membresías terminadas: el resto del código escribe 'expired'/'frozen'
/// (nunca 'inactive', que se mantiene por compatibilidad con datos antiguos).
const alumnoInactiveStatuses = {'inactive', 'expired', 'frozen'};

/// Clasifica el valor crudo de `membershipStatus`. 'none', ausente y
/// cualquier valor desconocido caen en `registered` (bucket residual para que
/// ningún alumno quede invisible).
AlumnoStatus alumnoStatusFromRaw(Object? raw) {
  final status = raw ?? 'none';
  if (status == 'pending') return AlumnoStatus.pending;
  if (status == 'active') return AlumnoStatus.active;
  if (alumnoInactiveStatuses.contains(status)) return AlumnoStatus.inactive;
  return AlumnoStatus.registered;
}

/// Filtros de la fila de chips.
enum AlumnosFilter { todos, activos, sinMembresia, pendientes, inactivos }

extension AlumnosFilterX on AlumnosFilter {
  String get label => switch (this) {
    AlumnosFilter.todos => 'Todos',
    AlumnosFilter.activos => 'Activos',
    AlumnosFilter.sinMembresia => 'Sin membresía',
    AlumnosFilter.pendientes => 'Pendientes',
    AlumnosFilter.inactivos => 'Inactivos',
  };

  /// Estado al que corresponde el filtro (null = todos).
  AlumnoStatus? get status => switch (this) {
    AlumnosFilter.todos => null,
    AlumnosFilter.activos => AlumnoStatus.active,
    AlumnosFilter.sinMembresia => AlumnoStatus.registered,
    AlumnosFilter.pendientes => AlumnoStatus.pending,
    AlumnosFilter.inactivos => AlumnoStatus.inactive,
  };
}

/// Alumno ya normalizado a partir del documento de `users`.
class AlumnoItem {
  final String id;

  /// Nombre a mostrar: campo `name` o, si viene vacío, la parte local del
  /// email.
  final String name;

  /// Email a mostrar ('Sin email' si falta).
  final String email;

  /// Email real del documento (vacío si falta); es sobre el que se busca.
  final String rawEmail;

  /// `name` tal cual está en el documento (para el diálogo de pagos).
  final String dialogName;
  final AlumnoStatus status;
  final DateTime? createdAt;
  final DateTime? expirationDate;

  /// Hijo a cargo de un apoderado (sin cuenta propia).
  final bool esHijo;

  /// Nombre del apoderado; solo en hijos.
  final String? guardianName;

  /// Edad cumplida; solo si hay fecha de nacimiento.
  final int? edad;

  const AlumnoItem({
    required this.id,
    required this.name,
    required this.email,
    this.rawEmail = '',
    String? dialogName,
    required this.status,
    this.createdAt,
    this.expirationDate,
    this.esHijo = false,
    this.guardianName,
    this.edad,
  }) : dialogName = dialogName ?? name;

  /// Línea bajo el nombre: el correo o, en un hijo, su apoderado.
  String get subtitulo {
    if (!esHijo) return email;
    final partes = [
      if (edad != null) '$edad años',
      'Apoderado: ${guardianName ?? 'sin datos'}',
    ];
    return partes.join(' · ');
  }

  factory AlumnoItem.fromData(
    String id,
    Map<String, dynamic> data, {
    String? guardianName,
    DateTime? hoy,
  }) {
    final created = data['createdAt'];
    final expiration = data['expirationDate'];
    final birth = data['birthDate'];
    final esHijo = data['accountType'] == 'dependent';
    return AlumnoItem(
      id: id,
      name: alumnoNameOf(data),
      email: data['email'] as String? ?? 'Sin email',
      rawEmail: data['email'] as String? ?? '',
      dialogName: '${data['name'] ?? 'Usuario'}',
      status: alumnoStatusFromRaw(data['membershipStatus']),
      createdAt: created is Timestamp ? created.toDate() : null,
      expirationDate: expiration is Timestamp ? expiration.toDate() : null,
      esHijo: esHijo,
      guardianName: esHijo ? guardianName : null,
      edad: esHijo && birth is Timestamp
          ? edadCumplida(birth.toDate(), hoy ?? DateTime.now())
          : null,
    );
  }
}

/// Nombre a mostrar: el campo `name` del doc de usuario (se guarda en el
/// registro) o, si viene vacío, la parte local del email.
String alumnoNameOf(Map<String, dynamic> data) {
  final name = (data['name'] as String?)?.trim() ?? '';
  if (name.isNotEmpty) return name;
  final email = data['email'] as String? ?? '';
  return email.contains('@') ? email.split('@')[0] : 'Sin nombre';
}

/// Convierte los documentos de `users` en alumnos: excluye a los admins que no
/// entrenan y ordena por registro más reciente primero (los registros nuevos quedan arriba;
/// sin fecha, al final).
List<AlumnoItem> buildAlumnos(
  Iterable<MapEntry<String, Map<String, dynamic>>> docs, {
  DateTime? hoy,
}) {
  // Nombres por id, para resolver el apoderado de cada hijo sin otra
  // lectura (la lista ya trae todos los documentos de users).
  final nombres = {for (final doc in docs) doc.key: alumnoNameOf(doc.value)};
  final items = <AlumnoItem>[];
  for (final doc in docs) {
    if (!esCuentaDeAlumno(doc.value)) continue;
    final guardian = doc.value['guardianUid'];
    items.add(
      AlumnoItem.fromData(
        doc.key,
        doc.value,
        guardianName: guardian is String ? nombres[guardian] : null,
        hoy: hoy,
      ),
    );
  }
  items.sort((a, b) {
    final ca = a.createdAt;
    final cb = b.createdAt;
    if (ca == null && cb == null) return 0;
    if (ca == null) return 1;
    if (cb == null) return -1;
    return cb.compareTo(ca);
  });
  return items;
}

/// Conteos por estado (independientes de la búsqueda y del filtro activo).
class AlumnosCounts {
  final int total;
  final int active;
  final int registered;
  final int pending;
  final int inactive;

  const AlumnosCounts({
    required this.total,
    required this.active,
    required this.registered,
    required this.pending,
    required this.inactive,
  });

  int of(AlumnosFilter filter) => switch (filter) {
    AlumnosFilter.todos => total,
    AlumnosFilter.activos => active,
    AlumnosFilter.sinMembresia => registered,
    AlumnosFilter.pendientes => pending,
    AlumnosFilter.inactivos => inactive,
  };
}

AlumnosCounts countAlumnos(Iterable<AlumnoItem> items) {
  var total = 0, active = 0, registered = 0, pending = 0, inactive = 0;
  for (final item in items) {
    total++;
    switch (item.status) {
      case AlumnoStatus.active:
        active++;
      case AlumnoStatus.registered:
        registered++;
      case AlumnoStatus.pending:
        pending++;
      case AlumnoStatus.inactive:
        inactive++;
    }
  }
  return AlumnosCounts(
    total: total,
    active: active,
    registered: registered,
    pending: pending,
    inactive: inactive,
  );
}

const _diacritics = {
  'á': 'a',
  'à': 'a',
  'ä': 'a',
  'â': 'a',
  'é': 'e',
  'è': 'e',
  'ë': 'e',
  'ê': 'e',
  'í': 'i',
  'ì': 'i',
  'ï': 'i',
  'î': 'i',
  'ó': 'o',
  'ò': 'o',
  'ö': 'o',
  'ô': 'o',
  'ú': 'u',
  'ù': 'u',
  'ü': 'u',
  'û': 'u',
  'ñ': 'n',
};

/// Minúsculas, sin tildes (ni diéresis ni ñ) y sin espacios en los bordes.
String normalizeSearchText(String input) {
  final lower = input.toLowerCase().trim();
  final buffer = StringBuffer();
  for (final rune in lower.runes) {
    final char = String.fromCharCode(rune);
    buffer.write(_diacritics[char] ?? char);
  }
  return buffer.toString();
}

/// Filtra por estado (según el chip) y por texto (nombre, correo o nombre
/// del apoderado, sin distinguir tildes ni mayúsculas). Conserva el orden
/// de entrada.
List<AlumnoItem> filterAlumnos(
  Iterable<AlumnoItem> items, {
  AlumnosFilter filter = AlumnosFilter.todos,
  String query = '',
}) {
  final status = filter.status;
  final q = normalizeSearchText(query);
  return items.where((item) {
    if (status != null && item.status != status) return false;
    if (q.isEmpty) return true;
    return normalizeSearchText(item.name).contains(q) ||
        normalizeSearchText(item.rawEmail).contains(q) ||
        normalizeSearchText(item.guardianName ?? '').contains(q);
  }).toList();
}

/// Iniciales para el avatar: primera letra de las dos primeras palabras o,
/// con una sola palabra, sus dos primeras letras.
String alumnoInitials(String name) {
  final words = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return '?';
  // Por runes, para no partir caracteres fuera del plano básico.
  final first = words.first.runes.map(String.fromCharCode).toList();
  if (words.length == 1) return first.take(2).join().toUpperCase();
  final second = String.fromCharCode(words[1].runes.first);
  return '${first.first}$second'.toUpperCase();
}

/// Fecha corta dd/MM/yy.
String alumnoShortDate(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}/${two(d.month)}/${two(d.year % 100)}';
}
