import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_format.dart';
import '../../../../core/ui/dash_style.dart';
import '../../../payments/models/payment.dart';
import '../../../plans/models/plan.dart';
import '../../../plans/viewmodels/plan_viewmodel.dart';
import 'pagos_logic.dart';
import 'pagos_medio_tile.dart';
import 'pagos_receipt_picker.dart';
import 'pagos_widgets.dart';

/// Datos del pago que la hoja entrega a la pantalla al enviar.
class PagoParaEnviar {
  final PaymentMethod metodo;
  final double monto;
  final DateTime fecha;

  /// Comprobante: solo en transferencias.
  final File? archivo;
  final Uint8List? bytes;
  final String? nombreArchivo;
  final String planId;

  /// Para una matrícula el pago se registra con el nombre "Matrícula" y el
  /// plan elegido viaja en [planMatricula]; en una mensualidad es el plan
  /// pagado.
  final String nombrePlan;

  /// Plan mensual elegido al matricularse: al aprobar la matrícula se asigna
  /// al alumno. Null en las mensualidades.
  final String? planMatricula;

  const PagoParaEnviar({
    this.metodo = PaymentMethod.transfer,
    required this.monto,
    required this.fecha,
    required this.archivo,
    required this.bytes,
    required this.nombreArchivo,
    required this.planId,
    required this.nombrePlan,
    required this.planMatricula,
  });
}

/// Hoja de pago: elige el plan y el medio, muestra el total y, si es una
/// transferencia, recoge el comprobante. Se abre con `showDashSheet`.
class PaymentReceiptModal extends StatefulWidget {
  final PaymentType tipo;

  /// Registra el pago. La hoja queda en "enviando" hasta que termine y se
  /// cierra sola después; los mensajes de éxito o error los muestra quien
  /// la abrió.
  final Future<void> Function(PagoParaEnviar pago) onSubmit;

  /// Solo para tests: reemplaza a galería, documento y cámara reales.
  final SelectorComprobante? selector;

  const PaymentReceiptModal({
    super.key,
    required this.tipo,
    required this.onSubmit,
    this.selector,
  });

  @override
  State<PaymentReceiptModal> createState() => _PaymentReceiptModalState();
}

class _Aviso {
  final String texto;
  final PagosTono tono;
  final bool conAjustes;

  const _Aviso(this.texto, this.tono, {this.conAjustes = false});
}

class _PaymentReceiptModalState extends State<PaymentReceiptModal> {
  late final SelectorComprobante _selector =
      widget.selector ?? SelectorComprobanteReal();

  // Se crea una sola vez: reconstruir la hoja no debe re-suscribirse (y
  // mostrar de nuevo el spinner) cada vez que se elige un plan.
  late final Stream<List<Plan>> _planesStream;

  PaymentMethod _metodo = PaymentMethod.transfer;
  DateTime _fecha = DateTime.now();
  ComprobanteElegido? _comprobante;

  String? _claveElegida;
  List<Plan>? _planes;

  double? _precioMatricula;
  bool _cargandoMatricula = false;

  bool _enviando = false;
  _Aviso? _aviso;

  bool get _esMatricula => widget.tipo == PaymentType.enrollment;
  bool get _porTransferencia => _metodo == PaymentMethod.transfer;

