import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';

import '../viewmodels/admin_clases_viewmodel.dart';
import '../widgets/admin_clases_logic.dart';
import '../widgets/admin_clases_tile.dart';
import '../widgets/admin_clases_widgets.dart';
import '../../../schedules/models/class_schedule.dart';
import '../../../schedules/services/class_schedule_service.dart';

/// Gestión de Clases del panel admin: tira semanal, resumen del día y la
/// lista de clases (filas compactas; la que está en curso o expandida pasa a
/// tarjeta grande con la lista de alumnos).
class AdminClasesPage extends StatefulWidget {
  /// Inyectables para pruebas; en producción se crean los reales.
  final AdminClasesViewModel? viewModel;

  /// Todos los horarios: solo sirven para atenuar en la tira los días sin
  /// clases.
  final Stream<List<ClassSchedule>>? horariosSemana;

  /// Reloj (para fijar la hora en pruebas).
  final DateTime Function()? reloj;

  const AdminClasesPage({
    super.key,
    this.viewModel,
    this.horariosSemana,
    this.reloj,
  });

  @override
  State<AdminClasesPage> createState() => _AdminClasesPageState();
}

class _AdminClasesPageState extends State<AdminClasesPage> {
  bool _localeInitialized = false;
  late final AdminClasesViewModel _viewModel;
  late final bool _ownsViewModel;
  late final Stream<List<ClassSchedule>> _horariosSemana;

