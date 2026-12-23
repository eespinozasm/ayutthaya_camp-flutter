import '../../../payments/models/payment.dart';
import '../../../plans/models/plan.dart';

/// Lógica pura de la pestaña Pagos del alumno (sin Flutter ni Firebase).

// ---------------------------------------------------------------------------
// Mensajes de error
// ---------------------------------------------------------------------------

/// Quita los prefijos "Exception: " (también los anidados, como en
/// "Exception: Error al crear pago: Exception: ...") para que el usuario no
/// vea ruido técnico. El detalle completo se deja en debugPrint.
String limpiarMensajeError(Object? error) {
  final texto = (error ?? '').toString();
  return texto.replaceAll(RegExp(r'_?Exception: ?'), '').trim();
}

// ---------------------------------------------------------------------------
// Membresía
// ---------------------------------------------------------------------------

/// Estados de membresía que distingue la pantalla. Los que no son activa ni
/// vencida (pending, frozen...) se presentan como pendiente.
enum PagosEstadoMembresia { activa, vencida, pendiente }

PagosEstadoMembresia estadoMembresia(String status) => switch (status) {
  'active' => PagosEstadoMembresia.activa,
  'expired' || 'inactive' => PagosEstadoMembresia.vencida,
  _ => PagosEstadoMembresia.pendiente,
};

String etiquetaEstadoMembresia(PagosEstadoMembresia estado) => switch (estado) {
  PagosEstadoMembresia.activa => 'Activa',
  PagosEstadoMembresia.vencida => 'Vencida',
  PagosEstadoMembresia.pendiente => 'Pendiente',
};

/// El alumno ya pasó por la matrícula (cualquier estado salvo `none`).
bool estaMatriculado(String status) => status != 'none';

/// Días enteros que faltan para el vencimiento. Sin fecha de vencimiento
/// cuenta como 0 (igual que siempre).
int diasParaVencer(DateTime? vence, {required DateTime ahora}) =>
    vence == null ? 0 : vence.difference(ahora).inDays;

/// Aviso de vencimiento cercano: entre 1 y 7 días.
bool vencimientoCercano(int dias) => dias > 0 && dias <= 7;

String textoVencimientoCercano(int dias) =>
    'Tu membresía vence en $dias ${dias == 1 ? 'día' : 'días'}';

/// Duraciones de plan que existen (30, 90, 180 y 365 días). El anillo se
/// dibuja contra el ciclo más corto que contiene los días restantes.
const _ciclosDePlan = [30, 90, 180, 365];

/// Denominador del anillo: 30 días salvo que queden más (planes largos).
int cicloDelAnillo(int diasRestantes) {
  for (final ciclo in _ciclosDePlan) {
    if (diasRestantes <= ciclo) return ciclo;
  }
  return diasRestantes;
}

/// Fracción [0, 1] que se pinta en el anillo.
double progresoAnillo(int diasRestantes) {
  if (diasRestantes <= 0) return 0;
  return diasRestantes / cicloDelAnillo(diasRestantes);
}

// ---------------------------------------------------------------------------
// Acción principal
// ---------------------------------------------------------------------------

enum PagosAccion { matricularse, pagarMensualidad, vigente, enRevision }

/// - con un pago por confirmar: esperar;
/// - sin matrícula (`none`): matricularse;
/// - vencida, sin fecha o con 7 días o menos: pagar (los días que quedan se
///   suman al nuevo período);
/// - en otro caso, membresía vigente (botón deshabilitado).
PagosAccion accionDePago({
  required String status,
  required int dias,
  bool pagoPorConfirmar = false,
}) {
  if (pagoPorConfirmar) return PagosAccion.enRevision;
  if (!estaMatriculado(status)) return PagosAccion.matricularse;
  final vencida = estadoMembresia(status) == PagosEstadoMembresia.vencida;
  if (vencida || dias <= 0 || vencimientoCercano(dias)) {
    return PagosAccion.pagarMensualidad;
  }
  return PagosAccion.vigente;
}

/// Tipo de pago que abre cada acción (null si el botón está deshabilitado).
PaymentType? tipoDeAccion(PagosAccion accion) => switch (accion) {
  PagosAccion.matricularse => PaymentType.enrollment,
  PagosAccion.pagarMensualidad => PaymentType.monthly,
  PagosAccion.vigente || PagosAccion.enRevision => null,
};