  /// Plan elegido según la última lista recibida: así el precio y el envío
  /// siempre usan el dato vigente.
  Plan? get _planElegido {
    final clave = _claveElegida;
    final planes = _planes;
    if (clave == null || planes == null) return null;
    for (final plan in planes) {
      if (clavePlan(plan) == clave) return plan;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    final planVM = context.read<PlanViewModel>();
    _planesStream = planVM.getActivePlans();
    if (_esMatricula) {
      _cargandoMatricula = true;
      _cargarPrecioMatricula(planVM);
    }
  }

  Future<void> _cargarPrecioMatricula(PlanViewModel planVM) async {
    try {
      final precio = await planVM.getRegistrationPrice();
      if (!mounted) return;
      setState(() {
        _precioMatricula = precio;
        _cargandoMatricula = false;
      });
    } catch (e) {
      debugPrint('Error al cargar precio de matrícula: $e');
      if (!mounted) return;
      setState(() => _cargandoMatricula = false);
    }
  }

  void _elegirPlan(Plan plan) {
    debugPrint('Plan seleccionado: ${plan.name} - \$${plan.price}');
    setState(() {
      _claveElegida = clavePlan(plan);
      _aviso = null;
    });
  }

  Future<void> _elegirFecha() async {
    final fecha = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: DashColors.orange,
              onPrimary: Colors.white,
              surface: Color(0xFF2A2A2A),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (fecha != null && mounted) setState(() => _fecha = fecha);
  }

  Future<void> _elegirComprobante(
    Future<ResultadoSeleccion> Function() abrir,
  ) async {
    final resultado = await abrir();
    if (!mounted) return;
    setState(() {
      if (resultado.comprobante != null) {
        _comprobante = resultado.comprobante;
        _aviso = null;
      } else if (resultado.aviso != null) {
        _aviso = _Aviso(
          resultado.aviso!,
          resultado.ofrecerAjustes ? PagosTono.naranja : PagosTono.rojo,
          conAjustes: resultado.ofrecerAjustes,
        );
      }
    });
  }

  void _quitarComprobante() => setState(() => _comprobante = null);

  Future<void> _enviar() async {
    // Prevenir doble envío
    if (_enviando) {
      debugPrint('⚠️ Envío ya en proceso, ignorando clic adicional');
      return;
    }

    // Tanto Matrícula como Mensualidad requieren un plan elegido. En
    // matrícula es lo que arranca tu plan mensual el mismo día que se
    // aprueba; en mensualidad es lo que estás pagando.
    final plan = _planElegido;
    if (plan == null) {
      setState(
        () => _aviso = const _Aviso(
          'Por favor selecciona un plan',
          PagosTono.naranja,
        ),
      );
      return;
    }

    final comprobante = _porTransferencia ? _comprobante : null;
    if (_porTransferencia && comprobante == null) {
      setState(
        () => _aviso = const _Aviso(
          'Por favor selecciona un comprobante',
          PagosTono.naranja,
        ),
      );
      return;
    }

    setState(() {
      _enviando = true;
      _aviso = null;
    });
    debugPrint('✅ Iniciando envío de comprobante');

    // Para matrícula seguimos pasando 'Matrícula' como `plan` (es el label
    // del pago que ven los admins en la lista). El plan elegido va en el
    // campo `enrollmentPlan`, que se usa para asignar planName y
    // classesPerMonth al alumno al aprobar.
    final pago = PagoParaEnviar(
      metodo: _metodo,
      monto: totalAPagar(
        tipo: widget.tipo,
        precioMatricula: _precioMatricula,
        plan: plan,
      ),
      fecha: _porTransferencia ? _fecha : DateTime.now(),
      archivo: comprobante?.file,
      bytes: comprobante?.bytes,
      nombreArchivo: comprobante?.nombre,
      planId: clavePlan(plan),
      nombrePlan: _esMatricula ? 'Matrícula' : plan.name,
      planMatricula: _esMatricula ? plan.name : null,
    );

    try {
      await widget.onSubmit(pago);
    } catch (e, stack) {
      debugPrint('❌ Error al enviar el comprobante: $e');
      debugPrint('StackTrace: $stack');
      if (!mounted) return;
      setState(() {
        _enviando = false;
        _aviso = _Aviso('Error: ${limpiarMensajeError(e)}', PagosTono.rojo);
      });
      return;
    }

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                tituloHojaPago(widget.tipo).toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: dashDisplay(size: 30, letterSpacing: 0.9),
              ),
            ),
            DashRoundButton(
              icon: Icons.close_rounded,
              tooltip: 'Cerrar',
              onTap: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const DashLabel('Elige tu plan'),
        const SizedBox(height: 9),
        _buildPlanes(),
        const SizedBox(height: 16),
        const DashLabel('Cómo vas a pagar'),
        const SizedBox(height: 9),
        Row(
          children: [
            Expanded(
              child: MedioDePagoTile(
                medio: PaymentMethod.transfer,
                icono: Icons.account_balance_outlined,
                elegido: _porTransferencia,
                onTap: () => _elegirMetodo(PaymentMethod.transfer),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: MedioDePagoTile(
                medio: PaymentMethod.cash,
                icono: Icons.payments_outlined,
                elegido: !_porTransferencia,
                onTap: () => _elegirMetodo(PaymentMethod.cash),
              ),
            ),
            const SizedBox(width: 8),
            // Webpay todavía no existe (trámite con Transbank pendiente): se
            // muestra apagado para que se vea dónde va a quedar.
            const Expanded(
              child: MedioDePagoTile(
                medio: PaymentMethod.webpay,
                icono: Icons.credit_card_rounded,
                elegido: false,
                nota: 'Pronto',
                onTap: null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_porTransferencia)
          ..._datosTransferencia()
        else
          _CajaMensaje(
            child: Text(
              'Avisa aquí y paga en el gimnasio. Tu membresía se activa '
              'cuando confirmen que recibieron el dinero.',
              style: TextStyle(
                fontSize: 14,
                height: 1.35,
                color: Colors.white.withValues(alpha: 0.8),
              ),
            ),
          ),
        if (_aviso != null) ...[
          const SizedBox(height: 14),
          _AvisoCaja(aviso: _aviso!, onAjustes: _selector.abrirAjustes),
        ],
        const SizedBox(height: 18),
        DashButton(
          label: _porTransferencia
              ? 'Enviar comprobante'
              : 'Pagaré en efectivo',
          icon: _porTransferencia ? Icons.send_rounded : Icons.check_rounded,
          height: 54,
          fontSize: 19,
          loading: _enviando,
          onPressed: _enviar,
        ),
      ],
    );
  }

  void _elegirMetodo(PaymentMethod metodo) => setState(() {
    _metodo = metodo;
    _aviso = null;
  });

  List<Widget> _datosTransferencia() => [
    _CampoFecha(fecha: _fecha, onTap: _elegirFecha),
    const SizedBox(height: 18),
    const DashLabel('Comprobante'),
    const SizedBox(height: 9),
    if (_comprobante == null)
      Row(
        children: [
          Expanded(
            child: _FuenteTile(
              icono: Icons.photo_library_outlined,
              etiqueta: 'Galería',
              onTap: () => _elegirComprobante(_selector.galeria),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _FuenteTile(
              icono: Icons.description_outlined,
              etiqueta: 'Documento',
              onTap: () => _elegirComprobante(_selector.documento),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _FuenteTile(
              icono: Icons.photo_camera_outlined,
              etiqueta: 'Cámara',
              onTap: () => _elegirComprobante(_selector.camara),
            ),
          ),
        ],
      )
    else ...[
      PagosComprobantePreview(comprobante: _comprobante!),
      const SizedBox(height: 10),
      DashButton(
        label: 'Eliminar archivo',
        icon: Icons.delete_outline_rounded,
        kind: DashButtonKind.danger,
        height: 44,
        fontSize: 15,
        onPressed: _enviando ? null : _quitarComprobante,
      ),
    ],
  ];

  Widget _buildPlanes() {
    // Matrícula: primero hace falta el precio de la matrícula.
    if (_esMatricula) {
      if (_cargandoMatricula) {
        return const _CajaMensaje(
          child: Row(
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  color: DashColors.orange,
                  strokeWidth: 2,
                ),
              ),
              SizedBox(width: 16),
              Text(
                'Cargando información...',
                style: TextStyle(color: Colors.white70),
              ),
            ],
          ),
        );
      }
      if (_precioMatricula == null) {
        return _CajaMensaje(
          tono: PagosTono.rojo,
          child: const Row(
            children: [
              Icon(Icons.error_outline_rounded, color: Color(0xFFF87171)),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Error al cargar el precio de matrícula',
                  style: TextStyle(color: Color(0xFFF87171)),
                ),
              ),
            ],
          ),
        );
      }
    }

