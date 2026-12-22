import '../../../../core/services/attendance_window.dart';

/// Lógica pura del inicio del panel admin (sin Flutter ni Firestore): estado
/// de cada clase, alertas, ocupación y formato corto de montos. Todo se
/// calcula a partir de lo que ya carga `AdminDashboardViewModel`.

/// Dónde debería llevar el toque de una alerta o de "Ver todas".
enum AdminHomeDestino { pagos, alumnos, clases }

/// Estado de una clase de hoy según la hora actual.
enum ClaseEstado { lista, enCurso, proxima }

enum AdminAlertaTipo {
  asistenciasPorAprobar,
  pagosPendientes,
  alumnosPorAprobar,
  membresiasPorVencer,
  claseCasiLlena,
}

enum AdminAlertaTono { ambar, rojo }

/// Una clase del día con sus contadores.
class AdminClaseHoy {
  final String hora;

  /// Reservas del día para esa clase.
  final int inscritos;

  /// Asistencias ya validadas.
  final int asistentes;
  final int cupo;

  const AdminClaseHoy({
    required this.hora,
    required this.inscritos,
    required this.asistentes,
    required this.cupo,
  });

  /// Cifra que se muestra según el estado: lo ocurrido (asistentes) si la
  /// clase ya empezó; las reservas si todavía no.
  int conteoPara(ClaseEstado estado) =>
      estado == ClaseEstado.proxima ? inscritos : asistentes;

  /// Fracción 0..1 de [conteo] sobre el cupo.
  double fraccion(int conteo) =>
      cupo > 0 ? (conteo / cupo).clamp(0.0, 1.0).toDouble() : 0.0;
}

/// Foto de lo que muestra el inicio.
class AdminHomeData {
  final int asistenciasHoy;
  final int capacidadHoy;
  final int clasesCompletadas;
  final int clasesTotales;
  final int nuevosAlumnos;

  /// Monto ya sumado por el ViewModel (pagos aprobados).
  final int ingresos;
  final int pagosPendientes;
  final int alumnosPorAprobar;
  final int membresiasPorVencer;

  /// Reservas en estado pendingApproval. El ViewModel actual no lo expone,
  /// por eso vale 0 hasta que se conecte.
  final int asistenciasPorAprobar;
  final List<AdminClaseHoy> clases;

  const AdminHomeData({
    this.asistenciasHoy = 0,
    this.capacidadHoy = 0,
    this.clasesCompletadas = 0,
    this.clasesTotales = 0,
    this.nuevosAlumnos = 0,
    this.ingresos = 0,
    this.pagosPendientes = 0,
    this.alumnosPorAprobar = 0,
    this.membresiasPorVencer = 0,
    this.asistenciasPorAprobar = 0,
    this.clases = const [],
  });

  /// Ocupación del día, 0..1.
  double get ocupacion => ocupacionDelDia(asistenciasHoy, capacidadHoy);
}

/// Ocupación 0..1 (0 si no hay capacidad).
double ocupacionDelDia(int asistencias, int capacidad) {
  if (capacidad <= 0) return 0;
  return (asistencias / capacidad).clamp(0.0, 1.0).toDouble();
}

/// Porcentaje entero para mostrar (se trunca, como antes: 99,7% -> 99%).
int ocupacionPorcentaje(int asistencias, int capacidad) =>
    (ocupacionDelDia(asistencias, capacidad) * 100).toInt();

// -----------------------------------------------------------------------------
// Monto corto
// -----------------------------------------------------------------------------

String _compacto(double valor) {
  if (valor >= 100) return valor.round().toString();
  final s = valor.toStringAsFixed(1);
  return (s.endsWith('.0') ? s.substring(0, s.length - 2) : s).replaceAll(
    '.',
    ',',
  );
}

