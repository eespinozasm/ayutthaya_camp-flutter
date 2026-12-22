import 'package:flutter/material.dart';

import '../../../core/ui/dash_components.dart';
import '../../../core/ui/dash_style.dart';
import '../../admin/presentation/widgets/admin_perfil_common.dart';
import '../notificaciones_logic.dart';

/// Estructura común de las listas de la campana y de asistencias por aprobar:
/// encabezado con botón atrás y una lista agrupada por día, con estados de carga, error y vacío.
class NotificacionesScaffold<T> extends StatelessWidget {
  final String titulo;
  final String subtitulo;
  final Stream<List<T>> stream;
  final DateTime? Function(T item) fechaDe;
  final Widget Function(T item) fila;
  final IconData iconoVacio;
  final String tituloVacio;
  final String textoVacio;

  const NotificacionesScaffold({
    super.key,
    this.titulo = 'Notificaciones',
    required this.subtitulo,
    required this.stream,
    required this.fechaDe,
    required this.fila,
    required this.iconoVacio,
    required this.tituloVacio,
    required this.textoVacio,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DashColors.bg,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Column(
              children: [
                AdminPushedHeader(title: titulo, subtitle: subtitulo),
                const SizedBox(height: 8),
                Expanded(
                  child: StreamBuilder<List<T>>(
                    stream: stream,
                    builder: (context, snap) {
                      if (snap.hasError) {
                        debugPrint('❌ Error en $titulo: ${snap.error}');
                        return const _Mensaje(
                          icono: Icons.cloud_off_rounded,
                          titulo: 'No pudimos cargarlas',
                          texto: 'Revisa tu conexión e inténtalo de nuevo.',
                        );
                      }
                      if (!snap.hasData) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: DashColors.orange,
                          ),
                        );
                      }
                      final items = snap.data!;
                      if (items.isEmpty) {
                        return _Mensaje(
                          icono: iconoVacio,
                          titulo: tituloVacio,
                          texto: textoVacio,
                        );
                      }
                      return _lista(context, items);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _lista(BuildContext context, List<T> items) {
    final now = DateTime.now();
    String etiqueta(int i) =>
        etiquetaDiaNotificacion(fechaDe(items[i]) ?? now, now);

    return ListView.builder(
      padding: EdgeInsets.fromLTRB(18, 0, 18, dashNavClearance(context)),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final abreDia = i == 0 || etiqueta(i) != etiqueta(i - 1);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (abreDia) DashSectionHeader(etiqueta(i)),
            fila(items[i]),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }
}

class _Mensaje extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String texto;

  const _Mensaje({
    required this.icono,
    required this.titulo,
    required this.texto,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 0, 32, 80),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: DashColors.orange.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(icono, size: 34, color: DashColors.orange),
            ),
            const SizedBox(height: 16),
            Text(
              titulo.toUpperCase(),
              textAlign: TextAlign.center,
              style: dashDisplay(size: 24, letterSpacing: 0.8),
            ),
            const SizedBox(height: 6),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: DashColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fila de notificación: icono o avatar a la izquierda, contenido y la hora
/// relativa. Las nuevas llevan un punto naranja y un borde más marcado.
class NotificacionTile extends StatelessWidget {
  final Widget leading;
  final String titulo;
  final String detalle;
  final String cuando;
  final bool nueva;
  final Widget? chip;
  final VoidCallback? onTap;

  const NotificacionTile({
    super.key,
    required this.leading,
    required this.titulo,
    required this.detalle,
    required this.cuando,
    this.nueva = false,
    this.chip,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        decoration: BoxDecoration(
          color: DashColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: nueva
                ? DashColors.orange.withValues(alpha: 0.45)
                : DashColors.line,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    detalle,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: Colors.white.withValues(alpha: 0.72),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        cuando,
                        style: TextStyle(fontSize: 12, color: DashColors.muted),
                      ),
                      if (chip != null) chip!,
                    ],
                  ),
                ],
              ),
            ),
            if (nueva) ...[
              const SizedBox(width: 8),
              Semantics(
                label: 'Nueva',
                child: Container(
                  width: 9,
                  height: 9,
                  margin: const EdgeInsets.only(top: 5),
                  decoration: const BoxDecoration(
                    color: DashColors.orange,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