    return StreamBuilder<List<Plan>>(
      stream: _planesStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _CajaMensaje(
            child: Center(
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  color: DashColors.orange,
                  strokeWidth: 2.6,
                ),
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          debugPrint('ERROR cargando planes: ${snapshot.error}');
          return _CajaMensaje(
            child: Text(
              'Error al cargar planes: ${limpiarMensajeError(snapshot.error)}',
              style: const TextStyle(color: Color(0xFFF87171)),
            ),
          );
        }

        if (!snapshot.hasData || snapshot.data!.isEmpty) {
          return const _CajaMensaje(
            child: Text(
              'No hay planes disponibles',
              style: TextStyle(color: Colors.white70),
            ),
          );
        }

        final planes = snapshot.data!;
        _planes = planes;
        final elegido = _planElegido;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final plan in planes) ...[
              PagosPlanCard(
                plan: plan,
                seleccionado:
                    elegido != null && clavePlan(elegido) == clavePlan(plan),
                onTap: () => _elegirPlan(plan),
              ),
              const SizedBox(height: 9),
            ],
            if (_esMatricula || elegido != null)
              PagosTotalResumen(
                lineas: [
                  if (_esMatricula)
                    PagosLineaTotal('Matrícula', _precioMatricula ?? 0),
                  if (_esMatricula && elegido != null)
                    PagosLineaTotal(elegido.name, elegido.price),
                ],
                total: totalAPagar(
                  tipo: widget.tipo,
                  precioMatricula: _precioMatricula,
                  plan: elegido,
                ),
              ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Piezas de la hoja
// ---------------------------------------------------------------------------

/// Plan elegible como tarjeta con radio: nombre, detalle y precio.
class PagosPlanCard extends StatelessWidget {
  final Plan plan;
  final bool seleccionado;
  final VoidCallback onTap;

  const PagosPlanCard({
    super.key,
    required this.plan,
    required this.seleccionado,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final descripcion = plan.description.trim();
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      checked: seleccionado,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: seleccionado
                ? DashColors.orange.withValues(alpha: 0.12)
                : const Color(0xFF232323),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: seleccionado ? DashColors.orange : DashColors.line,
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              _Radio(seleccionado: seleccionado),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.name.toUpperCase(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: dashDisplay(size: 22, letterSpacing: 1.1),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      detallePlan(plan),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: DashColors.muted),
                    ),
                    if (descripcion.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        descripcion,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.4),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(formatClp(plan.price), style: dashDisplay(size: 26)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Radio extends StatelessWidget {
  final bool seleccionado;

  const _Radio({required this.seleccionado});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: seleccionado
              ? DashColors.orange
              : Colors.white.withValues(alpha: 0.25),
          width: 2,
        ),
      ),
      child: seleccionado
          ? Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: DashColors.orange,
              ),
            )
          : null,
    );
  }
}