/// Monto en pesos en formato corto: 0 -> "$0", 850 -> "$850",
/// 120000 -> "$120K", 1250000 -> "$1,3M".
String formatClpCorto(num monto) {
  final v = monto.round();
  if (v < 0) return '-${formatClpCorto(-v)}';
  if (v < 1000) return '\$$v';
  final k = v / 1000;
  if (k.round() < 1000) return '\$${_compacto(k)}K';
  return '\$${_compacto(v / 1000000)}M';
}

// -----------------------------------------------------------------------------
// Clases del día
// -----------------------------------------------------------------------------

/// "HH:mm" (o "H:mm") a minutos desde medianoche; null si no se entiende.
int? minutosDeHora(String hora) {
  final partes = hora.trim().split(':');
  if (partes.length < 2) return null;
  final h = int.tryParse(partes[0]);
  final m = int.tryParse(partes[1]);
  if (h == null || m == null) return null;
  return h * 60 + m;
}

/// Estado de una clase de hoy: la primera del día dura 60 min y las demás 90
/// (misma regla que la ventana de asistencia). Una hora ilegible se trata
/// como próxima.
ClaseEstado estadoClase(
  String hora,
  DateTime ahora, {
  bool esPrimeraClaseDelDia = false,
}) {
  final minutos = minutosDeHora(hora);
  if (minutos == null) return ClaseEstado.proxima;
  final inicio = DateTime(
    ahora.year,
    ahora.month,
    ahora.day,
    minutos ~/ 60,
    minutos % 60,
  );
  final fin = inicio.add(
    AttendanceWindow.duracionClase(esPrimeraClaseDelDia: esPrimeraClaseDelDia),
  );
  if (ahora.isBefore(inicio)) return ClaseEstado.proxima;
  if (ahora.isBefore(fin)) return ClaseEstado.enCurso;
  return ClaseEstado.lista;
}

/// Estado de cada clase de [clases] (mismo orden), calculando cuál es la
/// primera del día entre las que se muestran.
List<ClaseEstado> estadosDeClases(List<AdminClaseHoy> clases, DateTime ahora) {
  final todas = clases
      .map((c) => minutosDeHora(c.hora))
      .whereType<int>()
      .toList();
  final primera = todas.isEmpty ? null : todas.reduce((a, b) => a < b ? a : b);
  return [
    for (final c in clases)
      estadoClase(
        c.hora,
        ahora,
        esPrimeraClaseDelDia:
            primera != null && minutosDeHora(c.hora) == primera,
      ),
  ];
}

/// Convierte `scheduleStats` del ViewModel en la lista de clases del día,
/// ordenada por hora. Si una clase no trae cupo (el ViewModel solo lo guarda
/// si los horarios llegaron antes que las reservas) se usa el cupo promedio
/// del día, o 30 si tampoco se puede calcular.
List<AdminClaseHoy> construirClasesHoy(
  Map<String, Map<String, dynamic>> scheduleStats, {
  int capacidadTotalHoy = 0,
  int clasesTotales = 0,
}) {
  final cupoPromedio = capacidadTotalHoy > 0 && clasesTotales > 0
      ? (capacidadTotalHoy / clasesTotales).round()
      : 30;
  int entero(Object? v) => v is num ? v.toInt() : 0;

  final clases = scheduleStats.values.map((s) {
    final cupo = entero(s['capacity']);
    return AdminClaseHoy(
      hora: (s['time'] as String?) ?? '',
      inscritos: entero(s['enrolled']),
      asistentes: entero(s['attended']),
      cupo: cupo > 0 ? cupo : cupoPromedio,
    );
  }).toList();
  clases.sort((a, b) => a.hora.compareTo(b.hora));
  return clases;
}

// -----------------------------------------------------------------------------
// Alertas
// -----------------------------------------------------------------------------

class AdminAlerta {
  final AdminAlertaTipo tipo;
  final AdminAlertaTono tono;
  final String titulo;
  final String subtitulo;
  final String accion;
  final AdminHomeDestino destino;