/// Monto de referencia para la tarjeta de acción: el último pago mensual
/// aprobado. Null cuando todavía no se conoce (nunca ha pagado una
/// mensualidad); la matrícula no tiene monto previo.
double? montoSugerido(List<Payment> pagos) {
  Payment? ultimo;
  for (final p in pagos) {
    if (p.type != PaymentType.monthly || p.status != PaymentStatus.approved) {
      continue;
    }
    if (ultimo == null || p.paymentDate.isAfter(ultimo.paymentDate)) {
      ultimo = p;
    }
  }
  return ultimo?.amount;
}

// ---------------------------------------------------------------------------
// Hoja de pago
// ---------------------------------------------------------------------------

String etiquetaTipoPago(PaymentType tipo) => switch (tipo) {
  PaymentType.enrollment => 'Matrícula',
  PaymentType.monthly => 'Mensualidad',
};

String tituloHojaPago(PaymentType tipo) => switch (tipo) {
  PaymentType.enrollment => 'Matrícula',
  PaymentType.monthly => 'Pagar mensualidad',
};

/// "Todas las clases · 30 días" / "12 clases al mes · 30 días".
String detallePlan(Plan plan) {
  final clases = plan.classesPerMonth;
  final textoClases = clases == null
      ? 'Todas las clases'
      : '$clases ${clases == 1 ? 'clase' : 'clases'} al mes';
  final dias = plan.durationDays;
  return '$textoClases · $dias ${dias == 1 ? 'día' : 'días'}';
}

/// Clave estable para recordar el plan elegido aunque el stream entregue
/// instancias nuevas.
String clavePlan(Plan plan) => plan.id ?? plan.name;

/// Total a pagar, redondeado al peso como antes (se guardaba con
/// `toStringAsFixed(0)`): matrícula + plan elegido, o solo el plan en una
/// mensualidad.
double totalAPagar({
  required PaymentType tipo,
  double? precioMatricula,
  Plan? plan,
}) {
  final matricula = tipo == PaymentType.enrollment ? (precioMatricula ?? 0) : 0;
  return (matricula + (plan?.price ?? 0)).roundToDouble();
}

// ---------------------------------------------------------------------------
// Historial
// ---------------------------------------------------------------------------

String etiquetaEstadoPago(PaymentStatus estado) => switch (estado) {
  PaymentStatus.approved => 'Aprobado',
  PaymentStatus.pending => 'Pendiente',
  PaymentStatus.rejected => 'Rechazado',
  PaymentStatus.failed => 'Con problemas',
  PaymentStatus.voided => 'Anulado',
};

String textoPagoPendiente(Payment pago) => pago.method == PaymentMethod.cash
    ? 'Paga en el gimnasio. Se confirma cuando reciban el dinero.'
    : 'Esperando la revisión del administrador.';

const textoPagoFallido =
    'Hubo un problema al procesar este pago. Intenta de nuevo.';

/// "Motivo: ..." de un pago rechazado o anulado, si lo informaron.
String? textoMotivoRechazo(Payment pago) {
  final motivo = switch (pago.status) {
    PaymentStatus.rejected => pago.rejectionReason,
    PaymentStatus.voided => pago.voidReason,
    _ => null,
  }?.trim();
  return motivo == null || motivo.isEmpty ? null : 'Motivo: $motivo';
}

/// Plan al que corresponde el pago: en una matrícula, el plan elegido al
/// matricularse; en una mensualidad, el plan pagado.
String planDelPago(Payment pago) {
  final plan = pago.type == PaymentType.enrollment
      ? pago.enrollmentPlan
      : pago.plan;
  return (plan ?? '').trim();
}

// ---------------------------------------------------------------------------
// Fechas (no dependen de que la localización esté inicializada)
// ---------------------------------------------------------------------------

const _mesesCortos = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

const _mesesLargos = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

/// "8 ene 2027".
String formatFechaCorta(DateTime fecha) =>
    '${fecha.day} ${_mesesCortos[fecha.month - 1]} ${fecha.year}';

/// "8 de enero de 2027".
String formatFechaPago(DateTime fecha) =>
    '${fecha.day} de ${_mesesLargos[fecha.month - 1]} de ${fecha.year}';
