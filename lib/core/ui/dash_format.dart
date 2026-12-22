// Formatos de presentación compartidos.

/// Pesos chilenos con separador de miles: 45000 -> "$45.000". No depende de
/// la localización inicializada (sirve igual en tests).
String formatClp(num monto) {
  final v = monto.round();
  if (v < 0) return '-${formatClp(-v)}';
  final digitos = v.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digitos.length; i++) {
    final restantes = digitos.length - i;
    buffer.write(digitos[i]);
    if (restantes > 1 && restantes % 3 == 1) buffer.write('.');
  }
  return '\$${buffer.toString()}';
}
