import 'package:ayutthaya_camp/utils/validators.dart';

import '../../../schedules/models/publico_clase.dart';

/// Lógica pura de las pantallas de acceso (sin Flutter ni Firebase): permite
/// probarla con tests unitarios.

/// Un requisito de contraseña con su estado en vivo.
class PasswordRequirement {
  final String label;
  final bool met;

  const PasswordRequirement(this.label, this.met);

  @override
  bool operator ==(Object other) =>
      other is PasswordRequirement && other.label == label && other.met == met;

  @override
  int get hashCode => Object.hash(label, met);

  @override
  String toString() => 'PasswordRequirement($label, $met)';
}

/// Requisitos de contraseña, en el orden en que se muestran. Usan las mismas
/// reglas que [Validators.validatePassword], así que el chip verde implica
/// que esa regla ya no será el error del campo.
List<PasswordRequirement> passwordRequirements(String? password) => [
  PasswordRequirement(
    '${Validators.passwordMinLength}+ caracteres',
    Validators.passwordHasMinLength(password),
  ),
  PasswordRequirement('Mayúscula', Validators.passwordHasUppercase(password)),
  PasswordRequirement(
    'Letras y números',
    Validators.passwordIsAlphanumeric(password),
  ),
];

/// True si se cumplen todos los requisitos.
bool passwordRequirementsMet(String? password) =>
    passwordRequirements(password).every((r) => r.met);

/// Mensaje de error del login según el código de FirebaseAuthException.
String loginErrorMessage(String code) => switch (code) {
  'user-not-found' => 'Usuario no encontrado',
  'wrong-password' => 'Contraseña incorrecta',
  'invalid-email' => 'Email inválido',
  'too-many-requests' => 'Demasiados intentos, inténtalo más tarde',
  _ => 'Error de autenticación',
};

/// Mensaje de error del registro según el código de FirebaseAuthException.
String registerErrorMessage(String code) => switch (code) {
  'email-already-in-use' =>
    'Ese correo ya está registrado. Intenta iniciar sesión.',
  'invalid-email' => 'El correo no es válido',
  'weak-password' => 'La contraseña es muy débil',
  'network-request-failed' =>
    'Sin conexión. Revisa tu internet e intenta de nuevo.',
  'too-many-requests' =>
    'Demasiados intentos. Espera unos minutos e intenta de nuevo.',
  _ => 'No se pudo crear la cuenta. Intenta de nuevo.',
};

/// Mensaje de error del cambio obligatorio de contraseña.
String forcePasswordErrorMessage(String code) => switch (code) {
  'requires-recent-login' =>
    'Por seguridad, vuelve a iniciar sesión e inténtalo de nuevo.',
  'weak-password' => 'La contraseña es muy débil.',
  _ => 'No se pudo cambiar la contraseña. Intenta de nuevo.',
};

/// Mensaje de error de la inscripción a la beta (códigos de
/// FirebaseFunctionsException).
String betaErrorMessage(String code) => switch (code) {
  'invalid-argument' => 'Correo inválido',
  'resource-exhausted' => 'Demasiadas solicitudes, inténtalo más tarde',
  _ => 'No se pudo completar la inscripción',
};

final RegExp _resetEmailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');

/// Validación del correo en "Recuperar contraseña".
String? validateResetEmail(String? value) {
  if (value == null || value.isEmpty) {
    return 'Por favor ingresa tu email';
  }
  if (!_resetEmailRegex.hasMatch(value)) {
    return 'Email inválido';
  }
  return null;
}

/// Validación del correo en el login.
String? validateLoginEmail(String? value) =>
    (value == null || value.isEmpty) ? 'Ingresa tu email' : null;

/// Validación de la contraseña en el login.
String? validateLoginPassword(String? value) =>
    (value == null || value.length < 6) ? 'Mínimo 6 caracteres' : null;

/// Un login correcto debe frenarse (y cerrar sesión) cuando el correo no
/// está verificado, salvo para administradores y cuentas "admin*".
bool mustBlockUnverifiedLogin({
  required bool hasUser,
  required bool emailVerified,
  required bool isAdmin,
  required String email,
}) => hasUser && !emailVerified && !isAdmin && !email.startsWith('admin');

/// ¿Hay que pedirle el sexo al entrar? Solo a los alumnos: los admins no
/// agendan y no lo necesitan.
bool faltaSexo({required String role, required String? sex}) =>
    role == 'student' && SexoAlumno.fromKey(sex) == null;
