import 'package:flutter/material.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import '../../../payments/models/payment.dart';
import 'admin_pagos_logic.dart';

/// Hojas inferiores de la pantalla de pagos: confirmar aprobación, pedir el
/// motivo de rechazo y ver el comprobante.

/// Pide confirmación para aprobar. Devuelve `true` si el admin confirma.
Future<bool?> showAdminPagosApproveSheet(
  BuildContext context,
  Payment payment,
) {
  return showDashSheet<bool>(
    context,
    builder: (_) => AdminPagosApproveSheet(payment: payment),
  );
}

/// Pide el motivo de rechazo (o de anulación, con [anular]). Devuelve el motivo (ya sin espacios sobrantes)
/// si el admin confirma, o `null` si cancela.
Future<String?> showAdminPagosRejectSheet(
  BuildContext context,
  Payment payment, {
  bool anular = false,
}) {
  return showDashSheet<String>(
    context,
    builder: (_) => AdminPagosRejectSheet(payment: payment, anular: anular),
  );
}

/// Muestra el comprobante del pago (imagen, PDF o aún sin subir).
Future<void> showAdminPagosReceiptSheet(BuildContext context, Payment payment) {
  return showDashSheet<void>(
    context,
    builder: (_) => AdminPagosReceiptSheet(payment: payment),
  );
}

class _SheetTitle extends StatelessWidget {
  final String title;
  final String? subtitle;

  const _SheetTitle(this.title, {this.subtitle});

  @override
  Widget build(BuildContext context) {
    final sub = subtitle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title.toUpperCase(),
          style: dashDisplay(size: 28, letterSpacing: 0.8, height: 1.05),
        ),
        if (sub != null && sub.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(sub, style: TextStyle(fontSize: 13, color: DashColors.muted)),
        ],
      ],
    );
  }
}

/// "Aprobar Pago": confirmación con el resumen del pago.
class AdminPagosApproveSheet extends StatelessWidget {
  final Payment payment;

