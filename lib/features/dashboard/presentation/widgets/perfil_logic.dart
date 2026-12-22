import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

/// Lógica pura de Mi Perfil (sin Firebase real ni widgets), aislada para poder
/// probarla. Los textos de error son los que ya mostraba la pantalla.

const perfilMsgCorreoRequerido = 'El correo es requerido';
const perfilMsgPasswordCorta = 'La contraseña debe tener al menos 6 caracteres';
const perfilMsgPasswordNoCoincide = 'Las contraseñas no coinciden';
const perfilMsgErrorGuardar = 'Error al actualizar perfil. Inténtalo de nuevo.';
const perfilMsgErrorFoto = 'No se pudo subir la foto, inténtalo de nuevo.';
const perfilMsgSesionFoto =
    'Tu sesión expiró. Inicia sesión de nuevo para cambiar tu foto.';
const perfilMsgSesionPassword =
    'Tu sesión expiró. Inicia sesión de nuevo para cambiar tu contraseña.';
const perfilMsgErrorPassword =
    'No se pudo cambiar la contraseña. Inténtalo de nuevo.';
const perfilMsgPasswordReLogin =
    'Por seguridad, vuelve a iniciar sesión para cambiar tu contraseña.';
const perfilMsgErrorEliminacion =
    'No se pudo procesar la solicitud. Intenta nuevamente';

/// Largo mínimo de la contraseña nueva (el mismo que exige el formulario).
const perfilPasswordMinimo = 6;

/// "Nombre Apellido" a partir del documento del usuario (`nombre`/`name` y,
/// si existe, `apellido`).
String perfilNombreCompleto(Map<String, dynamic> data) {
  final nombre = '${data['nombre'] ?? data['name'] ?? ''}';
  final apellido = '${data['apellido'] ?? ''}';
  return apellido.isNotEmpty ? '$nombre $apellido'.trim() : nombre.trim();
}

/// Primera letra en mayúscula para el avatar sin foto; vacío si no hay nombre.
String perfilInicial(String nombre) {
  final limpio = nombre.trim();
  if (limpio.isEmpty) return '';
  return String.fromCharCode(limpio.runes.first).toUpperCase();
}

/// "dd/MM/yyyy" de la fecha de nacimiento.
String perfilFormatoFecha(DateTime fecha) =>
    DateFormat('dd/MM/yyyy').format(fecha);

String? validarCorreoPerfil(String? valor) {
  if (valor == null || valor.isEmpty) return perfilMsgCorreoRequerido;
  return null;
}

/// La contraseña nueva debe tener al menos [perfilPasswordMinimo] caracteres.
String? validarPasswordNueva(String? valor) {
  if (valor == null || valor.length < perfilPasswordMinimo) {
    return perfilMsgPasswordCorta;
  }
  return null;
}

/// La confirmación debe coincidir con la contraseña nueva.
String? validarConfirmacionPassword(String? valor, String nueva) {
  if (nueva.isNotEmpty && valor != nueva) return perfilMsgPasswordNoCoincide;
  return null;
}

/// Campos que persiste "Guardar cambios": solo dirección y fecha de
/// nacimiento (esta última únicamente si hay una elegida).
Map<String, dynamic> perfilActualizacion({
  required String address,
  DateTime? birthDate,
}) {
  return {
    'address': address.trim(),
    'updatedAt': FieldValue.serverTimestamp(),
    if (birthDate != null) 'birthDate': Timestamp.fromDate(birthDate),
  };
}

/// Mensaje para un fallo de Storage al subir la foto (por código de error).
String mensajeErrorSubidaFoto(String code) {
  return switch (code) {
    'unauthorized' =>
      'No tienes permiso para subir esta foto. Vuelve a iniciar sesión e inténtalo de nuevo.',
    'canceled' => 'Subida cancelada.',
    'quota-exceeded' =>
      'No se pudo subir la foto por límite de almacenamiento. Inténtalo más tarde.',
    'retry-limit-exceeded' =>
      'La subida tardó demasiado. Revisa tu conexión e inténtalo de nuevo.',
    _ => perfilMsgErrorFoto,
  };
}

/// Mensaje amable para un fallo de `updatePassword` (por código de error de
/// FirebaseAuth, si lo hay). El detalle técnico va a debugPrint, no a la UI.
String mensajeErrorCambioPassword([String? code]) {
  return switch (code) {
    'requires-recent-login' => perfilMsgPasswordReLogin,
    _ => perfilMsgErrorPassword,
  };
}

/// Mensaje para un fallo al pedir la eliminación de la cuenta. El servicio
/// ya lanza `Exception` con textos amigables; cualquier otro error se
/// reemplaza por uno genérico.
String mensajeErrorEliminacion(Object error) {
  if (error is! Exception) return perfilMsgErrorEliminacion;
  return error.toString().replaceFirst('Exception: ', '');
}
