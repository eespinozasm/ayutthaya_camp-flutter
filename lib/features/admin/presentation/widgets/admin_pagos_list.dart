import 'package:flutter/material.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import '../../../payments/models/payment.dart';
import 'admin_pagos_logic.dart';
import 'admin_pagos_widgets.dart';

/// Lista de pagos de un segmento: carga, error (con reintento), vacío y
/// tarjetas con pull-to-refresh.
///
/// Se suscribe una sola vez al stream que entrega [streamFactory] (y de
/// nuevo si el admin pulsa "Reintentar"): reconstruir el widget padre no
/// reinicia la consulta.
class AdminPagosList extends StatefulWidget {
  final AdminPagosTab tab;
  final Stream<List<Payment>> Function() streamFactory;
  final Future<void> Function() onRefresh;
  final ValueChanged<Payment> onReceipt;
  final ValueChanged<Payment> onApprove;
  final ValueChanged<Payment> onReject;
  final ValueChanged<Payment> onVoid;

  const AdminPagosList({
    super.key,
    required this.tab,
    required this.streamFactory,
    required this.onRefresh,
    required this.onReceipt,
    required this.onApprove,
    required this.onReject,
    required this.onVoid,
  });

  @override
  State<AdminPagosList> createState() => _AdminPagosListState();
}

class _AdminPagosListState extends State<AdminPagosList> {
  late Stream<List<Payment>> _stream;

  @override
  void initState() {
    super.initState();
    _stream = widget.streamFactory();
  }

  void _retry() {
    setState(() => _stream = widget.streamFactory());
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Payment>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          final error = snapshot.error!;
          debugPrint(
            'Error en pagos (${widget.tab.name}): '
            '${error.runtimeType}: $error',
          );
          return Center(
            child: SingleChildScrollView(
              child: AdminPagosErrorState(
                indiceFaltante: esErrorDeIndice(error),
                onRetry: _retry,
              ),
            ),
          );
        }

        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: DashColors.orange),
          );
        }

        final payments = snapshot.data!;

        return RefreshIndicator(
          onRefresh: widget.onRefresh,
          color: DashColors.orange,
          backgroundColor: DashColors.surface,
          child: payments.isEmpty
              ? LayoutBuilder(
                  builder: (context, constraints) => ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: Center(
                          child: AdminPagosEmptyState(tab: widget.tab),
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    18,
                    14,
                    18,
                    dashNavClearance(context),
                  ),
                  itemCount: payments.length,
                  itemBuilder: (context, index) {
                    final payment = payments[index];
                    final pendiente = widget.tab == AdminPagosTab.pendientes;
                    return AdminPagosCard(
                      payment: payment,
                      tab: widget.tab,
                      onReceipt: () => widget.onReceipt(payment),
                      onApprove: pendiente
                          ? () => widget.onApprove(payment)
                          : null,
                      onReject: pendiente
                          ? () => widget.onReject(payment)
                          : null,
                      onVoid: widget.tab == AdminPagosTab.aprobados
                          ? () => widget.onVoid(payment)
                          : null,
                    );
                  },
                ),
        );
      },
    );
  }
}
