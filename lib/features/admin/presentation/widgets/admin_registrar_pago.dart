import 'package:flutter/material.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_format.dart';
import '../../../../core/ui/dash_style.dart';
import '../../../dashboard/presentation/widgets/pagos_logic.dart';
import '../../../dashboard/presentation/widgets/pagos_medio_tile.dart';
import '../../../dashboard/presentation/widgets/pagos_payment_sheet.dart'
    show PagosLineaTotal, PagosPlanCard, PagosTotalResumen;
import '../../../payments/membership.dart';
import '../../../payments/models/payment.dart';
import '../../../plans/models/plan.dart';
import 'admin_historial_widgets.dart' show AdminTone, AdminToneChip;

/// Membresía de un alumno tal como está en su cuenta.
class MembresiaAlumno {
  final String estado;
  final String? plan;
  final DateTime? vence;

  const MembresiaAlumno({required this.estado, this.plan, this.vence});
}

/// Membresía del alumno en su ficha, con el botón para registrar un pago.
/// Solo la ven los dueños.
class AdminMembresiaCard extends StatelessWidget {
  final MembresiaAlumno membresia;
  final DateTime? ahora;
  final VoidCallback onRegistrarPago;

  const AdminMembresiaCard({
    super.key,
    required this.membresia,
    this.ahora,
    required this.onRegistrarPago,
  });

  (String, AdminTone, String) _resumen() {
    final vence = membresia.vence;
    final plan = membresia.plan ?? 'Sin plan';
    final hoy = ahora ?? DateTime.now();
    if (membresiaVencida(membresia.estado, vence, hoy)) {
      return (
        'Vencida',
        AdminTone.red,
        vence == null ? plan : '$plan · venció el ${formatFechaPago(vence)}',
      );
    }
    if (membresia.estado == 'pending') {
      return ('En revisión', AdminTone.amber, 'Tiene un pago por revisar');
    }
    if (membresia.estado == 'active') {
      return vence == null
          ? (
              'Sin mensualidad',
              AdminTone.gray,
              'Entrena con acceso libre. Al registrar su pago empieza a '
                  'correr la mensualidad.',
            )
          : (
              'Al día',
              AdminTone.green,
              '$plan · hasta el ${formatFechaPago(vence)}',
            );
    }
    return ('Sin matrícula', AdminTone.gray, 'Todavía no registra pagos');
  }

  @override
  Widget build(BuildContext context) {
    final (etiqueta, tono, detalle) = _resumen();
    return DashCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: DashLabel('Membresía')),
              AdminToneChip(label: etiqueta, tone: tono, compact: true),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            detalle,
            style: TextStyle(
              fontSize: 14,
              height: 1.35,
              color: Colors.white.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(height: 14),
          DashButton(
            label: 'Registrar pago',
            icon: Icons.payments_rounded,
            height: 48,
            fontSize: 17,
            onPressed: onRegistrarPago,
          ),
        ],
      ),
    );
  }
}

/// Lo que el dueño eligió al registrar un pago.
class PagoRecibido {
  final Plan plan;
  final PaymentMethod medio;
  final bool conMatricula;

  const PagoRecibido({
    required this.plan,
    required this.medio,
    required this.conMatricula,
  });
}

/// Hoja "Registrar pago": plan, medio y, si corresponde, matrícula. Al
/// confirmar el alumno queda activo de inmediato.
class AdminRegistrarPagoSheet extends StatefulWidget {
  final String alumno;
  final MembresiaAlumno membresia;
  final Stream<List<Plan>> planes;
  final Future<double?> Function() precioMatricula;

  /// Guarda el pago. Si lanza, la hoja sigue abierta con el mensaje.
  final Future<void> Function(PagoRecibido pago) onRegistrar;
  final DateTime? ahora;

  const AdminRegistrarPagoSheet({
    super.key,
    required this.alumno,
    required this.membresia,
    required this.planes,
    required this.precioMatricula,
    required this.onRegistrar,
    this.ahora,
  });

  @override
  State<AdminRegistrarPagoSheet> createState() =>
      _AdminRegistrarPagoSheetState();
}

class _AdminRegistrarPagoSheetState extends State<AdminRegistrarPagoSheet> {
  static const _medios = [
    (PaymentMethod.cash, Icons.payments_outlined),
    (PaymentMethod.transfer, Icons.account_balance_outlined),
    (PaymentMethod.pos, Icons.credit_card_rounded),
  ];

