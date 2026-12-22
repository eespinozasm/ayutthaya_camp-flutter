import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/schedules/models/class_schedule.dart';

import 'admin_perfil_common.dart';
import 'admin_qr_logic.dart';

/// Tarjeta con el QR del gimnasio sobre fondo blanco y las dos acciones.
class AdminQrCard extends StatelessWidget {
  final VoidCallback onFullScreen;
  final VoidCallback onPrint;

  const AdminQrCard({
    super.key,
    required this.onFullScreen,
    required this.onPrint,
  });

  @override
  Widget build(BuildContext context) {
    return DashCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          const DashLabel('Código permanente', color: DashColors.orange),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final lado = constraints.maxWidth.clamp(0.0, 260.0);
              return Container(
                key: const Key('admin_qr_box'),
                width: lado,
                height: lado,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: DashColors.orange.withValues(alpha: 0.25),
                    width: 3,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: DashColors.orange.withValues(alpha: 0.12),
                      spreadRadius: 6,
                    ),
                  ],
                ),
                child: QrImageView(
                  data: adminQrPayload,
                  version: QrVersions.auto,
                  size: (lado - 32).clamp(0.0, 260.0),
                  backgroundColor: Colors.white,
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          Text(
            'Imprímelo y pégalo en la entrada del gimnasio',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: DashColors.muted),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                flex: 11,
                child: AdminFitButton(
                  label: 'Pantalla completa',
                  icon: Icons.fullscreen_rounded,
                  height: 46,
                  fontSize: 16,
                  letterSpacing: 1,
                  onPressed: onFullScreen,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 9,
                child: AdminFitButton(
                  label: 'Imprimir',
                  icon: Icons.print_outlined,
                  kind: AdminFitButtonKind.secondary,
                  height: 46,
                  fontSize: 16,
                  letterSpacing: 1,
                  onPressed: onPrint,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Etiquetas de las clases de hoy (hora + tipo).
class AdminQrClassChips extends StatelessWidget {
  final List<ClassSchedule> clases;

  const AdminQrClassChips({super.key, required this.clases});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final clase in clases)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
            decoration: BoxDecoration(
              color: DashColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: DashColors.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(clase.time, style: dashDisplay(size: 20)),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    clase.type,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: DashColors.muted),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Regla de los 20 minutos resumida en una línea.
class AdminQrRuleNote extends StatelessWidget {
  const AdminQrRuleNote({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      decoration: BoxDecoration(
        color: DashColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: DashColors.orange.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.schedule_rounded,
            size: 24,
            color: DashColors.orange,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: Colors.white.withValues(alpha: 0.75),
                ),
                children: const [
                  TextSpan(
                    text: 'Ventana de 20 minutos: ',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  TextSpan(
                    text:
                        'el alumno que escanea después queda como no asistido.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Diálogo "Pantalla completa": queda blanco a propósito porque sirve para
/// imprimir o mostrar el QR, pero con el estilo de la app alrededor.
class AdminQrFullScreenDialog extends StatelessWidget {
  const AdminQrFullScreenDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'AYUTTHAYA CAMP',
              textAlign: TextAlign.center,
              style: dashDisplay(
                size: 36,
                color: const Color(0xFF0F0F0F),
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'CHECK-IN',
              textAlign: TextAlign.center,
              style: dashDisplay(
                size: 24,
                weight: FontWeight.w700,
                color: DashColors.orange,
                letterSpacing: 6,
              ),
            ),
            const SizedBox(height: 24),
            // 400 px como antes, o lo que quepa en pantallas angostas.
            LayoutBuilder(
              builder: (context, constraints) {
                final lado = constraints.maxWidth.clamp(0.0, 400.0);
                return Center(
                  child: QrImageView(
                    data: adminQrPayload,
                    version: QrVersions.auto,
                    size: lado,
                    backgroundColor: Colors.white,
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
            const Text(
              'Escanea para registrar tu asistencia',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.black87),
            ),
            const SizedBox(height: 22),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.pop(context),
              child: Container(
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF0F0F0F),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'CERRAR',
                  style: dashDisplay(size: 18, letterSpacing: 2.4),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hoja con las instrucciones para imprimir el QR.
Future<void> showAdminQrPrintSheet(BuildContext context) {
  return showDashSheet<void>(
    context,
    builder: (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.print_outlined, color: DashColors.orange),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'INSTRUCCIONES DE IMPRESIÓN',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: dashDisplay(size: 26, letterSpacing: 0.6, height: 1.05),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const Text(
          'Para imprimir el código QR:',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 14),
        const _PrintStep(
          numero: '1',
          titulo: 'Captura de pantalla',
          detalle:
              'Haz una captura de pantalla del código QR en "Pantalla completa"',
        ),
        const SizedBox(height: 12),
        const _PrintStep(
          numero: '2',
          titulo: 'Tamaño recomendado',
          detalle: 'Imprime el QR en tamaño A4 o carta para mejor legibilidad',
        ),
        const SizedBox(height: 12),
        const _PrintStep(
          numero: '3',
          titulo: 'Ubicación',
          detalle:
              'Pega el QR en un lugar visible cerca de la entrada del gimnasio',
        ),
        const SizedBox(height: 12),
        const _PrintStep(
          numero: '4',
          titulo: 'Protección',
          detalle: 'Opcional: Lamina el QR para mayor durabilidad',
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: DashColors.green.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: DashColors.green.withValues(alpha: 0.3)),
          ),
          child: const Row(
            children: [
              Icon(Icons.check_circle, color: DashColors.green, size: 20),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Este QR es permanente y funcionará para todas las clases',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        DashButton(label: 'Entendido', onPressed: () => Navigator.pop(ctx)),
      ],
    ),
  );
}

class _PrintStep extends StatelessWidget {
  final String numero;
  final String titulo;
  final String detalle;

  const _PrintStep({
    required this.numero,
    required this.titulo,
    required this.detalle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: DashColors.orange,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Text(numero, style: dashDisplay(size: 16)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detalle,
                style: TextStyle(fontSize: 13, color: DashColors.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Abre el diálogo de pantalla completa (QR de 400 px sobre blanco).
Future<void> showAdminQrFullScreen(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const AdminQrFullScreenDialog(),
  );
}