class PagosLineaTotal {
  final String etiqueta;
  final double monto;

  const PagosLineaTotal(this.etiqueta, this.monto);
}

/// "TOTAL A PAGAR" en grande, con el desglose (matrícula + plan) encima.
class PagosTotalResumen extends StatelessWidget {
  final List<PagosLineaTotal> lineas;
  final double total;

  const PagosTotalResumen({
    super.key,
    required this.lineas,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _LineaPunteadaPainter(),
      child: Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final linea in lineas)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        linea.etiqueta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14, color: DashColors.muted),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      formatClp(linea.monto),
                      style: TextStyle(fontSize: 14, color: DashColors.muted),
                    ),
                  ],
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: DashLabel(
                    'Total a pagar',
                    color: Colors.white.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(formatClp(total), style: dashDisplay(size: 44)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LineaPunteadaPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final pincel = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..strokeWidth = 1;
    const trazo = 5.0;
    const hueco = 4.0;
    for (var x = 0.0; x < size.width; x += trazo + hueco) {
      canvas.drawLine(
        Offset(x, 0),
        Offset((x + trazo).clamp(0, size.width), 0),
        pincel,
      );
    }
  }

  @override
  bool shouldRepaint(_LineaPunteadaPainter old) => false;
}

/// Caja neutra (o tintada) para estados de carga, error y vacío.
class _CajaMensaje extends StatelessWidget {
  final Widget child;
  final PagosTono? tono;

