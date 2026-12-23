/// Reglas de la membresía en la app. Las que valen son las del servidor
/// (functions/src/functions/payments.ts): estas solo sirven para mostrar.
library;

/// ¿Puede entrenar hoy? Activa y sin vencimiento es acceso libre.
bool membresiaActiva(String status, DateTime? vence, DateTime ahora) =>
    status == 'active' && (vence == null || vence.isAfter(ahora));

/// Venció: porque quedó marcada así o porque ya pasó la fecha.
bool membresiaVencida(String status, DateTime? vence, DateTime ahora) =>
    status == 'expired' ||
    status == 'inactive' ||
    (status == 'active' && vence != null && !vence.isAfter(ahora));

/// Hasta cuándo quedaría activo si paga ahora: parte hoy, o al terminar el
/// plan vigente si aún le quedan días.
DateTime vencimientoAlPagar({
  required String status,
  required DateTime? vence,
  required DateTime ahora,
  required int dias,
}) {
  final desde = vence != null && membresiaActiva(status, vence, ahora)
      ? vence
      : ahora;
  return DateTime(desde.year, desde.month, desde.day + dias, 23, 59);
}
