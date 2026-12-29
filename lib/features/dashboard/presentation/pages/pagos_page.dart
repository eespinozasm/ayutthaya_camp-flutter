import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import '../../../auth/presentation/viewmodels/auth_viewmodel.dart';
import '../../../payments/models/payment.dart';
import '../../../payments/viewmodels/payment_viewmodel.dart';
import '../widgets/pagos_logic.dart';
import '../widgets/pagos_payment_sheet.dart';
import '../widgets/pagos_widgets.dart';

/// Pestaña Pagos del alumno: estado de la membresía, acción de pago e
/// historial. Hoy el pago real es subir el comprobante de una transferencia;
/// Webpay queda detrás de `kWebpayHabilitado`.
class PagosPage extends StatefulWidget {
  const PagosPage({super.key});

  @override
  State<PagosPage> createState() => _PagosPageState();
}

class _PagosPageState extends State<PagosPage> {
  // El stream del historial se crea una sola vez por alumno: reconstruir la
  // pantalla no debe re-suscribirlo (y volver a mostrar el spinner).
  Stream<List<Payment>>? _pagosStream;
  String? _pagosUid;

  Stream<List<Payment>> _streamDePagos(String uid) {
    if (_pagosStream == null || _pagosUid != uid) {
      _pagosUid = uid;
      _pagosStream = context.read<PaymentViewModel>().getUserPayments(uid);
    }
    return _pagosStream!;
  }

  Future<void> _abrirHojaPago(PaymentType tipo) {
    return showDashSheet<void>(
      context,
      builder: (_) => PaymentReceiptModal(
        tipo: tipo,
        onSubmit: (pago) => _enviarPago(tipo, pago),
      ),
    );
  }

  /// Webpay todavía no está implementado (trámite con Transbank pendiente):
  /// el botón solo existe si `kWebpayHabilitado` es true y por ahora no hace
  /// nada.
  void _pagarConWebpay() {
    // TODO(webpay): crear la transacción en Transbank y abrir el flujo de
    // pago cuando se complete el trámite.
  }

  Future<void> _enviarPago(PaymentType tipo, PagoParaEnviar pago) async {
    if (pago.archivo == null && pago.bytes == null) {
      mostrarSnackPagos(context, 'Por favor selecciona un comprobante');
      return;
    }

    final authVM = context.read<AuthViewModel>();
    final paymentVM = context.read<PaymentViewModel>();

    // Perfil activo: el alumno o el hijo que eligió el apoderado.
    final perfilId = authVM.perfilActivoId;
    if (perfilId == null) {
      mostrarSnackPagos(context, 'Error: Usuario no autenticado');
      return;
    }

    final exito = await paymentVM.createPayment(
      userId: perfilId,
      userName: authVM.perfilActivoNombre,
      userEmail: authVM.perfilActivoEmail,
      type: tipo,
      amount: pago.monto,
      plan: pago.nombrePlan,
      enrollmentPlan: pago.planMatricula,
      paymentDate: pago.fecha,
      receiptFile: pago.archivo,
      receiptBytes: pago.bytes,
      receiptFileName: pago.nombreArchivo,
    );

    if (!mounted) return;

    if (exito) {
      mostrarSnackPagos(
        context,
        'Comprobante de ${etiquetaTipoPago(tipo)} enviado exitosamente. Espera la aprobación del administrador.',
        tipo: PagosSnackTipo.exito,
      );
    } else {
      debugPrint('Error al enviar el pago: ${paymentVM.error}');
      final detalle = limpiarMensajeError(paymentVM.error);
      mostrarSnackPagos(
        context,
        'Error: ${detalle.isEmpty ? 'No se pudo enviar el pago' : detalle}',
      );
    }
  }

  Future<void> _eliminarPagoFallido(Payment pago) async {
    final id = pago.id;
    if (id == null) return;
    final paymentVM = context.read<PaymentViewModel>();

    // Confirmar eliminación
    final confirmar = await showDashSheet<bool>(
      context,
      builder: (_) => const PagosConfirmarEliminar(),
    );
    if (confirmar != true || !mounted) return;

    final exito = await paymentVM.deleteFailedPayment(id);
    if (!mounted) return;

    if (exito) {
      mostrarSnackPagos(
        context,
        'Pago eliminado. Puedes intentar subir el comprobante nuevamente.',
        tipo: PagosSnackTipo.exito,
      );
    } else {
      debugPrint('Error al eliminar el pago: ${paymentVM.error}');
      final detalle = limpiarMensajeError(paymentVM.error);
      mostrarSnackPagos(
        context,
        'Error al eliminar: ${detalle.isEmpty ? 'No se pudo eliminar el pago' : detalle}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authVM = context.watch<AuthViewModel>();
    final user = authVM.currentUser;

    return Scaffold(
      backgroundColor: DashColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const DashPageHeader(
              title: 'Pagos',
              subtitle: 'Tu membresía y tus pagos',
            ),
            Expanded(
              child: user == null
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 32),
                        child: Text(
                          'Debes iniciar sesión para ver tus pagos',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white70),
                        ),
                      ),
                    )
                  : _contenido(
                      uid: authVM.perfilActivoId ?? user.uid,
                      status: authVM.perfilActivoMembresia,
                      vence: authVM.perfilActivoVence,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _contenido({
    required String uid,
    required String status,
    required DateTime? vence,
  }) {
    final dias = diasParaVencer(vence, ahora: DateTime.now());
    final accion = accionDePago(status: status, dias: dias);
    final tipo = tipoDeAccion(accion);

    return StreamBuilder<List<Payment>>(
      stream: _streamDePagos(uid),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          debugPrint('ERROR COMPLETO: ${snapshot.error}');
          debugPrint('STACK TRACE: ${snapshot.stackTrace}');
        }

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(18, 16, 18, dashNavClearance(context)),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PagosMembershipCard(status: status, vence: vence, dias: dias),
                  const SizedBox(height: 12),
                  PagosActionCard(
                    accion: accion,
                    monto: snapshot.hasData
                        ? montoSugerido(snapshot.data!)
                        : null,
                    onSubirComprobante: tipo == null
                        ? null
                        : () => _abrirHojaPago(tipo),
                    onWebpay: _pagarConWebpay,
                  ),
                  const DashSectionHeader(
                    'Historial',
                    padding: EdgeInsets.fromLTRB(2, 20, 2, 10),
                  ),
                  PagosHistorial(
                    snapshot: snapshot,
                    onEliminarFallido: _eliminarPagoFallido,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