  Plan? _plan;
  PaymentMethod? _medio;
  bool _conMatricula = false;
  double? _precioMatricula;
  bool _guardando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarPrecio();
  }

  Future<void> _cargarPrecio() async {
    final precio = await widget.precioMatricula();
    if (mounted) setState(() => _precioMatricula = precio);
  }

  Future<void> _registrar() async {
    final plan = _plan;
    final medio = _medio;
    if (_guardando) return;
    if (plan == null || medio == null) {
      setState(
        () => _error = plan == null
            ? 'Elige el plan que pagó.'
            : 'Elige cómo te pagó.',
      );
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await widget.onRegistrar(
        PagoRecibido(plan: plan, medio: medio, conMatricula: _conMatricula),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = limpiarMensajeError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    final precio = _precioMatricula;
    final error = _error;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'REGISTRAR PAGO',
          style: dashDisplay(size: 28, letterSpacing: 0.8, height: 1.05),
        ),
        const SizedBox(height: 4),
        Text(
          widget.alumno,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 14, color: DashColors.muted),
        ),
        const SizedBox(height: 18),
        const DashLabel('Plan'),
        const SizedBox(height: 9),
        _planes(),
        const SizedBox(height: 10),
        const DashLabel('Cómo te pagó'),
        const SizedBox(height: 9),
        Row(
          children: [
            for (final (medio, icono) in _medios) ...[
              if (medio != _medios.first.$1) const SizedBox(width: 8),
              Expanded(
                child: MedioDePagoTile(
                  medio: medio,
                  icono: icono,
                  elegido: _medio == medio,
                  onTap: () => setState(() {
                    _medio = medio;
                    _error = null;
                  }),
                ),
              ),
            ],
          ],
        ),
        if (precio != null && precio > 0) ...[
          const SizedBox(height: 14),
          _MatriculaSwitch(
            precio: precio,
            activa: _conMatricula,
            onChanged: (v) => setState(() => _conMatricula = v),
          ),
        ],
        if (plan != null) ...[
          const SizedBox(height: 16),
          PagosTotalResumen(
            lineas: [
              if (_conMatricula) PagosLineaTotal('Matrícula', precio ?? 0),
              if (_conMatricula) PagosLineaTotal(plan.name, plan.price),
            ],
            total: plan.price + (_conMatricula ? precio ?? 0 : 0),
          ),
          const SizedBox(height: 6),
          Text(
            'Queda activo hasta el '
            '${formatFechaPago(vencimientoAlPagar(status: widget.membresia.estado, vence: widget.membresia.vence, ahora: widget.ahora ?? DateTime.now(), dias: plan.durationDays))}.',
            style: const TextStyle(fontSize: 14, color: Color(0xFF34D399)),
          ),
        ],
        if (error != null) ...[
          const SizedBox(height: 14),
          Semantics(
            liveRegion: true,
            child: Text(
              error,
              style: const TextStyle(
                fontSize: 14,
                height: 1.3,
                color: Color(0xFFF87171),
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        DashButton(
          label: 'Registrar pago',
          icon: Icons.check_rounded,
          kind: DashButtonKind.success,
          height: 54,
          fontSize: 19,
          loading: _guardando,
          onPressed: _registrar,
        ),
      ],
    );
  }

  Widget _planes() => StreamBuilder<List<Plan>>(
    stream: widget.planes,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Text(
          'No pudimos cargar los planes. Cierra e inténtalo de nuevo.',
          style: TextStyle(color: AdminTone.red.text),
        );
      }
      final planes = snapshot.data;
      if (planes == null) {
        return const Padding(
          padding: EdgeInsets.all(24),
          child: Center(
            child: CircularProgressIndicator(color: DashColors.orange),
          ),
        );
      }
      return Column(
        children: [
          for (final plan in planes) ...[
            PagosPlanCard(
              plan: plan,
              seleccionado: _plan?.id == plan.id,
              onTap: () => setState(() {
                _plan = plan;
                _error = null;
              }),
            ),
            const SizedBox(height: 9),
          ],
        ],
      );
    },
  );
}

class _MatriculaSwitch extends StatelessWidget {
  final double precio;
  final bool activa;
  final ValueChanged<bool> onChanged;

  const _MatriculaSwitch({
    required this.precio,
    required this.activa,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!activa),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'También pagó la matrícula (${formatClp(precio)})',
                style: const TextStyle(fontSize: 15, color: Colors.white),
              ),
            ),
            Switch(
              value: activa,
              activeTrackColor: DashColors.orange,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}
