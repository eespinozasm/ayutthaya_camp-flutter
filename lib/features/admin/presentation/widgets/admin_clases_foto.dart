import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:image_picker/image_picker.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/class_photos/models/class_photo.dart';
import 'package:ayutthaya_camp/features/class_photos/presentation/class_photo_widgets.dart';

enum _AccionFoto { camara, galeria, quitar }

/// 2048 px bastan para reconocer a todo el grupo sin gastar datos de más.
Future<XFile?> _elegirFoto(ImageSource origen) => ImagePicker().pickImage(
  source: origen,
  maxWidth: 2048,
  maxHeight: 2048,
  imageQuality: 85,
);

/// Foto de la clase sobre la lista de alumnos: la pide si no está y, si está,
/// la muestra para comparar y permite compartirla, cambiarla o quitarla.
class AdminClaseFoto extends StatefulWidget {
  final ClassPhoto? photo;

  /// "Lunes 21 de diciembre · 20:00".
  final String pie;
  final Future<void> Function(Uint8List bytes, String contentType) onSubir;
  final Future<void> Function(ClassPhoto photo) onQuitar;

  /// Solo para tests: reemplaza la cámara y la galería del teléfono.
  final Future<XFile?> Function(ImageSource origen) elegir;

  const AdminClaseFoto({
    super.key,
    required this.photo,
    required this.pie,
    required this.onSubir,
    required this.onQuitar,
    this.elegir = _elegirFoto,
  });

  @override
  State<AdminClaseFoto> createState() => _AdminClaseFotoState();
}

class _AdminClaseFotoState extends State<AdminClaseFoto> {
  bool _ocupada = false;

  Future<void> _ejecutar(
    Future<void> Function() accion, {
    required String error,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _ocupada = true);
    try {
      await accion();
    } catch (e) {
      debugPrint('❌ Foto de la clase: $e');
      messenger.showSnackBar(
        SnackBar(content: Text(error), backgroundColor: DashColors.red),
      );
    } finally {
      if (mounted) setState(() => _ocupada = false);
    }
  }

  Future<void> _subir(ImageSource origen) async {
    final messenger = ScaffoldMessenger.of(context);
    final XFile? imagen;
    try {
      imagen = await widget.elegir(origen);
    } on PlatformException catch (e) {
      debugPrint('❌ Foto de la clase: ${e.code}');
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            origen == ImageSource.camera
                ? 'No pudimos abrir la cámara. Revisa el permiso en los '
                      'ajustes del teléfono.'
                : 'No pudimos abrir tus fotos. Revisa el permiso en los '
                      'ajustes del teléfono.',
          ),
          backgroundColor: DashColors.red,
        ),
      );
      return;
    }
    if (imagen == null || !mounted) return;

    final archivo = imagen;
    await _ejecutar(() async {
      final esPng = archivo.name.toLowerCase().endsWith('.png');
      await widget.onSubir(
        await archivo.readAsBytes(),
        archivo.mimeType ?? (esPng ? 'image/png' : 'image/jpeg'),
      );
    }, error: 'No se pudo subir la foto. Inténtalo de nuevo.');
  }

  Future<void> _menu(ClassPhoto photo) async {
    final accion = await showDashSheet<_AccionFoto>(
      context,
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'FOTO DE LA CLASE',
            style: dashDisplay(size: 28, letterSpacing: 0.8),
          ),
          const SizedBox(height: 18),
          if (!kIsWeb) ...[
            DashButton(
              label: 'Tomar otra',
              icon: Icons.photo_camera_outlined,
              onPressed: () => Navigator.pop(ctx, _AccionFoto.camara),
            ),
            const SizedBox(height: 10),
          ],
          DashButton(
            label: 'Elegir de la galería',
            icon: Icons.photo_library_outlined,
            kind: DashButtonKind.secondary,
            onPressed: () => Navigator.pop(ctx, _AccionFoto.galeria),
          ),
          const SizedBox(height: 10),
          DashButton(
            label: 'Quitar foto',
            icon: Icons.delete_outline_rounded,
            kind: DashButtonKind.danger,
            onPressed: () => Navigator.pop(ctx, _AccionFoto.quitar),
          ),
        ],
      ),
    );
    if (!mounted) return;
    switch (accion) {
      case _AccionFoto.camara:
        await _subir(ImageSource.camera);
      case _AccionFoto.galeria:
        await _subir(ImageSource.gallery);
      case _AccionFoto.quitar:
        await _quitar(photo);
      case null:
        break;
    }
  }

  Future<void> _quitar(ClassPhoto photo) async {
    final ok = await showDashSheet<bool>(
      context,
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '¿QUITAR LA FOTO?',
            style: dashDisplay(size: 28, letterSpacing: 0.8),
          ),
          const SizedBox(height: 6),
          Text(
            'Se borra para ti y para quienes asistieron. No se puede '
            'recuperar.',
            style: TextStyle(fontSize: 14, color: DashColors.muted),
          ),
          const SizedBox(height: 18),
          DashButton(
            label: 'Sí, quitar',
            kind: DashButtonKind.danger,
            onPressed: () => Navigator.pop(ctx, true),
          ),
          const SizedBox(height: 10),
          DashButton(
            label: 'No',
            kind: DashButtonKind.secondary,
            onPressed: () => Navigator.pop(ctx, false),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _ejecutar(
      () => widget.onQuitar(photo),
      error: 'No se pudo quitar la foto. Inténtalo de nuevo.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final photo = widget.photo;
    if (photo == null) {
      return _PedirFoto(
        subiendo: _ocupada,
        onCamara: kIsWeb ? null : () => _subir(ImageSource.camera),
        onGaleria: () => _subir(ImageSource.gallery),
      );
    }

    final autor = photo.uploadedByName.trim().split(RegExp(r'\s+')).first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClassPhotoFrame(
          photo: photo,
          pie: widget.pie,
          autor: autor.isEmpty ? '' : 'Subida por $autor',
          ocupada: _ocupada,
          accion: _BotonMenu(onTap: () => _menu(photo)),
        ),
        const SizedBox(height: 10),
        ClassPhotoShareButton(photo: photo),
      ],
    );
  }
}

