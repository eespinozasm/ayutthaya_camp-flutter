import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/pagos_flags.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/pagos_logic.dart';
import 'package:ayutthaya_camp/features/payments/models/payment.dart';
import 'package:ayutthaya_camp/features/plans/models/plan.dart';

Payment _pago({
  PaymentType type = PaymentType.monthly,
  PaymentStatus status = PaymentStatus.approved,
  double amount = 45000,
  String plan = 'Plan Ilimitado',
  String? enrollmentPlan,
  String? motivo,
  DateTime? fecha,
}) {
  return Payment(
    id: 'p',
    userId: 'u1',
    userName: 'Ana',
    userEmail: 'ana@test.cl',
    type: type,
    amount: amount,
    plan: plan,
    enrollmentPlan: enrollmentPlan,
    paymentDate: fecha ?? DateTime(2026, 12, 8),
    receiptUrl: 'https://x/y.jpg',
    status: status,
    rejectionReason: motivo,
    createdAt: DateTime(2026, 12, 8),
  );
}

Plan _plan({
  String name = 'Plan Ilimitado',
  double price = 45000,
  int days = 30,
  int? clases,
  String description = '',
  String? id = 'plan1',
}) {
  return Plan(
    id: id,
    name: name,
    price: price,
    durationDays: days,
    description: description,
    classesPerMonth: clases,
    createdAt: DateTime(2026, 1, 1),
  );
}