  // Streams de la fecha seleccionada: se reutilizan entre rebuilds y solo se
  // vuelven a abrir cuando cambia el día.
  String? _claveStreams;
  Stream<List<ClassSchedule>>? _schedulesStream;
  Stream<Set<String>>? _disabledStream;

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel = widget.viewModel ?? AdminClasesViewModel();
    _horariosSemana =
        widget.horariosSemana ?? ClassScheduleService().getAllSchedules();
    _initializeLocale();
  }

  @override
  void dispose() {
    if (_ownsViewModel) _viewModel.dispose();
    super.dispose();
  }

  Future<void> _initializeLocale() async {
    await initializeDateFormatting('es_ES', null);
    if (mounted) {
      setState(() {
        _localeInitialized = true;
      });
    }
  }

  DateTime _ahora() => (widget.reloj ?? DateTime.now)();

  void _asegurarStreams(DateTime fecha) {
    final clave = '${fecha.year}-${fecha.month}-${fecha.day}';
    if (clave == _claveStreams) return;
    _claveStreams = clave;
    _schedulesStream = _viewModel.getSchedules();
    _disabledStream = _viewModel.getDisabledScheduleIds();
  }

  @override
  Widget build(BuildContext context) {
    if (!_localeInitialized) {
      return const Scaffold(
        backgroundColor: DashColors.bg,
        body: Column(
          children: [
            DashPageHeader(title: 'Clases', subtitle: 'Gestión del día'),
            SizedBox(height: 16),
            Expanded(child: AdminClasesSkeleton()),
          ],
        ),
      );
    }

    return ChangeNotifierProvider.value(
      value: _viewModel,
      child: Consumer<AdminClasesViewModel>(
        builder: (context, viewModel, child) {
          final selectedDate = viewModel.selectedDate;
          final ahora = _ahora();
          final isToday = adminMismoDia(selectedDate, ahora);
          _asegurarStreams(selectedDate);

          return Scaffold(
            backgroundColor: DashColors.bg,
            body: Column(
              children: [
                DashPageHeader(
                  title: 'Clases',
                  subtitle: 'Gestión del día',
                  actions: [
                    if (!isToday)
                      DashRoundButton(
                        icon: Icons.today_rounded,
                        tooltip: 'Ir a hoy',
                        onTap: viewModel.goToToday,
                      ),
                  ],
                ),
                StreamBuilder<List<ClassSchedule>>(
                  stream: _horariosSemana,
                  builder: (context, snapshot) {
                    final dias = snapshot.hasData
                        ? adminDiasConClases(snapshot.data!)
                        : null;
                    return AdminClasesDayStrip(
                      days: adminArmarDiasTira(
                        seleccionada: selectedDate,
                        hoy: ahora,
                        diasConClases: dias,
                      ),
                      onSelect: (d) => viewModel.selectDate(
                        DateTime(d.year, d.month, d.day),
                      ),
                      onPrevDay: () => viewModel.changeDate(-1),
                      onNextDay: () => viewModel.changeDate(1),
                      onPrevWeek: () => viewModel.selectDate(
                        DateTime(
                          selectedDate.year,
                          selectedDate.month,
                          selectedDate.day - 7,
                        ),
                      ),
                      onNextWeek: () => viewModel.selectDate(
                        DateTime(
                          selectedDate.year,
                          selectedDate.month,
                          selectedDate.day + 7,
                        ),
                      ),
                    );
                  },
                ),
                Expanded(
                  child: _ListaDeClases(
                    viewModel: viewModel,
                    fecha: selectedDate,
                    ahora: ahora,
                    schedulesStream: _schedulesStream!,
                    disabledStream: _disabledStream!,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Línea de fecha + lista de clases con sus estados de carga/vacío/error.
class _ListaDeClases extends StatelessWidget {
  final AdminClasesViewModel viewModel;
  final DateTime fecha;
  final DateTime ahora;
  final Stream<List<ClassSchedule>> schedulesStream;
  final Stream<Set<String>> disabledStream;

  const _ListaDeClases({
    required this.viewModel,
    required this.fecha,
    required this.ahora,
    required this.schedulesStream,
    required this.disabledStream,
  });

  @override
  Widget build(BuildContext context) {
    final fechaLarga = dashFechaLarga(fecha);

    Widget conFecha(Widget cuerpo, {String resumen = ''}) => Column(
      children: [
        AdminClasesFechaLinea(fecha: fechaLarga, resumen: resumen),
        Expanded(child: cuerpo),
      ],
    );

    return StreamBuilder<List<ClassSchedule>>(
      stream: schedulesStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return conFecha(const AdminClasesSkeleton());
        }

        if (snapshot.hasError) {
          return conFecha(
            AdminClasesMensaje(
              icon: Icons.error_outline_rounded,
              color: DashColors.red,
              titulo: 'No se pudieron cargar las clases',
              detalle: 'Error: ${snapshot.error}',
            ),
          );
        }

        final schedules = snapshot.data ?? const <ClassSchedule>[];

        if (schedules.isEmpty) {
          return conFecha(
            const AdminClasesMensaje(
              icon: Icons.event_busy_rounded,
              titulo: 'No hay horarios configurados',
              detalle: 'Prueba con otro día de la semana',
            ),
          );
        }

        return StreamBuilder<Set<String>>(
          stream: disabledStream,
          builder: (context, disabledSnapshot) {
            final disabledIds = disabledSnapshot.data ?? const <String>{};
            final resumen = adminResumenDelDia(
              schedules,
              suspendidas: disabledIds,
              fecha: fecha,
              ahora: ahora,
            );

            return conFecha(
              ListView.builder(
                padding: EdgeInsets.fromLTRB(
                  20,
                  0,
                  20,
                  dashNavClearance(context, extra: 24),
                ),
                itemCount: schedules.length,
                itemBuilder: (context, index) {
                  final schedule = schedules[index];
                  return AdminClaseTile(
                    key: ValueKey(schedule.id),
                    schedule: schedule,
                    viewModel: viewModel,
                    fecha: fecha,
                    estado: adminEstadoDeClase(
                      hora: schedule.time,
                      fecha: fecha,
                      ahora: ahora,
                      suspendida: disabledIds.contains(schedule.id),
                    ),
                  );
                },
              ),
              resumen: resumen.texto,
            );
          },
        );
      },
    );
  }
}
