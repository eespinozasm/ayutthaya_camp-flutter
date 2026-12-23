import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_format.dart';
import '../../../../core/ui/dash_style.dart';
import '../../../payments/models/payment.dart';
import 'admin_alumnos_logic.dart' show alumnoInitials;
import 'admin_historial_widgets.dart' show AdminTone, AdminToneChip;
import 'admin_pagos_logic.dart';

/// Tarjeta de un pago: avatar, alumno, tipo, monto grande, plan y fecha, y
/// las acciones según el segmento. Visual de referencia:
/// mockups/paginas_restantes.html (`.pay`).
class AdminPagosCard extends StatelessWidget {
  final Payment payment;
  final AdminPagosTab tab;
  final VoidCallback onReceipt;

  /// Solo en pendientes.
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  /// Solo en aprobados.
  final VoidCallback? onVoid;

  const AdminPagosCard({
    super.key,
    required this.payment,
    required this.tab,
    required this.onReceipt,
    this.onApprove,
    this.onReject,
    this.onVoid,
  });

  @override
  Widget build(BuildContext context) {
    final esMatricula = payment.type == PaymentType.enrollment;
    final revision = lineaRevision(payment, tab);
    final motivo = tab == AdminPagosTab.rechazados
        ? motivoDeRechazo(payment)
        : null;
    final id = payment.id ?? '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DashCard(
        key: ValueKey('admin-pagos-card-$id'),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _Avatar(initials: alumnoInitials(payment.userName)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        payment.userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        payment.userEmail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: DashColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AdminToneChip(
                  key: ValueKey('admin-pagos-tipo-$id'),
                  label: tipoDePago(payment.type),
                  tone: esMatricula ? AdminTone.purple : AdminTone.blue,
                  compact: true,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text.rich(
                  key: ValueKey('admin-pagos-monto-$id'),
                  TextSpan(
                    text: formatClp(payment.amount),
                    style: dashDisplay(size: 34, letterSpacing: 0.3),
                    children: [
                      TextSpan(
                        text: ' CLP',
                        style: dashDisplay(
                          size: 14,
                          weight: FontWeight.w700,
                          color: DashColors.muted,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${planQueActiva(payment)} · ${fechaYMedio(payment)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: DashColors.muted),
            ),
            if (revision != null) ...[
              const SizedBox(height: 8),
              _RevisionLine(
                text: revision,
                aprobado: tab == AdminPagosTab.aprobados,
              ),
            ],
            if (motivo != null) ...[
              const SizedBox(height: 8),
              _MotivoBox(text: motivo),
            ],
            const SizedBox(height: 12),
            if (tab == AdminPagosTab.pendientes)
              Row(
                children: [
                  if (payment.tieneComprobante) ...[
                    Expanded(child: _comprobante(id)),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: AdminPagosActionButton(
                      key: ValueKey('admin-pagos-aprobar-$id'),
                      label: 'Aprobar',
                      icon: Icons.check_rounded,
                      success: true,
                      onPressed: onApprove,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _RejectButton(
                    key: ValueKey('admin-pagos-rechazar-$id'),
                    onPressed: onReject,
                  ),
                ],
              )
            else if (payment.tieneComprobante || onVoid != null)
              Row(
                children: [
                  if (payment.tieneComprobante)
                    Expanded(child: _comprobante(id)),
                  if (payment.tieneComprobante && onVoid != null)
                    const SizedBox(width: 8),
                  if (onVoid != null)
                    Expanded(
                      child: AdminPagosActionButton(
                        key: ValueKey('admin-pagos-anular-$id'),
                        label: 'Anular',
                        icon: Icons.undo_rounded,
                        onPressed: onVoid,
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _comprobante(String id) => AdminPagosActionButton(
    key: ValueKey('admin-pagos-comprobante-$id'),
    label: 'Comprobante',
    icon: Icons.insert_drive_file_outlined,
    onPressed: onReceipt,
  );
}

class _Avatar extends StatelessWidget {
  final String initials;

  const _Avatar({required this.initials});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AdminTone.blue.base.withValues(alpha: 0.28),
            AdminTone.blue.base.withValues(alpha: 0.10),
          ],
        ),
        border: Border.all(color: AdminTone.blue.base.withValues(alpha: 0.35)),
      ),
      child: Text(
        initials,
        style: dashDisplay(
          size: 17,
          color: const Color(0xFF9CC9FF),
          letterSpacing: 0.7,
        ),
      ),
    );
  }
}

class _RevisionLine extends StatelessWidget {
  final String text;
  final bool aprobado;

  const _RevisionLine({required this.text, required this.aprobado});

  @override
  Widget build(BuildContext context) {
    final tone = aprobado ? AdminTone.green : AdminTone.red;
    return Row(
      children: [
        Icon(
          aprobado ? Icons.check_circle_rounded : Icons.cancel_rounded,
          size: 16,
          color: tone.text,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: tone.text,
            ),
          ),
        ),
      ],
    );
  }
}

class _MotivoBox extends StatelessWidget {
  final String text;

  const _MotivoBox({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AdminTone.red.base.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AdminTone.red.base.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 16, color: AdminTone.red.text),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.3,
                color: AdminTone.red.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Botón compacto de la tarjeta (44 px): en 375 pt tres acciones no caben
/// con los botones estándar, así que el contenido se escala para ajustarse.
class AdminPagosActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  /// Verde sólido (Aprobar); si no, secundario con borde.
  final bool success;

  const AdminPagosActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.success = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final fg = enabled
        ? (success ? Colors.white : Colors.white.withValues(alpha: 0.88))
        : Colors.white.withValues(alpha: 0.38);

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: success && enabled ? DashColors.green : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: success
                ? null
                : Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                    width: 1.5,
                  ),
            boxShadow: success && enabled
                ? [
                    BoxShadow(
                      color: DashColors.green.withValues(alpha: 0.28),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ]
                : null,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: fg),
                const SizedBox(width: 7),
                Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  style: dashDisplay(size: 15, color: fg, letterSpacing: 1.6),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RejectButton extends StatelessWidget {
  final VoidCallback? onPressed;

  const _RejectButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: 'Rechazar pago',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Container(
          width: 48,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: DashColors.red.withValues(alpha: 0.5),
              width: 1.5,
            ),
          ),
          child: Icon(Icons.close_rounded, size: 22, color: AdminTone.red.text),
        ),
      ),
    );
  }
}

/// Estado vacío de una pestaña de pagos.
class AdminPagosEmptyState extends StatelessWidget {
  final AdminPagosTab tab;

  const AdminPagosEmptyState({super.key, required this.tab});

  @override
  Widget build(BuildContext context) {
    final icon = switch (tab) {
      AdminPagosTab.pendientes => Icons.check_circle_outline_rounded,
      AdminPagosTab.aprobados => Icons.receipt_long_rounded,
      AdminPagosTab.rechazados => Icons.cancel_outlined,
    };
    return _StateMessage(
      icon: icon,
      title: tab.tituloVacio,
      message: tab.mensajeVacio,
    );
  }
}

/// Estado de error de una pestaña. Un índice faltante lo ve solo el equipo
/// técnico: se muestra compacto y copiable; el resto de los errores se
/// resume en un mensaje amable (el detalle va a debugPrint).
class AdminPagosErrorState extends StatelessWidget {
  final bool indiceFaltante;
  final VoidCallback? onRetry;

  const AdminPagosErrorState({
    super.key,
    required this.indiceFaltante,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return _StateMessage(
      icon: indiceFaltante
          ? Icons.storage_rounded
          : Icons.error_outline_rounded,
      title: indiceFaltante ? 'Falta crear un índice' : 'Error cargando pagos',
      message: indiceFaltante
          ? 'Avisa al equipo técnico para que lo cree en Firestore.'
          : 'No pudimos obtener la lista. Inténtalo de nuevo en unos minutos.',
      extra: [
        if (indiceFaltante) ...[
          const SizedBox(height: 14),
          const _CopyableChip(text: indiceRequeridoPagos),
        ],
        if (onRetry != null) ...[
          const SizedBox(height: 16),
          SizedBox(
            width: 180,
            child: DashButton(
              key: const ValueKey('admin-pagos-reintentar'),
              label: 'Reintentar',
              height: 44,
              fontSize: 16,
              kind: DashButtonKind.secondary,
              onPressed: onRetry,
            ),
          ),
        ],
      ],
    );
  }
}

class _CopyableChip extends StatelessWidget {
  final String text;

  const _CopyableChip({required this.text});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const ValueKey('admin-pagos-copiar-indice'),
      behavior: HitTestBehavior.opaque,
      onTap: () async {
        await Clipboard.setData(ClipboardData(text: text));
        if (!context.mounted) return;
        showAdminPagosSnack(
          ScaffoldMessenger.of(context),
          'Detalle copiado',
          AdminPagosSnackTone.success,
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: AdminTone.amber.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AdminTone.amber.base.withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                text,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.white,
                  height: 1.3,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.copy_rounded, size: 16, color: AdminTone.amber.text),
          ],
        ),
      ),
    );
  }
}

