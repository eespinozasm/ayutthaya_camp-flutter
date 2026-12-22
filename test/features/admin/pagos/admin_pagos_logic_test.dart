import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_pagos_logic.dart';
import 'package:ayutthaya_camp/features/payments/models/payment.dart';

Payment _pago({
  PaymentType type = PaymentType.monthly,
  double amount = 45000,
  String plan = 'Mensual',
  DateTime? reviewedAt,
  String? reason,
  String userName = 'Valentina Soto',
  String receiptUrl = 'https://example.com/a.jpg',
}) {
  return Payment(
    id: 'p1',
    userId: 'u1',
    userName: userName,
    userEmail: 'valentina@example.com',
    type: type,
    amount: amount,
    plan: plan,
    paymentDate: DateTime(2026, 12, 21),
    receiptUrl: receiptUrl,
    reviewedAt: reviewedAt,
    rejectionReason: reason,
    createdAt: DateTime(2026, 12, 21),
  );
}

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  group('segmentos', () {
    test('el conteo solo aparece en Pendientes y si es mayor a cero', () {
      expect(etiquetasSegmentos(0), ['Pendientes', 'Aprobados', 'Rechazados']);
      expect(etiquetasSegmentos(2), [
        'Pendientes · 2',
        'Aprobados',
        'Rechazados',
      ]);
    });

    test('el orden coincide con el del enum', () {
      expect(AdminPagosTab.values.map((t) => t.label), etiquetasSegmentos(0));
    });

    test('cada pestaña tiene su texto de estado vacío', () {
      expect(AdminPagosTab.pendientes.tituloVacio, 'No hay pagos pendientes');
      expect(AdminPagosTab.aprobados.tituloVacio, 'No hay pagos aprobados');
      expect(AdminPagosTab.rechazados.tituloVacio, 'No hay pagos rechazados');
    });
  });

  group('textos del pago', () {
    test('tipoDePago', () {
      expect(tipoDePago(PaymentType.enrollment), 'Matrícula');
      expect(tipoDePago(PaymentType.monthly), 'Mensualidad');
    });

    test('planDePago antepone Plan salvo que ya lo tenga', () {
      expect(planDePago('Mensual'), 'Plan Mensual');
      expect(planDePago('  Ilimitado '), 'Plan Ilimitado');
      expect(planDePago('Plan Full'), 'Plan Full');
      expect(planDePago('plan básico'), 'plan básico');
      expect(planDePago(''), 'Plan');
    });

    test('fechas en español', () {
      expect(fechaCortaPago(DateTime(2026, 12, 21)), '21 dic');
      expect(fechaCompletaPago(DateTime(2026, 12, 9)), '09 dic 2026');
    });

    test('resumenDelPago usa el monto con separador de miles', () {
      expect(
        resumenDelPago(_pago(type: PaymentType.enrollment, amount: 25000)),
        'pago de Matrícula por \$25.000 de Valentina Soto',
      );
      expect(
        resumenDelPago(_pago(amount: 1250000)),
        'pago de Mensualidad por \$1.250.000 de Valentina Soto',
      );
    });
  });

  group('lineaRevision / motivoDeRechazo', () {
    test('pendientes no tienen línea de revisión', () {
      expect(lineaRevision(_pago(), AdminPagosTab.pendientes), isNull);
    });

    test('aprobados: fecha si existe, nada si no', () {
      final con = _pago(reviewedAt: DateTime(2026, 12, 22));
      expect(
        lineaRevision(con, AdminPagosTab.aprobados),
        'Aprobado: 22 dic 2026',
      );
      expect(lineaRevision(_pago(), AdminPagosTab.aprobados), isNull);
    });

    test('rechazados: fecha o guion', () {
      final con = _pago(reviewedAt: DateTime(2026, 12, 22));
      expect(
        lineaRevision(con, AdminPagosTab.rechazados),
        'Rechazado: 22 dic 2026',
      );
      expect(lineaRevision(_pago(), AdminPagosTab.rechazados), 'Rechazado: -');
    });

    test('motivoDeRechazo ignora vacíos', () {
      expect(
        motivoDeRechazo(_pago(reason: 'Comprobante ilegible')),
        'Motivo: Comprobante ilegible',
      );
      expect(motivoDeRechazo(_pago(reason: '   ')), isNull);
      expect(motivoDeRechazo(_pago()), isNull);
    });
  });

  group('errores y comprobantes', () {
    test('detecta errores de índice faltante', () {
      expect(
        esErrorDeIndice(Exception('The query requires an index. You can...')),
        isTrue,
      );
      expect(
        esErrorDeIndice(
          Exception(
            '[cloud_firestore/failed-precondition] FAILED_PRECONDITION',
          ),
        ),
        isTrue,
      );
      expect(esErrorDeIndice(Exception('permission-denied')), isFalse);
    });

    test('tipoDeComprobante', () {
      expect(
        tipoDeComprobante('pending_upload'),
        TipoComprobante.pendienteDeSubida,
      );
      expect(
        tipoDeComprobante('https://x.com/receipts/a.PDF?alt=media'),
        TipoComprobante.pdf,
      );
      expect(tipoDeComprobante('https://x.com/a.jpg'), TipoComprobante.imagen);
      expect(tipoDeComprobante(''), TipoComprobante.imagen);
    });
  });
}
