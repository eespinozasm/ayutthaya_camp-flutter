import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import '../../../dashboard/presentation/widgets/pagos_logic.dart'
    show limpiarMensajeError;
import '../../../payments/models/payment.dart';
import '../widgets/admin_pagos_list.dart';
import '../widgets/admin_pagos_logic.dart';
import '../widgets/admin_pagos_sheets.dart';
import '../widgets/admin_pagos_source.dart';
import '../widgets/admin_pagos_widgets.dart';

/// Revisión de pagos: pendientes, aprobados y rechazados. Solo la ven los
/// dueños.
class AdminPagosPage extends StatefulWidget {
  /// Solo para tests; por defecto usa [AdminPagosViewModelSource] (consultas
  /// y acciones reales de Firestore).
  final AdminPagosSource? source;

  const AdminPagosPage({super.key, this.source});

  @override
  State<AdminPagosPage> createState() => _AdminPagosPageState();
}

class _AdminPagosPageState extends State<AdminPagosPage> {
  late final AdminPagosSource _source;
  late final bool _ownsSource;

  /// Stream propio para el contador de "Pendientes" del selector (la lista
  /// de pendientes tiene el suyo).
  late final Stream<List<Payment>> _pendingCountStream;

  AdminPagosTab _tab = AdminPagosTab.pendientes;
  bool _localeInitialized = false;
  bool _isProcessingPayment = false;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _ownsSource = widget.source == null;
    _source = widget.source ?? AdminPagosViewModelSource();
    _pendingCountStream = _source.pendientes();
    _initializeLocale();
  }

  Future<void> _initializeLocale() async {
    await initializeDateFormatting('es_ES', null);
    if (mounted) {
      setState(() {
        _localeInitialized = true;
      });
    }
  }

  @override
  void dispose() {
    if (_ownsSource) _source.dispose();
    super.dispose();
  }

  /// Función para actualizar la lista
  Future<void> _refreshData() async {
    setState(() => _isRefreshing = true);

    // Esperar un momento para dar feedback visual
    await Future.delayed(const Duration(milliseconds: 500));

    if (!mounted) return;
    setState(() => _isRefreshing = false);

    // Mostrar mensaje de actualización
    showAdminPagosSnack(
      ScaffoldMessenger.of(context),
      'Lista actualizada',
      AdminPagosSnackTone.success,
      icon: Icons.check_circle,
      duration: const Duration(seconds: 1),
    );
  }

  Stream<List<Payment>> _streamFor(AdminPagosTab tab) => switch (tab) {
    AdminPagosTab.pendientes => _source.pendientes(),
    AdminPagosTab.aprobados => _source.aprobados(),
    AdminPagosTab.rechazados => _source.rechazados(),
  };

  void _viewReceipt(Payment payment) {
    showAdminPagosReceiptSheet(context, payment);
  }

  Future<void> _approvePayment(Payment payment) async {
    if (_isProcessingPayment) return;
    final confirmed = await showAdminPagosApproveSheet(context, payment);
    if (confirmed != true || !mounted) return;

    await _runProcessing(
      logLabel: 'aprobación',
      action: () => _source.aprobar(payment.id!),
      successText: 'Pago de ${payment.userName} aprobado',
      successTone: AdminPagosSnackTone.success,
      errorPrefix: 'Error al aprobar el pago: ',
    );
  }

  Future<void> _rejectPayment(Payment payment) async {
    if (_isProcessingPayment) return;
    final reason = await showAdminPagosRejectSheet(context, payment);
    if (reason == null || !mounted) return;

    await _runProcessing(
      logLabel: 'rechazo',
      action: () => _source.rechazar(payment.id!, reason),
      successText: 'Pago de ${payment.userName} rechazado',
      successTone: AdminPagosSnackTone.error,
      errorPrefix: 'Error al rechazar el pago: ',
    );
  }

  Future<void> _voidPayment(Payment payment) async {
    if (_isProcessingPayment) return;
    final reason = await showAdminPagosRejectSheet(
      context,
      payment,
      anular: true,
    );
    if (reason == null || !mounted) return;

    await _runProcessing(
      logLabel: 'anulación',
      action: () => _source.anular(payment.id!, reason),
      successText: 'Pago de ${payment.userName} anulado',
      successTone: AdminPagosSnackTone.success,
      errorPrefix: 'No se pudo anular: ',
    );
  }

  /// Muestra el overlay "Procesando...", ejecuta [action] y avisa el
  /// resultado con un snackbar.
  Future<void> _runProcessing({
    required String logLabel,
    required Future<void> Function() action,
    required String successText,
    required AdminPagosSnackTone successTone,
    required String errorPrefix,
  }) async {
    // El messenger se toma antes del await: la hoja ya se cerró y su
    // contexto no sirve para mostrar el aviso.
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _isProcessingPayment = true);

    try {
      debugPrint('Iniciando $logLabel de pago...');
      await action();
      debugPrint('Completado: $logLabel de pago');

      if (!mounted) return;
      setState(() => _isProcessingPayment = false);
      showAdminPagosSnack(messenger, successText, successTone);
    } catch (e) {
      debugPrint('Error en $logLabel de pago: $e');

      if (!mounted) return;
      setState(() => _isProcessingPayment = false);
      showAdminPagosSnack(
        messenger,
        '$errorPrefix${limpiarMensajeError(e)}',
        AdminPagosSnackTone.error,
      );
    }
  }

  Widget _header() {
    return DashPageHeader(
      title: 'Pagos',
      subtitle: 'Revisión de pagos',
      actions: [
        if (_isRefreshing)
          const SizedBox(
            key: ValueKey('admin-pagos-refreshing'),
            width: 48,
            height: 48,
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: DashColors.orange,
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tab = _tab;
    if (!_localeInitialized) {
      return Scaffold(
        backgroundColor: DashColors.bg,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(),
            const Expanded(
              child: Center(
                child: CircularProgressIndicator(color: DashColors.orange),
              ),
            ),
          ],
        ),
      );
    }

    return Stack(
      children: [
        Scaffold(
          backgroundColor: DashColors.bg,
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(),
                  StreamBuilder<List<Payment>>(
                    stream: _pendingCountStream,
                    builder: (context, snapshot) => AdminPagosSegmented(
                      key: const ValueKey('admin-pagos-segmentos'),
                      labels: etiquetasSegmentos(snapshot.data?.length ?? 0),
                      index: tab.index,
                      onChanged: (i) =>
                          setState(() => _tab = AdminPagosTab.values[i]),
                    ),
                  ),
                  Expanded(
                    child: AdminPagosList(
                      key: ValueKey('admin-pagos-lista-${tab.name}'),
                      tab: tab,
                      streamFactory: () => _streamFor(tab),
                      onRefresh: _refreshData,
                      onReceipt: _viewReceipt,
                      onApprove: _approvePayment,
                      onReject: _rejectPayment,
                      onVoid: _voidPayment,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // Overlay de loading
        if (_isProcessingPayment) const AdminPagosProcessingOverlay(),
      ],
    );
  }
}
