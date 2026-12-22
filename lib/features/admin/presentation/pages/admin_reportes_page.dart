import 'package:flutter/material.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import '../viewmodels/admin_reportes_viewmodel.dart';
import '../widgets/admin_reportes_daily_tab.dart';
import '../widgets/admin_reportes_monthly_tab.dart';
import '../widgets/admin_reportes_weekly_tab.dart';

/// Reportes y analítica del gimnasio: Diario / Semanal / Mensual.
///
/// Las tres vistas viven en un `IndexedStack` para conservar el período
/// elegido y el último dato de cada una; se construyen recién al visitarlas y
/// la consulta periódica de las pestañas ocultas queda en pausa.
class AdminReportesPage extends StatefulWidget {
  /// ViewModel inyectable (tests). Si se entrega, la página no lo destruye.
  final AdminReportesViewModel? viewModel;

  const AdminReportesPage({super.key, this.viewModel});

  @override
  State<AdminReportesPage> createState() => _AdminReportesPageState();
}

class _AdminReportesPageState extends State<AdminReportesPage> {
  late final AdminReportesViewModel _viewModel;
  late final bool _ownsViewModel;
  int _index = 0;
  final Set<int> _visited = {0};

  @override
  void initState() {
    super.initState();
    _ownsViewModel = widget.viewModel == null;
    _viewModel = widget.viewModel ?? AdminReportesViewModel();
  }

  @override
  void dispose() {
    if (_ownsViewModel) _viewModel.dispose();
    super.dispose();
  }

  void _select(int index) {
    if (index == _index) return;
    setState(() {
      _index = index;
      _visited.add(index);
    });
  }

  Widget _tab(int i, Widget Function(bool active) build) =>
      _visited.contains(i) ? build(_index == i) : const SizedBox.shrink();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DashColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const DashPageHeader(
              title: 'Reportes',
              subtitle: 'Analítica del gimnasio',
            ),
            DashSegmented(
              labels: const ['Diario', 'Semanal', 'Mensual'],
              index: _index,
              onChanged: _select,
            ),
            Expanded(
              child: IndexedStack(
                index: _index,
                children: [
                  _tab(
                    0,
                    (active) => AdminReportesDailyTab(
                      reportFor: _viewModel.getDailyReport,
                      active: active,
                    ),
                  ),
                  _tab(
                    1,
                    (active) => AdminReportesWeeklyTab(
                      reportFor: _viewModel.getWeeklyReport,
                      active: active,
                    ),
                  ),
                  _tab(
                    2,
                    (active) => AdminReportesMonthlyTab(
                      reportFor: _viewModel.getMonthlyReport,
                      active: active,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
