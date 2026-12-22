import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_home_logic.dart';

// Lunes 21 de diciembre de 2026.
DateTime _a(int h, [int m = 0]) => DateTime(2026, 12, 21, h, m);

AdminClaseHoy _clase(
  String hora, {
  int inscritos = 0,
  int asistentes = 0,
  int cupo = 30,
}) => AdminClaseHoy(
  hora: hora,
  inscritos: inscritos,
  asistentes: asistentes,
  cupo: cupo,
);

void main() {
  group('formatClpCorto', () {
    test('cero y montos bajo mil', () {
      expect(formatClpCorto(0), '\$0');
      expect(formatClpCorto(850), '\$850');
      expect(formatClpCorto(999), '\$999');
    });

    test('miles', () {
      expect(formatClpCorto(1000), '\$1K');
      expect(formatClpCorto(1500), '\$1,5K');
      expect(formatClpCorto(12340), '\$12,3K');
      expect(formatClpCorto(120000), '\$120K');
      expect(formatClpCorto(120400), '\$120K');
      expect(formatClpCorto(999000), '\$999K');
    });

    test('millones, incluido el cruce de 999.500', () {
      expect(formatClpCorto(999600), '\$1M');
      expect(formatClpCorto(1000000), '\$1M');
      expect(formatClpCorto(1250000), '\$1,3M');
      expect(formatClpCorto(12000000), '\$12M');
    });

    test('negativos', () {
      expect(formatClpCorto(-120000), '-\$120K');
    });
  });

  group('ocupación', () {
    test('sin capacidad es 0', () {
      expect(ocupacionDelDia(5, 0), 0);
      expect(ocupacionPorcentaje(5, 0), 0);
    });

    test('porcentaje truncado', () {
      expect(ocupacionPorcentaje(74, 180), 41);
      expect(ocupacionPorcentaje(299, 300), 99);
      expect(ocupacionPorcentaje(0, 180), 0);
    });

    test('se limita a 100%', () {
      expect(ocupacionDelDia(200, 180), 1);
      expect(ocupacionPorcentaje(200, 180), 100);
    });
  });

  group('estadoClase', () {
    test('antes de la hora es próxima', () {
      expect(estadoClase('20:00', _a(19, 59)), ClaseEstado.proxima);
    });

    test('desde la hora de inicio está en curso', () {
      expect(estadoClase('20:00', _a(20, 0)), ClaseEstado.enCurso);
      expect(estadoClase('20:00', _a(20, 3)), ClaseEstado.enCurso);
    });

    test('una clase normal dura 90 minutos', () {
      expect(estadoClase('20:00', _a(21, 29)), ClaseEstado.enCurso);
      expect(estadoClase('20:00', _a(21, 30)), ClaseEstado.lista);
    });

    test('la primera del día dura 60 minutos', () {
      expect(
        estadoClase('07:00', _a(7, 59), esPrimeraClaseDelDia: true),
        ClaseEstado.enCurso,
      );
      expect(
        estadoClase('07:00', _a(8, 0), esPrimeraClaseDelDia: true),
        ClaseEstado.lista,
      );
    });

    test('acepta horas de un dígito', () {
      expect(estadoClase('7:00', _a(7, 30)), ClaseEstado.enCurso);
    });

    test('hora ilegible se trata como próxima', () {
      expect(estadoClase('', _a(12)), ClaseEstado.proxima);
      expect(estadoClase('abc', _a(12)), ClaseEstado.proxima);
    });
  });

  group('estadosDeClases', () {
    test('la primera de la lista dura 60 y el resto 90', () {
      final clases = [_clase('07:00'), _clase('08:00'), _clase('09:30')];
      // 08:05: la de 07:00 (60 min) ya terminó; la de 08:00 está en curso.
      final estados = estadosDeClases(clases, _a(8, 5));
      expect(estados, [
        ClaseEstado.lista,
        ClaseEstado.enCurso,
        ClaseEstado.proxima,
      ]);
    });

    test('lista vacía', () {
      expect(estadosDeClases(const [], _a(8)), isEmpty);
    });
  });

  group('construirClasesHoy', () {
    test('ordena por hora y mapea los contadores', () {
      final clases = construirClasesHoy({
        'b': {'time': '09:30', 'enrolled': 14, 'attended': 10, 'capacity': 25},
        'a': {'time': '07:00', 'enrolled': 12, 'attended': 12, 'capacity': 30},
      });
      expect(clases.map((c) => c.hora), ['07:00', '09:30']);
      expect(clases[1].inscritos, 14);
      expect(clases[1].asistentes, 10);
      expect(clases[1].cupo, 25);
    });

    test('sin cupo usa el promedio del día', () {
      final clases = construirClasesHoy(
        {
          'a': {'time': '07:00', 'enrolled': 1, 'attended': 1},
        },
        capacidadTotalHoy: 180,
        clasesTotales: 6,
      );
      expect(clases.single.cupo, 30);
    });

    test('sin cupo ni promedio usa 30', () {
      final clases = construirClasesHoy({
        'a': {'time': '07:00', 'enrolled': 1, 'attended': 1},
      });
      expect(clases.single.cupo, 30);
    });

    test('tolera campos faltantes', () {
      final clases = construirClasesHoy({'a': <String, dynamic>{}});
      expect(clases.single.hora, '');
      expect(clases.single.inscritos, 0);
      expect(clases.single.asistentes, 0);
    });

    test('mapa vacío', () {
      expect(construirClasesHoy({}), isEmpty);
    });
  });

  group('AdminClaseHoy', () {
    test('muestra asistentes si ya empezó y reservas si no', () {
      final c = _clase('20:00', inscritos: 28, asistentes: 18);
      expect(c.conteoPara(ClaseEstado.proxima), 28);
      expect(c.conteoPara(ClaseEstado.enCurso), 18);
      expect(c.conteoPara(ClaseEstado.lista), 18);
    });

    test('la fracción se limita a 0..1', () {
      expect(_clase('20:00').fraccion(15), 0.5);
      expect(_clase('20:00').fraccion(40), 1);
      expect(_clase('20:00', cupo: 0).fraccion(3), 0);
    });
  });

  group('construirAlertas', () {
    test('sin pendientes no hay alertas', () {
      expect(construirAlertas(const AdminHomeData(), _a(12)), isEmpty);
    });

    test('conserva las tres alertas de siempre con su plural', () {
      final alertas = construirAlertas(
        const AdminHomeData(
          pagosPendientes: 2,
          alumnosPorAprobar: 3,
          membresiasPorVencer: 4,
        ),
        _a(12),
      );
      expect(alertas.map((a) => a.titulo), [
        '2 pagos pendientes de aprobación',
        '3 alumnos nuevos por aprobar',
        '4 membresías vencen en 3 días',
      ]);
      expect(alertas.map((a) => a.destino), [
        AdminHomeDestino.pagos,
        AdminHomeDestino.alumnos,
        AdminHomeDestino.alumnos,
      ]);
    });

    test('singular', () {
      final alertas = construirAlertas(
        const AdminHomeData(
          pagosPendientes: 1,
          alumnosPorAprobar: 1,
          membresiasPorVencer: 1,
          asistenciasPorAprobar: 1,
        ),
        _a(12),
      );
      expect(alertas.map((a) => a.titulo), [
        '1 asistencia por aprobar',
        '1 pago pendiente de aprobación',
        '1 alumno nuevo por aprobar',
        '1 membresía vence en 3 días',
      ]);
    });

    test('asistencias por aprobar va primero y lleva a su lista', () {
      final alertas = construirAlertas(
        const AdminHomeData(asistenciasPorAprobar: 3, pagosPendientes: 1),
        _a(12),
      );
      expect(alertas.first.tipo, AdminAlertaTipo.asistenciasPorAprobar);
      expect(alertas.first.titulo, '3 asistencias por aprobar');
      expect(alertas.first.accion, 'REVISAR');
      expect(alertas.first.destino, AdminHomeDestino.asistenciasPendientes);
    });

    test('clase casi llena (>= 90%) en rojo', () {
      final alertas = construirAlertas(
        AdminHomeData(clases: [_clase('20:00', inscritos: 28)]),
        _a(19, 0),
      );
      final a = alertas.single;
      expect(a.tipo, AdminAlertaTipo.claseCasiLlena);
      expect(a.tono, AdminAlertaTono.rojo);
      expect(a.titulo, 'Clase de 20:00 casi llena');
      expect(a.subtitulo, '28 de 30 cupos ocupados');
      expect(a.accion, 'VER');
    });

    test('umbral: 27 de 30 alerta y 26 de 30 no', () {
      expect(
        construirAlertas(
          AdminHomeData(clases: [_clase('20:00', inscritos: 27)]),
          _a(12),
        ),
        hasLength(1),
      );
      expect(
        construirAlertas(
          AdminHomeData(clases: [_clase('20:00', inscritos: 26)]),
          _a(12),
        ),
        isEmpty,
      );
    });

    test('clase llena dice "llena"', () {
      final alertas = construirAlertas(
        AdminHomeData(clases: [_clase('20:00', inscritos: 30)]),
        _a(12),
      );
      expect(alertas.single.titulo, 'Clase de 20:00 llena');
    });

    test('no alerta clases que ya terminaron', () {
      final alertas = construirAlertas(
        AdminHomeData(
          clases: [_clase('07:00', inscritos: 30), _clase('08:00')],
        ),
        _a(18),
      );
      expect(alertas, isEmpty);
    });

    test('sí alerta una clase en curso', () {
      final alertas = construirAlertas(
        AdminHomeData(
          clases: [_clase('07:00'), _clase('20:00', inscritos: 29)],
        ),
        _a(20, 10),
      );
      expect(alertas.single.titulo, 'Clase de 20:00 casi llena');
    });

    test('máximo $maxAlertasClaseLlena clases casi llenas', () {
      final alertas = construirAlertas(
        AdminHomeData(
          clases: [
            for (final h in ['15:00', '16:00', '17:00', '18:00', '19:00'])
              _clase(h, inscritos: 30),
          ],
        ),
        _a(12),
      );
      expect(alertas, hasLength(maxAlertasClaseLlena));
    });

    test('cupo 0 no genera alertas ni divide por cero', () {
      final alertas = construirAlertas(
        AdminHomeData(clases: [_clase('20:00', inscritos: 5, cupo: 0)]),
        _a(12),
      );
      expect(alertas, isEmpty);
    });

    test('las pendientes van antes que las clases llenas', () {
      final alertas = construirAlertas(
        AdminHomeData(
          pagosPendientes: 1,
          clases: [_clase('20:00', inscritos: 30)],
        ),
        _a(12),
      );
      expect(alertas.map((a) => a.tipo), [
        AdminAlertaTipo.pagosPendientes,
        AdminAlertaTipo.claseCasiLlena,
      ]);
    });
  });
}