class _StateMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final List<Widget> extra;

  const _StateMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.extra = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: DashColors.surface,
              border: Border.all(color: DashColors.line),
            ),
            child: Icon(icon, size: 28, color: DashColors.muted),
          ),
          const SizedBox(height: 16),
          Text(
            title.toUpperCase(),
            textAlign: TextAlign.center,
            style: dashDisplay(size: 22, letterSpacing: 0.8, height: 1.1),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: DashColors.muted),
          ),
          ...extra,
        ],
      ),
    );
  }
}

/// Capa que bloquea la pantalla mientras se aprueba o rechaza un pago.
class AdminPagosProcessingOverlay extends StatelessWidget {
  const AdminPagosProcessingOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Container(
        key: const ValueKey('admin-pagos-procesando'),
        color: Colors.black.withValues(alpha: 0.7),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: DashColors.orange),
              SizedBox(height: 16),
              Text(
                'Procesando...',
                style: TextStyle(color: Colors.white, fontSize: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum AdminPagosSnackTone {
  success(DashColors.green),
  error(DashColors.red),
  warning(Color(0xFFF59E0B));

  final Color color;

  const AdminPagosSnackTone(this.color);
}

/// Snackbar flotante del panel de pagos (mismos textos de siempre).
void showAdminPagosSnack(
  ScaffoldMessengerState messenger,
  String text,
  AdminPagosSnackTone tone, {
  IconData? icon,
  Duration duration = const Duration(seconds: 4),
}) {
  messenger.showSnackBar(
    SnackBar(
      backgroundColor: tone.color,
      behavior: SnackBarBehavior.floating,
      duration: duration,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      content: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Selector segmentado de la pantalla de pagos. Mismo aspecto que
/// [DashSegmented], pero cada segmento reparte el ancho según su texto: con
/// "Pendientes · 2" el reparto en tercios iguales de [DashSegmented] no
/// alcanza en 375 pt (necesita 118 px y hay 110) y el texto se partiría en
/// dos líneas.
class AdminPagosSegmented extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final EdgeInsetsGeometry margin;

  const AdminPagosSegmented({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.margin = const EdgeInsets.fromLTRB(18, 14, 18, 0),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: Container(
        height: 48,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: DashColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: DashColors.line),
        ),
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              Expanded(
                flex: labels[i].length + 4,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: i == index
                          ? DashColors.orange
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: i == index
                          ? [
                              BoxShadow(
                                color: DashColors.orange.withValues(
                                  alpha: 0.35,
                                ),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ]
                          : null,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        labels[i].toUpperCase(),
                        maxLines: 1,
                        style: dashDisplay(
                          size: 16,
                          weight: FontWeight.w700,
                          color: i == index ? Colors.white : DashColors.muted,
                          letterSpacing: 2.2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
