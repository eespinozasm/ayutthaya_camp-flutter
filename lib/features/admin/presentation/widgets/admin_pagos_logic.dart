import 'package:intl/intl.dart';

import '../../../../core/ui/dash_format.dart';
import '../../../payments/models/payment.dart';

/// Lógica pura de la pantalla de pagos del admin.

/// Segmento activo de la pantalla de pagos.
enum AdminPagosTab {
  pendientes('Pendientes'),
  aprobados('Aprobados'),
  rechazados('Rechazados');

  final String label;

  const AdminPagosTab(this.label);

  /// Título del estado vacío de esta pestaña.
  String get tituloVacio => switch (this) {
    AdminPagosTab.pendientes => 'No hay pagos pendientes',
    AdminPagosTab.aprobados => 'No hay pagos aprobados',
    AdminPagosTab.rechazados => 'No hay pagos rechazados',
  };

  /// Explicación bajo el título del estado vacío.
  String get mensajeVacio => switch (this) {
    AdminPagosTab.pendientes =>
      'Cuando un alumno informe un pago aparecerá aquí.',
    AdminPagosTab.aprobados => 'Aún no se ha aprobado ningún pago.',
    AdminPagosTab.rechazados => 'Aún no se ha rechazado ningún pago.',
  };
}

/// Etiquetas del selector: "Pendientes · 2" cuando hay pagos por revisar.
List<String> etiquetasSegmentos(int pendientes) => [
  pendientes > 0
      ? '${AdminPagosTab.pendientes.label} · $pendientes'
      : AdminPagosTab.pendientes.label,
  AdminPagosTab.aprobados.label,
  AdminPagosTab.rechazados.label,
];

/// "Matrícula" o "Mensualidad".
String tipoDePago(PaymentType type) =>
    type == PaymentType.enrollment ? 'Matrícula' : 'Mensualidad';

/// "Plan Mensual": antepone "Plan" salvo que el nombre ya lo incluya.
String planDePago(String plan) {
  final limpio = plan.trim();
  if (limpio.isEmpty) return 'Plan';
  if (limpio.toLowerCase().startsWith('plan')) return limpio;
  return 'Plan $limpio';
}

/// "21 dic" (requiere el locale es_ES inicializado).
String fechaCortaPago(DateTime fecha) =>
    DateFormat('dd MMM', 'es_ES').format(fecha);

/// "21 dic 2026" (requiere el locale es_ES inicializado).
String fechaCompletaPago(DateTime fecha) =>
    DateFormat('dd MMM yyyy', 'es_ES').format(fecha);

/// "21 dic · Efectivo". Los pagos antiguos no guardaban el medio.
String fechaYMedio(Payment pago) => [
  fechaCortaPago(pago.paymentDate),
  if (pago.method != null) pago.method!.etiqueta,
].join(' · ');

/// Plan que activa el pago: en una matrícula es el que eligió con ella.
String planQueActiva(Payment pago) => planDePago(
  pago.type == PaymentType.enrollment
      ? pago.enrollmentPlan ?? pago.plan
      : pago.plan,
);

/// Texto de la fila de aprobado/rechazado, o `null` si no corresponde.
/// Aprobados sin fecha de revisión no muestran la fila; rechazados sin fecha
/// muestran "-".
String? lineaRevision(Payment pago, AdminPagosTab tab) {
  String conNombre(String texto, String? nombre) =>
      nombre == null ? texto : '$texto · $nombre';

  if (pago.status == PaymentStatus.voided) {
    final fecha = pago.voidedAt;
    return conNombre(
      'Anulado: ${fecha == null ? '-' : fechaCompletaPago(fecha)}',
      pago.voidedByName,
    );
  }
  switch (tab) {
    case AdminPagosTab.pendientes:
      return null;
    case AdminPagosTab.aprobados:
      final fecha = pago.reviewedAt;
      return fecha == null
          ? null
          : conNombre(
              'Aprobado: ${fechaCompletaPago(fecha)}',
              pago.reviewedByName,
            );
    case AdminPagosTab.rechazados:
      final fecha = pago.reviewedAt;
      return conNombre(
        'Rechazado: ${fecha == null ? '-' : fechaCompletaPago(fecha)}',
        pago.reviewedByName,
      );
  }
}

/// Motivo de rechazo o de anulación listo para mostrar, o `null` si no hay.
String? motivoDeRechazo(Payment pago) {
  final motivo = (pago.voidReason ?? pago.rejectionReason)?.trim();
  if (motivo == null || motivo.isEmpty) return null;
  return 'Motivo: $motivo';
}

/// Frase de confirmación de aprobar/rechazar: "... de Matrícula por $25.000
/// de Valentina Soto".
String resumenDelPago(Payment pago) =>
    'pago de ${tipoDePago(pago.type)} por ${formatClp(pago.amount)} '
    'de ${pago.userName}';

/// ¿El error de Firestore indica que falta un índice compuesto?
bool esErrorDeIndice(Object error) {
  final texto = error.toString();
  return texto.contains('index') ||
      texto.contains('FAILED_PRECONDITION') ||
      texto.contains('requires an index');
}

/// Detalle del índice que necesitan las consultas de pagos.
const indiceRequeridoPagos =
    'payments: status (ascendente) + createdAt (descendente)';

/// Un comprobante puede ser imagen, PDF o no haberse subido aún.
enum TipoComprobante { pendienteDeSubida, pdf, imagen }

TipoComprobante tipoDeComprobante(String receiptUrl) {
  if (receiptUrl == 'pending_upload') return TipoComprobante.pendienteDeSubida;
  if (receiptUrl.toLowerCase().contains('.pdf')) return TipoComprobante.pdf;
  return TipoComprobante.imagen;
}