  const _CajaMensaje({required this.child, this.tono});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tono?.fondo ?? DashColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: tono == null
              ? DashColors.line
              : tono!.texto.withValues(alpha: 0.3),
        ),
      ),
      child: child,
    );
  }
}

class _CampoFecha extends StatelessWidget {
  final DateTime fecha;
  final VoidCallback onTap;

  const _CampoFecha({required this.fecha, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: DashColors.line),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today_rounded,
              color: DashColors.orange,
              size: 20,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'FECHA DEL PAGO',
                    style: dashDisplay(
                      size: 12,
                      weight: FontWeight.w700,
                      color: DashColors.muted,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    formatFechaPago(fecha),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: Colors.white.withValues(alpha: 0.3),
            ),
          ],
        ),
      ),
    );
  }
}

/// Botón secundario cuadrado: icono sobre la etiqueta.
class _FuenteTile extends StatelessWidget {
  final IconData icono;
  final String etiqueta;
  final VoidCallback onTap;

  const _FuenteTile({
    required this.icono,
    required this.etiqueta,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: etiqueta,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 64,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.16),
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icono,
                size: 20,
                color: Colors.white.withValues(alpha: 0.88),
              ),
              const SizedBox(height: 4),
              Text(
                etiqueta.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: dashDisplay(
                  size: 14,
                  weight: FontWeight.w700,
                  color: Colors.white.withValues(alpha: 0.88),
                  letterSpacing: 1.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Vista previa del archivo elegido: imagen o ficha de PDF.
class PagosComprobantePreview extends StatelessWidget {
  final ComprobanteElegido comprobante;

  const PagosComprobantePreview({super.key, required this.comprobante});

  @override
  Widget build(BuildContext context) {
    if (comprobante.esPdf) {
      return Container(
        height: 150,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: DashColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: DashColors.orange, width: 1.5),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.picture_as_pdf_rounded,
              size: 52,
              color: DashColors.orange,
            ),
            const SizedBox(height: 10),
            const Text(
              'Documento PDF seleccionado',
              style: TextStyle(color: Colors.white70, fontSize: 15),
            ),
            const SizedBox(height: 4),
            Text(
              comprobante.nombreVisible,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white54, fontSize: 12),
            ),
          ],
        ),
      );
    }

    final imagen = comprobante.bytes != null
        ? Image.memory(
            comprobante.bytes!,
            fit: BoxFit.cover,
            errorBuilder: _sinVista,
          )
        : Image.file(
            comprobante.file!,
            fit: BoxFit.cover,
            errorBuilder: _sinVista,
          );

    return Container(
      height: 180,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      clipBehavior: Clip.antiAlias,
      child: imagen,
    );
  }

  static Widget _sinVista(BuildContext c, Object e, StackTrace? s) => Center(
    child: Icon(
      Icons.image_not_supported_outlined,
      color: Colors.white.withValues(alpha: 0.4),
      size: 40,
    ),
  );
}

/// Aviso dentro de la hoja (los snackbars quedarían tapados por la hoja).
class _AvisoCaja extends StatelessWidget {
  final _Aviso aviso;
  final Future<void> Function() onAjustes;

  const _AvisoCaja({required this.aviso, required this.onAjustes});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: aviso.tono.fondo,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(Icons.info_outline_rounded, color: aviso.tono.texto, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              aviso.texto,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.3,
                color: aviso.tono.texto,
              ),
            ),
          ),
          if (aviso.conAjustes) ...[
            const SizedBox(width: 8),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onAjustes,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Text(
                  'ABRIR',
                  style: dashDisplay(
                    size: 15,
                    color: aviso.tono.texto,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
