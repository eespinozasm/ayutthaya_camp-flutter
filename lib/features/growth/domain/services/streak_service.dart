/// Racha de semanas de entrenamiento.
///
/// Semana = lunes a domingo en hora local del dispositivo. La racha son las
/// semanas consecutivas hacia atrás con al menos una clase asistida; la
/// semana en curso suma si ya tiene una clase y no rompe mientras no
/// termine (decisión de spec: no castigar a mitad de semana).
library;

class StreakService {
  StreakService._();

  /// Lunes (fecha truncada, 00:00 local) de la semana de [fecha].
  static DateTime inicioDeSemana(DateTime fecha) {
    final dia = DateTime(fecha.year, fecha.month, fecha.day);
    return DateTime(dia.year, dia.month, dia.day - (dia.weekday - 1));
  }

  /// Semanas consecutivas con ≥1 asistencia, terminando en la semana en
  /// curso (si tiene clase) o en la anterior (si aún no).
  static int rachaSemanas(List<DateTime> asistencias, {DateTime? ahora}) {
    if (asistencias.isEmpty) return 0;
    final hoy = ahora ?? DateTime.now();
    final semanasConClase = asistencias.map(inicioDeSemana).toSet();

    final semanaActual = inicioDeSemana(hoy);
    var racha = semanasConClase.contains(semanaActual) ? 1 : 0;

    // Iterar hacia atrás renormalizando con inicioDeSemana: restar 7 días a
    // un DateTime local puede desfasarse ±1h con el cambio de hora chileno,
    // y la renormalización lo vuelve a anclar al lunes 00:00.
    var semana = inicioDeSemana(
      semanaActual.subtract(const Duration(days: 7)),
    );
    while (semanasConClase.contains(semana)) {
      racha++;
      semana = inicioDeSemana(semana.subtract(const Duration(days: 7)));
    }
    return racha;
  }
}
