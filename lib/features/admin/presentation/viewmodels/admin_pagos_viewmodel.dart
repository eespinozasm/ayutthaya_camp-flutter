import 'package:flutter/foundation.dart';
import '../../../payments/models/payment.dart';
import '../../../payments/services/payment_service.dart';

/// Pagos para revisar y los ya resueltos. Aprobar, rechazar y anular lo hace
/// el servidor.
class AdminPagosViewModel extends ChangeNotifier {
  final PaymentService _service;

  AdminPagosViewModel({PaymentService? service})
    : _service = service ?? PaymentService();

  Stream<List<Payment>> getPendingPayments() =>
      _service.getPaymentsByStatus([PaymentStatus.pending]);

  Stream<List<Payment>> getApprovedPayments() =>
      _service.getPaymentsByStatus([PaymentStatus.approved]);

  /// Rechazados y anulados.
  Stream<List<Payment>> getRejectedPayments() => _service.getPaymentsByStatus([
    PaymentStatus.rejected,
    PaymentStatus.voided,
  ]);

  Future<void> approvePayment(String paymentId) =>
      _service.approvePayment(paymentId);

  Future<void> rejectPayment(String paymentId, String reason) =>
      _service.rejectPayment(paymentId, reason);

  Future<void> voidPayment(String paymentId, String reason) =>
      _service.voidPayment(paymentId, reason);
}