  const AdminAlerta({
    required this.tipo,
    required this.tono,
    required this.titulo,
    required this.subtitulo,
    required this.accion,
    required this.destino,
  });
}

/// Desde qué ocupación (reservas/cupo) una clase se considera casi llena.
const umbralCasiLlena = 0.9;

/// Máximo de alertas "clase casi llena" para no tapar al resto.
const maxAlertasClaseLlena = 3;

String _plural(int n, String singular, String plural) =>
    n == 1 ? '1 $singular' : '$n $plural';

/// Alertas importantes, en orden: pendientes de aprobar primero y luego las
/// clases casi llenas que aún no terminan.
List<AdminAlerta> construirAlertas(AdminHomeData data, DateTime ahora) {
  final alertas = <AdminAlerta>[];

  if (data.asistenciasPorAprobar > 0) {
    alertas.add(
      AdminAlerta(
        tipo: AdminAlertaTipo.asistenciasPorAprobar,
        tono: AdminAlertaTono.ambar,
        titulo:
            '${_plural(data.asistenciasPorAprobar, 'asistencia', 'asistencias')} por aprobar',
        subtitulo: 'Alumnos confirmaron desde la app',
        accion: 'REVISAR',
        destino: AdminHomeDestino.clases,
      ),
    );
  }
  if (data.pagosPendientes > 0) {
    alertas.add(
      AdminAlerta(
        tipo: AdminAlertaTipo.pagosPendientes,
        tono: AdminAlertaTono.ambar,
        titulo: data.pagosPendientes == 1
            ? '1 pago pendiente de aprobación'
            : '${data.pagosPendientes} pagos pendientes de aprobación',
        subtitulo: 'Comprobantes esperando revisión',
        accion: 'REVISAR',
        destino: AdminHomeDestino.pagos,
      ),
    );
  }
  if (data.alumnosPorAprobar > 0) {
    alertas.add(
      AdminAlerta(
        tipo: AdminAlertaTipo.alumnosPorAprobar,
        tono: AdminAlertaTono.ambar,
        titulo: data.alumnosPorAprobar == 1
            ? '1 alumno nuevo por aprobar'
            : '${data.alumnosPorAprobar} alumnos nuevos por aprobar',
        subtitulo: 'Matrícula pagada, esperan aprobación',
        accion: 'REVISAR',
        destino: AdminHomeDestino.alumnos,
      ),
    );
  }
  if (data.membresiasPorVencer > 0) {
    alertas.add(
      AdminAlerta(
        tipo: AdminAlertaTipo.membresiasPorVencer,
        tono: AdminAlertaTono.ambar,
        titulo: data.membresiasPorVencer == 1
            ? '1 membresía vence en 3 días'
            : '${data.membresiasPorVencer} membresías vencen en 3 días',
        subtitulo: 'Avísales para que renueven',
        accion: 'VER',
        destino: AdminHomeDestino.alumnos,
      ),
    );
  }

  final estados = estadosDeClases(data.clases, ahora);
  var llenas = 0;
  for (
    var i = 0;
    i < data.clases.length && llenas < maxAlertasClaseLlena;
    i++
  ) {
    final c = data.clases[i];
    if (estados[i] == ClaseEstado.lista || c.cupo <= 0) continue;
    if (c.inscritos / c.cupo < umbralCasiLlena) continue;
    llenas++;
    alertas.add(
      AdminAlerta(
        tipo: AdminAlertaTipo.claseCasiLlena,
        tono: AdminAlertaTono.rojo,
        titulo: c.inscritos >= c.cupo
            ? 'Clase de ${c.hora} llena'
            : 'Clase de ${c.hora} casi llena',
        subtitulo: '${c.inscritos} de ${c.cupo} cupos ocupados',
        accion: 'VER',
        destino: AdminHomeDestino.clases,
      ),
    );
  }

  return alertas;
}
