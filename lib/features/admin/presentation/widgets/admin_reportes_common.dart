import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/ui/dash_style.dart';
import 'package:ayutthaya_camp/core/ui/dash_components.dart';

/// Azul de acento del panel de reportes (mockups/admin_mejora.html: --bl).
const adminReportesBlue = Color(0xFF60A5FA);

/// Superficie un tono sobre [DashColors.surface] (mockup: --s2).
const adminReportesSurface2 = Color(0xFF232323);

/// Fábrica de streams de un reporte para un período (el VM expone
/// `getDailyReport`, `getWeeklyReport` y `getMonthlyReport` con esta forma).
typedef AdminReportStreamFactory =
    Stream<Map<String, dynamic>> Function(DateTime period);

/// Relleno del scroll de cada pestaña.
const adminReportesScrollPadding = EdgeInsets.fromLTRB(18, 12, 18, 28);

/// Igual que [adminReportesScrollPadding] pero dejando espacio para la barra
/// inferior flotante.
EdgeInsets adminReportesScrollPaddingOf(BuildContext context) =>
    EdgeInsets.fromLTRB(18, 12, 18, dashNavClearance(context, extra: 24));

// ---------------------------------------------------------------------------
// Selector de período
// ---------------------------------------------------------------------------

/// Selector compacto de período: ‹ título centrado ›. Si [onReset] no es
/// null (el período mostrado no es el actual), tocar el centro vuelve al
/// período actual y se muestra una pastilla [resetLabel] como pista.
class AdminReportesPeriodSelector extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final String previousTooltip;
  final String nextTooltip;
  final VoidCallback? onReset;
  final String resetLabel;

  const AdminReportesPeriodSelector({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onPrevious,
    required this.onNext,
    required this.previousTooltip,
    required this.nextTooltip,
    this.onReset,
    this.resetLabel = '',
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 10, 15, 0),
      child: Row(
        children: [
          _ArrowButton(
            icon: Icons.chevron_left_rounded,
            tooltip: previousTooltip,
            onTap: onPrevious,
          ),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onReset,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      title.toUpperCase(),
                      maxLines: 1,
                      style: dashDisplay(size: 23, letterSpacing: 1.4),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: DashColors.muted,
                          ),
                        ),
                      ),
                      if (onReset != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: DashColors.orange.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            resetLabel.toUpperCase(),
                            maxLines: 1,
                            style: dashDisplay(
                              size: 12,
                              weight: FontWeight.w700,
                              color: DashColors.orange,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          _ArrowButton(
            icon: Icons.chevron_right_rounded,
            tooltip: nextTooltip,
            onTap: onNext,
          ),
        ],
      ),
    );
  }
}

class _ArrowButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _ArrowButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: DashColors.surface,
                border: Border.all(color: DashColors.line),
              ),
              child: Icon(
                icon,
                size: 22,
                color: Colors.white.withValues(alpha: 0.8),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Encabezado de sección
// ---------------------------------------------------------------------------

/// Igual que `DashSectionHeader` pero sin riesgo de desborde: la etiqueta y el
/// elemento de la derecha se encogen (FittedBox) si el ancho o el tamaño de
/// letra del sistema no alcanzan.
class AdminReportesSectionHeader extends StatelessWidget {
  final String label;
  final String? trailing;
  final EdgeInsetsGeometry padding;

  const AdminReportesSectionHeader(
    this.label, {
    super.key,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(2, 13, 2, 8),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: DashLabel(label),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 12),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  trailing!,
                  maxLines: 1,
                  style: TextStyle(fontSize: 13, color: DashColors.muted),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Cuadrícula de KPIs 2x2
// ---------------------------------------------------------------------------

/// Cuadrícula de tarjetas de 2 columnas con alto parejo por fila.
class AdminReportesKpiGrid extends StatelessWidget {
  final List<Widget> cards;

  const AdminReportesKpiGrid({super.key, required this.cards});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < cards.length; i += 2) {
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 10));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: cards[i]),
              const SizedBox(width: 10),
              Expanded(
                child: i + 1 < cards.length ? cards[i + 1] : const SizedBox(),
              ),
            ],
          ),
        ),
      );
    }
    return Column(children: rows);
  }
}

// ---------------------------------------------------------------------------
// Barra horizontal (hora + barra + valor)
// ---------------------------------------------------------------------------

/// Fila `07:00 ▬▬▬▬ 12 · 40%`. [fraction] se acota a 0..1.
class AdminReportesHBar extends StatelessWidget {
  final String label;
  final double fraction;
  final String value;
  final double valueWidth;

  const AdminReportesHBar({
    super.key,
    required this.label,
    required this.fraction,
    required this.value,
    this.valueWidth = 72,
  });

