import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/payment.dart';
import '../services/payment_service.dart';

class PaymentViewModel extends ChangeNotifier {
  final PaymentService _service;

  PaymentViewModel({PaymentService? service})
    : _service = service ?? PaymentService();

  bool _loading = false;
  String? _error;

  bool get loading => _loading;
  String? get error => _error;

  /// Informa un pago del alumno. Devuelve false si falla (ver [error]).
  Future<bool> createPayment({
    required String userId,
    required PaymentType type,
    required PaymentMethod method,
    required String planId,
    required DateTime paymentDate,
    File? receiptFile,
    Uint8List? receiptBytes,
    String? receiptFileName,
  }) async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      await _service.createPayment(
        userId: userId,
        type: type,
        method: method,
        planId: planId,
        paymentDate: paymentDate,
        receiptFile: receiptFile,
        receiptBytes: receiptBytes,
        receiptFileName: receiptFileName,
      );
      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Obtener pagos del usuario
  Stream<List<Payment>> getUserPayments(String userId) {
    return _service.getUserPayments(userId);
  }

  String nuevoId() => _service.nuevoId();

  /// Registra un pago recibido por un dueño. Lanza si el servidor lo rechaza.
  Future<void> registerPayment({
    required String requestId,
    required String userId,
    required String planId,
    required PaymentMethod method,
    required bool conMatricula,
  }) => _service.registerPayment(
    requestId: requestId,
    userId: userId,
    planId: planId,
    method: method,
    conMatricula: conMatricula,
  );
}
