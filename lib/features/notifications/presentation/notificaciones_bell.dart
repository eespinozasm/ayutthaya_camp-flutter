import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/ui/dash_components.dart';
import '../notificaciones_logic.dart';
import '../notificaciones_service.dart';

/// Campana con el contador de notificaciones sin ver. Al abrirla todo queda
/// visto; lo visto se guarda por dispositivo y por cuenta ([clave]).
///
/// [fechas] y [clave] se leen una sola vez: si cambia la cuenta hay que darle
/// otra `key`.
class NotificacionesBell extends StatefulWidget {
  final String clave;

  /// Fechas de las notificaciones existentes, para contar las nuevas.
  final Stream<List<DateTime?>> Function() fechas;

  /// Pantalla que se abre. Recibe la marca anterior de visto para que pueda
  /// destacar lo nuevo.
  final Widget Function(DateTime? visto) pagina;

  const NotificacionesBell({
    super.key,
    required this.clave,
    required this.fechas,
    required this.pagina,
  });

  @override
  State<NotificacionesBell> createState() => _NotificacionesBellState();
}

class _NotificacionesBellState extends State<NotificacionesBell> {
  StreamSubscription<List<DateTime?>>? _sub;
  List<DateTime?> _fechas = const [];
  DateTime? _visto;
  bool _vistoCargado = false;

  @override
  void initState() {
    super.initState();
    _cargarVisto();
    _sub = widget.fechas().listen((fechas) {
      if (mounted) setState(() => _fechas = fechas);
    }, onError: (Object e) => debugPrint('⚠️ Campana sin contador: $e'));
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _cargarVisto() async {
    final visto = await NotificacionesService.leerVisto(widget.clave);
    if (!mounted) return;
    setState(() {
      _visto = visto;
      _vistoCargado = true;
    });
  }

  void _marcarVisto() {
    final marca = marcaDeVisto(_fechas, DateTime.now());
    unawaited(NotificacionesService.guardarVisto(widget.clave, marca));
    setState(() {
      _visto = marca;
      _vistoCargado = true;
    });
  }

  Future<void> _abrir() async {
    final anterior = _visto;
    _marcarVisto();
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => widget.pagina(anterior)));
    // Lo que llegó con la pantalla abierta también se vio.
    if (mounted) _marcarVisto();
  }

  @override
  Widget build(BuildContext context) {
    return DashRoundButton(
      icon: Icons.notifications_none_rounded,
      tooltip: 'Notificaciones',
      badge: _vistoCargado
          ? contarNotificacionesNuevas(_fechas, _visto, DateTime.now())
          : 0,
      onTap: _abrir,
    );
  }
}
