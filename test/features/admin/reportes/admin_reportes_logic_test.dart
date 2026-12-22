import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_reportes_logic.dart';

void main() {
  group('reportInt (normalización num -> int)', () {
    test('int, double y num', () {
      expect(reportInt(5), 5);
      expect(reportInt(5.0), 5);
      expect(reportInt(5.6), 6);
      expect(reportInt(-2.4), -2);
      expect(reportInt(7 as num), 7);
    });

    test('NaN, infinito, null y basura devuelven el fallback', () {
      expect(reportInt(double.nan), 0);
      expect(reportInt(double.infinity), 0);
      expect(reportInt(double.negativeInfinity, fallback: 9), 9);
      expect(reportInt(null), 0);
      expect(reportInt('abc', fallback: 3), 3);
      expect(reportInt(const <int>[]), 0);
    });

    test('strings numéricos', () {
      expect(reportInt('42'), 42);
      expect(reportInt(' 12.7 '), 13);
    });
  });

  group('fractionOf / percentOf / barHeight', () {
    test('0/0 y divisiones inválidas no producen NaN', () {
      // Causa raíz del bug: (0 / 0 * 100).toInt() lanza UnsupportedError.
      expect(() => (0 / 0 * 100).toInt(), throwsUnsupportedError);
      expect(fractionOf(0, 0), 0);
      expect(percentOf(0, 0), 0);
      expect(percentOf(5, 0), 0);
      expect(percentOf(5, -3), 0);
      expect(fractionOf(double.nan, 10), 0);
      expect(percentOf(double.infinity, 10), 0);
    });

    test('valores normales', () {
      expect(percentOf(12, 30), 40);
      expect(percentOf(14, 30), 47);
      expect(fractionOf(15, 30), 0.5);
    });

    test('fractionOf acota a 0..1 y percentOf deja ver el sobrecupo', () {
      expect(fractionOf(40, 30), 1);
      expect(fractionOf(-4, 30), 0);
      expect(percentOf(40, 30), 133);
      expect(percentOf(-4, 30), 0);
    });

    test('barHeight: cero y serie vacía dejan un tope visible', () {
      expect(barHeight(0, 80, maxHeight: 84), 4);
      expect(barHeight(0, 0, maxHeight: 84), 4);
      expect(barHeight(5, 0, maxHeight: 84), 4);
      expect(barHeight(80, 80, maxHeight: 84), 84);
      expect(barHeight(40, 80, maxHeight: 84), 42);
      // Un valor diminuto no baja del tope; uno fuera de rango no se pasa.
      expect(barHeight(1, 1000, maxHeight: 84), 4);
      expect(barHeight(200, 80, maxHeight: 84), 84);
    });
  });

  group('formatos CLP', () {
    test('clpShort', () {
      expect(clpShort(0), r'$0');
      expect(clpShort(850), r'$850');
      expect(clpShort(120000), r'$120K');
      expect(clpShort(120999), r'$120K');
      expect(clpShort(850000), r'$850K');
      expect(clpShort(3200000), r'$3,2M');
      expect(clpShort(1000000), r'$1M');
      expect(clpShort(-45000), r'-$45K');
      expect(clpShort(double.nan), r'$0');
      expect(clpShort(120000.0), r'$120K');
    });

    test('formatCount agrupa miles con punto', () {
      expect(formatCount(0), '0');
      expect(formatCount(74), '74');
      expect(formatCount(1640), '1.640');
      expect(formatCount(1234567.0), '1.234.567');
      expect(formatCount(-2500), '-2.500');
      expect(formatCount(double.nan), '0');
    });

    test('clpFull usa punto como separador de miles', () {
      expect(clpFull(0), r'$0');
      expect(clpFull(999), r'$999');
      expect(clpFull(1000), r'$1.000');
      expect(clpFull(3200000), r'$3.200.000');
      expect(clpFull(-1500), r'-$1.500');
    });
  });

  group('fechas', () {
    test('weekStartOf devuelve el lunes a medianoche', () {
      // Lunes 21-dic-2026 20:03 -> el mismo lunes 00:00 (antes quedaba con
      // la hora y la consulta dejaba fuera las reservas del lunes).
      expect(
        weekStartOf(DateTime(2026, 12, 21, 20, 3)),
        DateTime(2026, 12, 21),
      );
      expect(
        weekStartOf(DateTime(2026, 12, 27, 23, 59)),
        DateTime(2026, 12, 21),
      );
      expect(weekStartOf(DateTime(2027, 1, 1, 10)), DateTime(2026, 12, 28));
    });

    test('addDays / addMonths son calendario', () {
      expect(addDays(DateTime(2026, 12, 31, 18), 1), DateTime(2027, 1, 1));
      expect(addDays(DateTime(2026, 3, 1), -1), DateTime(2026, 2, 28));
      expect(addMonths(DateTime(2026, 12, 1), 1), DateTime(2027, 1, 1));
      expect(addMonths(DateTime(2026, 1, 1), -1), DateTime(2025, 12, 1));
    });

    test('semana ISO', () {
      expect(isoWeek(DateTime(2026, 12, 21)), (year: 2026, week: 52));
      expect(isoWeek(DateTime(2026, 12, 27)), (year: 2026, week: 52));
      expect(isoWeek(DateTime(2026, 12, 28)), (year: 2026, week: 53));
      expect(isoWeek(DateTime(2027, 1, 4)), (year: 2027, week: 1));
      expect(isoWeek(DateTime(2025, 12, 29)), (year: 2026, week: 1));
    });

    test('títulos en español', () {
      expect(dailyTitle(DateTime(2026, 12, 21)), 'Lunes 21 dic');
      expect(weekTitle(DateTime(2026, 12, 21)), '21 – 27 dic');
      expect(weekTitle(DateTime(2026, 12, 28)), '28 dic – 3 ene');
      expect(weekSubtitle(DateTime(2026, 12, 21)), 'Semana 52 · 2026');
      expect(monthTitle(DateTime(2026, 12, 1)), 'Diciembre');
    });
  });

  group('MonthlyReportData', () {
    test('mes sin ingresos: desglose en cero, sin NaN', () {
      final data = MonthlyReportData.fromMap({
        'totalAsistencias': 0,
        'ingresosMensualidad': 0,
        'ingresosMatricula': 0,
        'ingresosTotal': 0,
      });
      expect(data.ingresosTotal, 0);
      expect(data.desglose.mensualidad, 0);
      expect(data.desglose.matricula, 0);
      expect(data.hayAsistencias, isFalse);
    });

    test('tipos mezclados (double/num/String) y valores límite', () {
      final data = MonthlyReportData.fromMap({
        'totalAsistencias': 1640.0,
        'promedioAsistenciaDiaria': 54.6,
        'alumnosActivos': '66',
        'alumnosNuevos': null,
        'ingresosMensualidad': 2900000.0,
        'ingresosMatricula': 300000,
        'ingresosTotal': 3200000.0,
        'tasaRetencion': double.nan,
        'clasesOcupacionPromedio': [
          {'hora': '07:00', 'ocupacion': 72.4},
          {'hora': null, 'ocupacion': 250},
          'basura',
        ],
        'diasConMasAsistencia': [
          {'dia': 'Martes', 'asistencias': 412.0},
          {'dia': 'Jueves', 'asistencias': 388},
          {'dia': 'Lunes', 'asistencias': 351},
          {'dia': 'Viernes', 'asistencias': 1},
        ],
      });
      expect(data.totalAsistencias, 1640);
      expect(data.promedioAsistenciaDiaria, 55);
      expect(data.alumnosActivos, 66);
      expect(data.alumnosNuevos, 0);
      expect(data.tasaRetencion, 0);
      expect(data.ocupacion.length, 2);
      expect(data.ocupacion[0].ocupacion, 72);
      expect(data.ocupacion[1].hora, '--:--');
      expect(data.ocupacion[1].ocupacion, 100);
      expect(data.topDias.length, 3);
      expect(data.topDias.first.dia, 'Martes');
      expect(data.desglose.mensualidad, closeTo(0.906, 0.001));
      expect(data.desglose.matricula, closeTo(0.094, 0.001));
    });

    test('mapa vacío o con listas del tipo equivocado no lanza', () {
      final data = MonthlyReportData.fromMap({
        'clasesOcupacionPromedio': 'x',
        'diasConMasAsistencia': 5,
      });
      expect(data.ocupacion, isEmpty);
      expect(data.topDias, isEmpty);
      expect(data.totalAsistencias, 0);
    });

    test('si falta ingresosTotal se suma desde las partes', () {
      final data = MonthlyReportData.fromMap({
        'ingresosMensualidad': 100,
        'ingresosMatricula': 50,
      });
      expect(data.ingresosTotal, 150);
    });
  });

  group('DailyReportData', () {
    test('mapa vacío y clases con tipos raros', () {
      expect(DailyReportData.fromMap({}).clases, isEmpty);

      final data = DailyReportData.fromMap({
        'totalAsistencias': 3.0,
        'pagosRecibidos': 120000.0,
        'clases': [
          {
            'hora': '07:00',
            'inscritos': 12.0,
            'asistieron': 3,
            'capacidad': 0, // división por cero
            'finalizada': 'si', // no es bool
          },
          {'hora': '08:00', 'inscritos': 9, 'capacidad': 30},
        ],
      });
      expect(data.totalAsistencias, 3);
      expect(data.pagosRecibidos, 120000);
      expect(data.clases[0].fraccion, 0);
      expect(data.clases[0].porcentaje, 0);
      expect(data.clases[0].finalizada, isTrue);
      expect(data.clases[1].porcentaje, 30);
      expect(data.cupoComun, isNull); // capacidades distintas (0 y 30)
    });

    test('cupoComun cuando todas las clases comparten capacidad', () {
      final data = DailyReportData.fromMap({
        'clases': [
          {'hora': '07:00', 'capacidad': 30},
          {'hora': '08:00', 'capacidad': 30},
        ],
      });
      expect(data.cupoComun, 30);
    });
  });

  group('WeeklyReportData', () {
    test('siempre 7 días y "N/A" se vuelve sin dato', () {
      final data = WeeklyReportData.fromMap({
        'asistenciaPorDia': [
          {'dia': 'Lun', 'asistencias': 58.0, 'capacidad': 100},
        ],
        'claseMasPopular': {'hora': 'N/A', 'asistencias': 0},
        'claseMenosPopular': {'hora': '15:00', 'asistencias': 4.0},
        'comparacionSemanaAnterior': -12.0,
      });
      expect(data.dias.length, 7);
      expect(data.dias[0].asistencias, 58);
      expect(data.dias[6].asistencias, 0);
      expect(data.maxAsistenciasDia, 58);
      expect(data.masPopular.hasData, isFalse);
      expect(data.menosPopular.hora, '15:00');
      expect(data.menosPopular.asistencias, 4);
      // Sin 'tendencia' explícita se deduce del signo.
      expect(data.tendencia, ReportTrend.down);
      expect(data.tendenciaTexto, '-12%');
    });

    test('tendencia explícita y texto', () {
      final up = WeeklyReportData.fromMap({
        'tendencia': 'up',
        'comparacionSemanaAnterior': 8,
      });
      expect(up.tendencia, ReportTrend.up);
      expect(up.tendenciaTexto, '+8%');
      final flat = WeeklyReportData.fromMap({});
      expect(flat.tendencia, ReportTrend.stable);
      expect(flat.tendenciaTexto, '0%');
      expect(flat.masPopular.hasData, isFalse);
    });
  });
}