  @override
  Widget build(BuildContext context) {
    final safe = fraction.isNaN ? 0.0 : fraction.clamp(0.0, 1.0);
    return SizedBox(
      height: 27,
      child: Row(
        children: [
          SizedBox(
            width: 46,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(label, maxLines: 1, style: dashDisplay(size: 18)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              height: 10,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(9),
              ),
              clipBehavior: Clip.antiAlias,
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: safe,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(9),
                    gradient: const LinearGradient(
                      colors: [Color(0xFFE85A0A), Color(0xFFFF8534)],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: valueWidth,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                value,
                maxLines: 1,
                style: dashDisplay(
                  size: 15,
                  weight: FontWeight.w700,
                  color: Colors.white.withValues(alpha: 0.8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Estados: carga / error / vacío
// ---------------------------------------------------------------------------

/// Carga: spinner naranja centrado.
class AdminReportesLoading extends StatelessWidget {
  const AdminReportesLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(
        color: DashColors.orange,
        strokeWidth: 3,
      ),
    );
  }
}

/// Mensaje con icono para estados vacío y de error. En modo [compact] vive
/// dentro de una tarjeta; si no, ocupa el espacio disponible.
class AdminReportesMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Color? color;
  final bool compact;
  final String? actionLabel;
  final VoidCallback? onAction;

  const AdminReportesMessage({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.color,
    this.compact = false,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final tint = color ?? Colors.white.withValues(alpha: 0.4);
    final content = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 28,
        vertical: compact ? 14 : 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 40 : 52,
            height: compact ? 40 : 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tint.withValues(alpha: 0.12),
            ),
            child: Icon(icon, size: compact ? 22 : 26, color: tint),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: dashDisplay(
              size: compact ? 18 : 22,
              weight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 4),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: DashColors.muted,
                height: 1.3,
              ),
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onAction,
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: DashColors.orange,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  actionLabel!.toUpperCase(),
                  style: dashDisplay(
                    size: 15,
                    weight: FontWeight.w700,
                    letterSpacing: 1.6,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
    return Center(child: content);
  }
}

// ---------------------------------------------------------------------------
// Datos en vivo
// ---------------------------------------------------------------------------

/// Consume el stream de un reporte y lo convierte en un modelo tipado con
/// [parse]. Diferencias con un `StreamBuilder` pelado:
///  * si [parse] o el stream fallan se muestra un estado de error con
///    "Reintentar" (nunca un `ErrorWidget` gris);
///  * el stream se suscribe una sola vez (el que entrega el tab) y se pausa
///    cuando [active] es false (pestaña oculta en un `IndexedStack`), así no
///    se consulta Firestore cada 2 s por una pestaña que nadie ve;
///  * al volver a activarse conserva el último dato mientras llega el nuevo.
class AdminReportesLiveData<T> extends StatefulWidget {
  final Stream<Map<String, dynamic>> stream;
  final T Function(Map<String, dynamic> raw) parse;
  final Widget Function(BuildContext context, T data) builder;
  final bool active;
  final VoidCallback? onRetry;

  const AdminReportesLiveData({
    super.key,
    required this.stream,
    required this.parse,
    required this.builder,
    this.active = true,
    this.onRetry,
  });

  @override
  State<AdminReportesLiveData<T>> createState() =>
      _AdminReportesLiveDataState<T>();
}

class _AdminReportesLiveDataState<T> extends State<AdminReportesLiveData<T>> {
  StreamSubscription<Map<String, dynamic>>? _subscription;
  T? _data;
  bool _hasData = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(covariant AdminReportesLiveData<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.stream, widget.stream)) {
      _data = null;
      _hasData = false;
      _error = null;
      _subscribe();
    } else if (oldWidget.active != widget.active) {
      final sub = _subscription;
      if (widget.active) {
        if (sub != null && sub.isPaused) sub.resume();
      } else {
        if (sub != null && !sub.isPaused) sub.pause();
      }
    }
  }

  void _subscribe() {
    _subscription?.cancel();
    _subscription = widget.stream.listen(
      (raw) {
        if (!mounted) return;
        try {
          final parsed = widget.parse(raw);
          setState(() {
            _data = parsed;
            _hasData = true;
            _error = null;
          });
        } catch (e) {
          setState(() => _error = e);
        }
      },
      onError: (Object e) {
        if (!mounted) return;
        setState(() => _error = e);
      },
    );
    if (!widget.active) _subscription!.pause();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_hasData) return widget.builder(context, _data as T);
    if (_error != null) {
      return AdminReportesMessage(
        icon: Icons.error_outline_rounded,
        color: DashColors.red,
        title: 'No pudimos cargar el reporte',
        message: 'Revisa tu conexión e inténtalo de nuevo.',
        actionLabel: widget.onRetry == null ? null : 'Reintentar',
        onAction: widget.onRetry,
      );
    }
    return const AdminReportesLoading();
  }
}
