/// Público de una clase y regla de quién puede agendarla.
///
/// Lógica pura (sin Flutter ni Firestore): la comparten la lista de Agendar,
/// el servicio de reservas y el check-in por QR.
library;

/// A quién va dirigida una clase. En Firestore: `audience`.
enum PublicoClase {
  todos,
  mujeres,
  ninos;

  /// Clave guardada en `class_schedules.audience`.
  String get key => switch (this) {
    PublicoClase.todos => 'all',
    PublicoClase.mujeres => 'women',
    PublicoClase.ninos => 'kids',
  };

  /// Un valor ausente o desconocido cuenta como "todos" (horarios viejos).
  static PublicoClase fromKey(String? key) => switch (key) {
    'women' => PublicoClase.mujeres,
    'kids' => PublicoClase.ninos,
    _ => PublicoClase.todos,
  };
}

/// Sexo del alumno. En Firestore: `users.sex`.
enum SexoAlumno {
  mujer,
  hombre;

  String get key => this == SexoAlumno.mujer ? 'female' : 'male';

  /// Cómo se muestra en la app: el alumno elige a su peleador/a.
  String get etiqueta => this == SexoAlumno.mujer ? 'Peleadora' : 'Peleador';

  static SexoAlumno? fromKey(String? key) => switch (key) {
    'female' => SexoAlumno.mujer,
    'male' => SexoAlumno.hombre,
    _ => null,
  };
}

/// Lo que hay que saber de un alumno para decidir si puede agendar.
class PerfilAgendable {
  final SexoAlumno? sexo;

  /// Perfil dependiente (hijo a cargo de un apoderado). En la entrega 1 nunca
  /// es true; la regla queda completa para la entrega 2.
  final bool esNino;

  const PerfilAgendable({this.sexo, this.esNino = false});

  @override
  bool operator ==(Object other) =>
      other is PerfilAgendable && other.sexo == sexo && other.esNino == esNino;

  @override
  int get hashCode => Object.hash(sexo, esNino);
}

/// Perfil a partir del documento `users/{id}` (o null si no existe).
PerfilAgendable perfilDeUsuario(Map<String, dynamic>? data) => PerfilAgendable(
  sexo: SexoAlumno.fromKey(data?['sex'] as String?),
  esNino: data?['accountType'] == 'dependent',
);

/// null si [perfil] puede agendar una clase de [publico]; si no, el motivo
/// tal como se muestra en la tarjeta ("Solo para mujeres").
String? motivoBloqueo(PerfilAgendable perfil, PublicoClase publico) {
  if (perfil.esNino) {
    return publico == PublicoClase.ninos ? null : 'Solo adultos';
  }
  return switch (publico) {
    PublicoClase.todos => null,
    PublicoClase.mujeres =>
      perfil.sexo == SexoAlumno.mujer ? null : 'Solo para peleadoras',
    PublicoClase.ninos => 'Solo para niños',
  };
}

bool puedeAgendar(PerfilAgendable perfil, PublicoClase publico) =>
    motivoBloqueo(perfil, publico) == null;
