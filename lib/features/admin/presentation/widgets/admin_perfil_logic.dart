// Lógica pura del perfil del administrador.

/// Inicial del avatar: primera letra del correo en mayúscula o "A" si no hay.
String adminPerfilInicial(String? email) {
  final limpio = email?.trim() ?? '';
  if (limpio.isEmpty) return 'A';
  return String.fromCharCode(limpio.runes.first).toUpperCase();
}

/// Nombre a mostrar: el `displayName` de la cuenta o "Administrador".
String adminPerfilNombre(String? displayName) {
  final limpio = displayName?.trim() ?? '';
  return limpio.isEmpty ? 'Administrador' : limpio;
}