  const AdminPagosApproveSheet({super.key, required this.payment});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SheetTitle('Aprobar Pago'),
        const SizedBox(height: 12),
        Text(
          '¿Aprobar el ${resumenDelPago(payment)}?\n\n'
          'Esto activará/extenderá su membresía automáticamente.',
          key: const ValueKey('admin-pagos-aprobar-texto'),
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 15,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: DashButton(
                key: const ValueKey('admin-pagos-aprobar-cancelar'),
                label: 'Cancelar',
                kind: DashButtonKind.secondary,
                height: 48,
                fontSize: 17,
                onPressed: () => Navigator.pop(context),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DashButton(
                key: const ValueKey('admin-pagos-aprobar-confirmar'),
                label: 'Aprobar',
                kind: DashButtonKind.success,
                height: 48,
                fontSize: 17,
                onPressed: () => Navigator.pop(context, true),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// "Rechazar Pago" o "Anular Pago": pide el motivo (obligatorio).
class AdminPagosRejectSheet extends StatefulWidget {
  final Payment payment;
  final bool anular;

  const AdminPagosRejectSheet({
    super.key,
    required this.payment,
    this.anular = false,
  });

  @override
  State<AdminPagosRejectSheet> createState() => _AdminPagosRejectSheetState();
}

class _AdminPagosRejectSheetState extends State<AdminPagosRejectSheet> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  void _confirm() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.pop(context, _reasonController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final anular = widget.anular;
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SheetTitle(anular ? 'Anular Pago' : 'Rechazar Pago'),
          const SizedBox(height: 12),
          Text(
            anular
                ? 'Anular el ${resumenDelPago(widget.payment)}. Su membresía '
                      'vuelve a como estaba antes de este pago.'
                : 'Rechazar el ${resumenDelPago(widget.payment)}',
            key: const ValueKey('admin-pagos-rechazar-texto'),
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 15,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          DashTextField(
            key: const ValueKey('admin-pagos-motivo'),
            controller: _reasonController,
            label: 'Motivo',
            hint: anular
                ? 'Por qué se anula (Ej: Plan equivocado)'
                : 'Motivo del rechazo (Ej: Comprobante ilegible)',
            maxLines: 2,
            textCapitalization: TextCapitalization.sentences,
            validator: (value) => (value ?? '').trim().isEmpty
                ? 'Por favor ingresa un motivo'
                : null,
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: DashButton(
                  key: const ValueKey('admin-pagos-rechazar-cancelar'),
                  label: 'Cancelar',
                  kind: DashButtonKind.secondary,
                  height: 48,
                  fontSize: 17,
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DashButton(
                  key: const ValueKey('admin-pagos-rechazar-confirmar'),
                  label: anular ? 'Anular' : 'Rechazar',
                  kind: DashButtonKind.danger,
                  height: 48,
                  fontSize: 17,
                  onPressed: _confirm,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Visor del comprobante: imagen, PDF o "pendiente de subida".
class AdminPagosReceiptSheet extends StatelessWidget {
  final Payment payment;

  const AdminPagosReceiptSheet({super.key, required this.payment});

  @override
  Widget build(BuildContext context) {
    debugPrint(
      'Comprobante: pago ${payment.id} de ${payment.userName} '
      '(${payment.receiptUrl})',
    );
    final tipo = tipoDeComprobante(payment.receiptUrl);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetTitle('Comprobante', subtitle: payment.userName),
        const SizedBox(height: 14),
        switch (tipo) {
          TipoComprobante.pendienteDeSubida =>
            const AdminPagosReceiptPendingView(),
          TipoComprobante.pdf => AdminPagosReceiptPdfView(
            url: payment.receiptUrl,
          ),
          TipoComprobante.imagen => AdminPagosReceiptImageView(
            url: payment.receiptUrl,
          ),
        },
        const SizedBox(height: 16),
        DashButton(
          key: const ValueKey('admin-pagos-comprobante-cerrar'),
          label: 'Cerrar',
          kind: DashButtonKind.secondary,
          height: 48,
          fontSize: 17,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}

class _ReceiptBox extends StatelessWidget {
  final Widget child;

  const _ReceiptBox({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 220),
      padding: const EdgeInsets.all(20),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: DashColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: DashColors.line),
      ),
      child: child,
    );
  }
}

/// Mensaje con icono dentro del visor (sin subir / error).
class _ReceiptMessage extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? message;

  const _ReceiptMessage({
    required this.icon,
    required this.color,
    required this.title,
    this.message,
  });

  @override
  Widget build(BuildContext context) {
    final texto = message;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 56, color: color),
        const SizedBox(height: 14),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (texto != null) ...[
          const SizedBox(height: 6),
          Text(
            texto,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: DashColors.muted),
          ),
        ],
      ],
    );
  }
}

class AdminPagosReceiptPendingView extends StatelessWidget {
  const AdminPagosReceiptPendingView({super.key});

  @override
  Widget build(BuildContext context) {
    return const _ReceiptBox(
      key: ValueKey('admin-pagos-comprobante-pendiente'),
      child: _ReceiptMessage(
        icon: Icons.upload_file_rounded,
        color: DashColors.orange,
        title: 'Comprobante pendiente de subida',
        message: 'El archivo aún no se ha subido a Storage',
      ),
    );
  }
}

class AdminPagosReceiptPdfView extends StatefulWidget {
  final String url;

  const AdminPagosReceiptPdfView({super.key, required this.url});

  @override
  State<AdminPagosReceiptPdfView> createState() =>
      _AdminPagosReceiptPdfViewState();
}

class _AdminPagosReceiptPdfViewState extends State<AdminPagosReceiptPdfView> {
  bool _showHint = false;

  void _openPdf() {
    // Igual que antes: aún no se abre el PDF desde la app; se deja la URL
    // para copiarla. El aviso va dentro de la hoja porque un snackbar
    // quedaría tapado por ella.
    debugPrint('Abriendo PDF: ${widget.url}');
    setState(() => _showHint = true);
  }

  @override
  Widget build(BuildContext context) {
    return _ReceiptBox(
      key: const ValueKey('admin-pagos-comprobante-pdf'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _ReceiptMessage(
            icon: Icons.picture_as_pdf_rounded,
            color: DashColors.red,
            title: 'Comprobante PDF',
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: 200,
            child: DashButton(
              key: const ValueKey('admin-pagos-abrir-pdf'),
              label: 'Abrir PDF',
              icon: Icons.open_in_new_rounded,
              height: 46,
              fontSize: 16,
              onPressed: _openPdf,
            ),
          ),
          if (_showHint) ...[
            const SizedBox(height: 12),
            const Text(
              'Copia la URL de la consola para abrir el PDF',
              key: ValueKey('admin-pagos-pdf-aviso'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFFFBBF24),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 12),
          SelectableText(
            widget.url,
            textAlign: TextAlign.center,
            maxLines: 3,
            style: TextStyle(fontSize: 11.5, color: DashColors.muted),
          ),
        ],
      ),
    );
  }
}

class AdminPagosReceiptImageView extends StatelessWidget {
  final String url;

  const AdminPagosReceiptImageView({super.key, required this.url});

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.55;

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Image.network(
          url,
          key: const ValueKey('admin-pagos-comprobante-imagen'),
          fit: BoxFit.contain,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            final total = progress.expectedTotalBytes;
            return _ReceiptBox(
              key: const ValueKey('admin-pagos-comprobante-cargando'),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(
                    value: total != null
                        ? progress.cumulativeBytesLoaded / total
                        : null,
                    color: DashColors.orange,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Cargando comprobante...',
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            );
          },
          errorBuilder: (context, error, stackTrace) {
            debugPrint('Error al cargar el comprobante ($url): $error');
            return const _ReceiptBox(
              key: ValueKey('admin-pagos-comprobante-error'),
              child: _ReceiptMessage(
                icon: Icons.error_outline_rounded,
                color: DashColors.red,
                title: 'Error al cargar el comprobante',
                message: 'El archivo no está disponible o no se pudo cargar',
              ),
            );
          },
        ),
      ),
    );
  }
}