void main() {
  test(
    'Webpay está deshabilitado hasta completar el trámite con Transbank',
    () {
      expect(kWebpayHabilitado, isFalse);
    },
  );

  group('limpiarMensajeError', () {
    test('quita el prefijo Exception: simple', () {
      expect(
        limpiarMensajeError('Exception: Pago no encontrado'),
        'Pago no encontrado',
      );
    });

    test('quita los prefijos anidados', () {
      expect(
        limpiarMensajeError(
          'Exception: Error al crear pago: Exception: Se requiere un archivo',
        ),
        'Error al crear pago: Se requiere un archivo',
      );
    });

    test('acepta objetos, null y textos sin prefijo', () {
      expect(limpiarMensajeError(Exception('boom')), 'boom');
      expect(limpiarMensajeError(null), '');
      expect(limpiarMensajeError('Sin conexión'), 'Sin conexión');
    });
  });

  group('membresía', () {
    test('estadoMembresia: pending y cualquier otro valor son pendiente', () {
      expect(estadoMembresia('active'), PagosEstadoMembresia.activa);
      expect(estadoMembresia('expired'), PagosEstadoMembresia.vencida);
      expect(estadoMembresia('inactive'), PagosEstadoMembresia.vencida);
      expect(estadoMembresia('pending'), PagosEstadoMembresia.pendiente);
      expect(estadoMembresia('frozen'), PagosEstadoMembresia.pendiente);
      expect(etiquetaEstadoMembresia(PagosEstadoMembresia.activa), 'Activa');
      expect(etiquetaEstadoMembresia(PagosEstadoMembresia.vencida), 'Vencida');
      expect(
        etiquetaEstadoMembresia(PagosEstadoMembresia.pendiente),
        'Pendiente',
      );
    });

    test('estaMatriculado: todo salvo none', () {
      expect(estaMatriculado('none'), isFalse);
      for (final s in ['pending', 'active', 'expired', 'frozen']) {
        expect(estaMatriculado(s), isTrue, reason: s);
      }
    });

    test('diasParaVencer trunca a días enteros y sin fecha vale 0', () {
      final ahora = DateTime(2026, 12, 21, 10);
      expect(diasParaVencer(null, ahora: ahora), 0);
      expect(diasParaVencer(DateTime(2027, 1, 8, 10), ahora: ahora), 18);
      expect(diasParaVencer(DateTime(2027, 1, 8, 9), ahora: ahora), 17);
      expect(diasParaVencer(DateTime(2026, 12, 21, 18), ahora: ahora), 0);
      expect(diasParaVencer(DateTime(2026, 12, 19, 10), ahora: ahora), -2);
    });

    test('vencimientoCercano cubre de 1 a 7 días', () {
      expect(vencimientoCercano(0), isFalse);
      expect(vencimientoCercano(1), isTrue);
      expect(vencimientoCercano(7), isTrue);
      expect(vencimientoCercano(8), isFalse);
      expect(vencimientoCercano(-3), isFalse);
    });

    test('textoVencimientoCercano singulariza un día', () {
      expect(textoVencimientoCercano(1), 'Tu membresía vence en 1 día');
      expect(textoVencimientoCercano(5), 'Tu membresía vence en 5 días');
    });

    test('anillo: denominador 30 salvo planes largos', () {
      expect(cicloDelAnillo(0), 30);
      expect(cicloDelAnillo(18), 30);
      expect(cicloDelAnillo(30), 30);
      expect(cicloDelAnillo(31), 90);
      expect(cicloDelAnillo(120), 180);
      expect(cicloDelAnillo(300), 365);
      expect(cicloDelAnillo(400), 400);

      expect(progresoAnillo(18), closeTo(0.6, 1e-9));
      expect(progresoAnillo(30), 1);
      expect(progresoAnillo(0), 0);
      expect(progresoAnillo(-4), 0);
      expect(progresoAnillo(45), closeTo(0.5, 1e-9));
    });
  });

  group('accionDePago', () {
    test('con un pago por confirmar se espera, sea cual sea el estado', () {
      for (final s in ['none', 'pending', 'active', 'expired']) {
        expect(
          accionDePago(status: s, dias: 0, pagoPorConfirmar: true),
          PagosAccion.enRevision,
          reason: s,
        );
      }
      expect(tipoDeAccion(PagosAccion.enRevision), isNull);
    });

    test('se puede renovar desde 7 días antes', () {
      expect(accionDePago(status: 'active', dias: 8), PagosAccion.vigente);
      expect(
        accionDePago(status: 'active', dias: 7),
        PagosAccion.pagarMensualidad,
      );
    });

    test('inactive (vencida por fecha) puede pagar', () {
      expect(
        accionDePago(status: 'inactive', dias: -3),
        PagosAccion.pagarMensualidad,
      );
    });

    test('sin matrícula: matricularse, con o sin fecha', () {
      expect(accionDePago(status: 'none', dias: 0), PagosAccion.matricularse);
      expect(accionDePago(status: 'none', dias: 20), PagosAccion.matricularse);
    });

    test('activa con días por delante: vigente (deshabilitado)', () {
      expect(accionDePago(status: 'active', dias: 18), PagosAccion.vigente);
    });

    test('activa sin días restantes: se puede pagar', () {
      expect(
        accionDePago(status: 'active', dias: 0),
        PagosAccion.pagarMensualidad,
      );
      expect(
        accionDePago(status: 'active', dias: -2),
        PagosAccion.pagarMensualidad,
      );
    });

    test('vencida: se puede pagar aunque la fecha sea futura', () {
      expect(
        accionDePago(status: 'expired', dias: 5),
        PagosAccion.pagarMensualidad,
      );
    });

    test('pending sin fecha de vencimiento (0 días) deja pagar mensualidad: '
        'comportamiento actual que se conserva', () {
      expect(
        accionDePago(
          status: 'pending',
          dias: diasParaVencer(null, ahora: DateTime(2026)),
        ),
        PagosAccion.pagarMensualidad,
      );
    });

    test('tipoDeAccion', () {
      expect(tipoDeAccion(PagosAccion.matricularse), PaymentType.enrollment);
      expect(tipoDeAccion(PagosAccion.pagarMensualidad), PaymentType.monthly);
      expect(tipoDeAccion(PagosAccion.vigente), isNull);
    });
  });

  group('montoSugerido', () {
    test('es el último pago mensual aprobado, sin depender del orden', () {
      final pagos = [
        _pago(amount: 30000, fecha: DateTime(2026, 10, 8)),
        _pago(amount: 45000, fecha: DateTime(2026, 12, 8)),
        _pago(amount: 35000, fecha: DateTime(2026, 11, 8)),
      ];
      expect(montoSugerido(pagos), 45000);
    });

    test('ignora matrículas, pendientes y rechazados', () {
      final pagos = [
        _pago(type: PaymentType.enrollment, amount: 25000),
        _pago(status: PaymentStatus.pending, amount: 50000),
        _pago(status: PaymentStatus.rejected, amount: 60000),
      ];
      expect(montoSugerido(pagos), isNull);
      expect(montoSugerido(const []), isNull);
    });
  });

  group('hoja de pago', () {
    test('títulos y etiquetas', () {
      expect(tituloHojaPago(PaymentType.monthly), 'Pagar mensualidad');
      expect(tituloHojaPago(PaymentType.enrollment), 'Matrícula');
      expect(etiquetaTipoPago(PaymentType.monthly), 'Mensualidad');
      expect(etiquetaTipoPago(PaymentType.enrollment), 'Matrícula');
    });

    test('detallePlan: ilimitado, con cupo y singular', () {
      expect(detallePlan(_plan()), 'Todas las clases · 30 días');
      expect(detallePlan(_plan(clases: 12)), '12 clases al mes · 30 días');
      expect(detallePlan(_plan(clases: 1, days: 1)), '1 clase al mes · 1 día');
      expect(detallePlan(_plan(days: 90)), 'Todas las clases · 90 días');
    });

    test('clavePlan usa el id y, sin id, el nombre', () {
      expect(clavePlan(_plan(id: 'abc')), 'abc');
      expect(clavePlan(_plan(id: null, name: 'Solo nombre')), 'Solo nombre');
    });

    test('totalAPagar: mensualidad = plan; matrícula = matrícula + plan', () {
      final plan = _plan(price: 45000);
      expect(totalAPagar(tipo: PaymentType.monthly, plan: plan), 45000);
      // La matrícula no se suma a una mensualidad aunque se informe.
      expect(
        totalAPagar(
          tipo: PaymentType.monthly,
          precioMatricula: 25000,
          plan: plan,
        ),
        45000,
      );
      expect(
        totalAPagar(
          tipo: PaymentType.enrollment,
          precioMatricula: 25000,
          plan: plan,
        ),
        70000,
      );
      // Sin plan elegido, solo la matrícula (como el monto inicial de antes).
      expect(
        totalAPagar(tipo: PaymentType.enrollment, precioMatricula: 25000),
        25000,
      );
    });

    test('totalAPagar redondea al peso como toStringAsFixed(0)', () {
      expect(
        totalAPagar(tipo: PaymentType.monthly, plan: _plan(price: 45000.4)),
        45000,
      );
      expect(
        totalAPagar(tipo: PaymentType.monthly, plan: _plan(price: 45000.5)),
        45001,
      );
    });
  });

  group('historial', () {
    test('etiquetas de estado', () {
      expect(etiquetaEstadoPago(PaymentStatus.approved), 'Aprobado');
      expect(etiquetaEstadoPago(PaymentStatus.pending), 'Pendiente');
      expect(etiquetaEstadoPago(PaymentStatus.rejected), 'Rechazado');
      expect(etiquetaEstadoPago(PaymentStatus.failed), 'Con problemas');
    });

    test('motivo solo para rechazados con motivo informado', () {
      expect(
        textoMotivoRechazo(
          _pago(status: PaymentStatus.rejected, motivo: 'Monto incorrecto'),
        ),
        'Motivo: Monto incorrecto',
      );
      expect(textoMotivoRechazo(_pago(status: PaymentStatus.rejected)), isNull);
      expect(
        textoMotivoRechazo(_pago(status: PaymentStatus.rejected, motivo: '  ')),
        isNull,
      );
      expect(
        textoMotivoRechazo(
          _pago(status: PaymentStatus.pending, motivo: 'Algo'),
        ),
        isNull,
      );
    });

    test('planDelPago: mensualidad usa plan; matrícula, el plan elegido', () {
      expect(planDelPago(_pago(plan: 'Plan 12 clases')), 'Plan 12 clases');
      expect(
        planDelPago(
          _pago(
            type: PaymentType.enrollment,
            plan: 'Matrícula',
            enrollmentPlan: 'Plan Iniciado',
          ),
        ),
        'Plan Iniciado',
      );
      expect(
        planDelPago(_pago(type: PaymentType.enrollment, plan: 'Matrícula')),
        '',
      );
    });
  });

  group('fechas', () {
    test('formatFechaCorta: "8 ene 2027"', () {
      expect(formatFechaCorta(DateTime(2027, 1, 8)), '8 ene 2027');
      expect(formatFechaCorta(DateTime(2026, 12, 8)), '8 dic 2026');
      expect(formatFechaCorta(DateTime(2026, 11, 10)), '10 nov 2026');
      expect(formatFechaCorta(DateTime(2026, 9, 1)), '1 sep 2026');
    });

    test('formatFechaPago: "8 de enero de 2027"', () {
      expect(formatFechaPago(DateTime(2027, 1, 8)), '8 de enero de 2027');
      expect(
        formatFechaPago(DateTime(2026, 12, 21)),
        '21 de diciembre de 2026',
      );
    });
  });
}