class _BotonMenu extends StatelessWidget {
  final VoidCallback onTap;

  const _BotonMenu({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Cambiar o quitar la foto',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 46,
          height: 46,
          child: Center(
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black.withValues(alpha: 0.55),
              ),
              child: const Icon(
                Icons.more_horiz_rounded,
                size: 20,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Recuadro punteado que pide la foto.
class _PedirFoto extends StatelessWidget {
  final bool subiendo;
  final VoidCallback? onCamara;
  final VoidCallback onGaleria;

  const _PedirFoto({
    required this.subiendo,
    required this.onCamara,
    required this.onGaleria,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _BordePunteado(
        DashColors.orange.withValues(alpha: 0.6),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
        decoration: BoxDecoration(
          color: DashColors.orange.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFFF7A1A), Color(0xFFE85A0A)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: DashColors.orange.withValues(alpha: 0.35),
                    blurRadius: 26,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: subiendo
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(
                        strokeWidth: 2.6,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(
                      Icons.photo_camera_outlined,
                      size: 28,
                      color: Colors.white,
                    ),
            ),
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                subiendo ? 'SUBIENDO LA FOTO…' : 'SUBE LA FOTO DE LA CLASE',
                style: dashDisplay(size: 23, letterSpacing: 0.9),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'Te ayuda a revisar quién vino, y la compartes al grupo desde '
              'aquí.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                color: DashColors.muted,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                if (onCamara != null) ...[
                  Expanded(
                    child: DashButton(
                      label: 'Cámara',
                      icon: Icons.photo_camera_outlined,
                      height: 44,
                      fontSize: 16,
                      onPressed: subiendo ? null : onCamara,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: DashButton(
                    label: 'Galería',
                    icon: Icons.photo_library_outlined,
                    kind: DashButtonKind.secondary,
                    height: 44,
                    fontSize: 16,
                    onPressed: subiendo ? null : onGaleria,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BordePunteado extends CustomPainter {
  final Color color;

  const _BordePunteado(this.color);

  static const _trazo = 5.0;
  static const _hueco = 4.0;

  @override
  void paint(Canvas canvas, Size size) {
    final pincel = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final borde = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)),
      );
    for (final tramo in borde.computeMetrics()) {
      for (var d = 0.0; d < tramo.length; d += _trazo + _hueco) {
        canvas.drawPath(
          tramo.extractPath(d, math.min(d + _trazo, tramo.length)),
          pincel,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_BordePunteado old) => old.color != color;
}
