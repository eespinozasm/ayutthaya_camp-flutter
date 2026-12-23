import '../../../payments/models/payment.dart';
import '../viewmodels/admin_pagos_viewmodel.dart';

/// Origen de datos y acciones de la pantalla de pagos.
///
/// Existe para poder probar la pantalla sin Firebase: en producción delega
/// tal cual en [AdminPagosViewModel] (mismas consultas y misma lógica de
/// aprobar/rechazar).
abstract class AdminPagosSource {
  Stream<List<Payment>> pendientes();
  Stream<List<Payment>> aprobados();
  Stream<List<Payment>> rechazados();

  Future<void> aprobar(String paymentId);
  Future<void> rechazar(String paymentId, String motivo);
  Future<void> anular(String paymentId, String motivo);

  void dispose() {}
}

class AdminPagosViewModelSource extends AdminPagosSource {
  final AdminPagosViewModel _viewModel;

  AdminPagosViewModelSource([AdminPagosViewModel? viewModel])
    : _viewModel = viewModel ?? AdminPagosViewModel();

  @override
  Stream<List<Payment>> pendientes() => _viewModel.getPendingPayments();

  @override
  Stream<List<Payment>> aprobados() => _viewModel.getApprovedPayments();

  @override
  Stream<List<Payment>> rechazados() => _viewModel.getRejectedPayments();

  @override
  Future<void> aprobar(String paymentId) =>
      _viewModel.approvePayment(paymentId);

  @override
  Future<void> rechazar(String paymentId, String motivo) =>
      _viewModel.rejectPayment(paymentId, motivo);

  @override
  Future<void> anular(String paymentId, String motivo) =>
      _viewModel.voidPayment(paymentId, motivo);

  @override
  void dispose() => _viewModel.dispose();
}
