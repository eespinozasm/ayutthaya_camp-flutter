import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';

import '../../../core/ui/dash_components.dart';
import '../../../core/ui/dash_style.dart';
import '../models/class_photo.dart';

/// Foto de la clase recortada al ancho de la tarjeta. Al tocarla se abre
/// completa, con zoom, para reconocer a cada persona.
class ClassPhotoFrame extends StatelessWidget {
  final ClassPhoto photo;
  final double aspectRatio;
  final String pie;
  final String autor;

  /// Botón sobre la esquina superior derecha.
  final Widget? accion;

  /// Cubre la foto con un indicador mientras se cambia o se quita.
  final bool ocupada;

  const ClassPhotoFrame({
    super.key,
    required this.photo,
    this.aspectRatio = 1.65,
    this.pie = '',
    this.autor = '',
    this.accion,
    this.ocupada = false,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              button: true,
              label: 'Ver la foto de la clase',
              child: GestureDetector(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    fullscreenDialog: true,
                    builder: (_) => ClassPhotoViewer(photo: photo, pie: pie),
                  ),
                ),
                child: LayoutBuilder(
                  builder: (context, box) => Image.network(
                    photo.url,
                    fit: BoxFit.cover,
                    // Decodificar al tamaño visible: en el historial puede
                    // haber muchas fotos a la vez.
                    cacheWidth:
                        (box.maxWidth * MediaQuery.devicePixelRatioOf(context))
                            .round(),
                    loadingBuilder: (_, child, progress) => progress == null
                        ? child
                        : const _Fondo(child: _Cargando()),
                    errorBuilder: (_, __, ___) => const _Fondo(
                      child: Icon(
                        Icons.broken_image_outlined,
                        size: 34,
                        color: Colors.white38,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (pie.isNotEmpty || autor.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 26, 12, 10),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.8),
                        ],
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Pie(pie, Colors.white),
                        if (autor.isNotEmpty)
                          _Pie(autor, Colors.white.withValues(alpha: 0.65)),
                      ],
                    ),
                  ),
                ),
              ),
            if (accion != null) Positioned(right: 4, top: 4, child: accion!),
            if (ocupada)
              ColoredBox(
                color: Colors.black.withValues(alpha: 0.6),
                child: const _Cargando(),
              ),
          ],
        ),
      ),
    );
  }
}

class _Pie extends StatelessWidget {
  final String texto;
  final Color color;

  const _Pie(this.texto, this.color);

  @override
  Widget build(BuildContext context) => Text(
    texto,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(fontSize: 12.5, color: color),
  );
}

class _Fondo extends StatelessWidget {
  final Widget child;

  const _Fondo({required this.child});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.white.withValues(alpha: 0.05),
    child: Center(child: child),
  );
}

class _Cargando extends StatelessWidget {
  const _Cargando();

  @override
  Widget build(BuildContext context) => const Center(
    child: SizedBox(
      width: 28,
      height: 28,
      child: CircularProgressIndicator(
        strokeWidth: 2.6,
        color: DashColors.orange,
      ),
    ),
  );
}

/// Foto a pantalla completa, con zoom.
class ClassPhotoViewer extends StatelessWidget {
  final ClassPhoto photo;
  final String pie;

  const ClassPhotoViewer({super.key, required this.photo, this.pie = ''});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          InteractiveViewer(
            maxScale: 5,
            child: Image.network(
              photo.url,
              fit: BoxFit.contain,
              loadingBuilder: (_, child, progress) =>
                  progress == null ? child : const _Cargando(),
              errorBuilder: (_, __, ___) => const Center(
                child: Text(
                  'No pudimos cargar la foto.',
                  style: TextStyle(color: Colors.white60),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 8, 0),
                child: Row(
                  children: [
                    Expanded(child: _Pie(pie, Colors.white70)),
                    IconButton(
                      tooltip: 'Cerrar',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Abre el menú de compartir del teléfono (WhatsApp, etc.) con la foto.
/// [origen] es de dónde sale el menú: el iPad lo exige.
Future<void> compartirClassPhoto(ClassPhoto photo, {Rect? origen}) async {
  final respuesta = await http.get(Uri.parse(photo.url));
  if (respuesta.statusCode != 200) {
    throw Exception('Foto no disponible (${respuesta.statusCode})');
  }
  final nombre = 'clase_${photo.id.split('_').last}.jpg';
  await SharePlus.instance.share(
    ShareParams(
      files: [
        XFile.fromData(
          respuesta.bodyBytes,
          mimeType: respuesta.headers['content-type'] ?? 'image/jpeg',
          name: nombre,
        ),
      ],
      fileNameOverrides: [nombre],
      sharePositionOrigin: origen,
    ),
  );
}

/// Botón que comparte la foto y muestra el avance mientras la descarga.
class ClassPhotoShareButton extends StatefulWidget {
  final ClassPhoto photo;
  final String label;
  final DashButtonKind kind;
  final double height;
  final double fontSize;

  /// Solo para tests: reemplaza el menú del sistema.
  final Future<void> Function(ClassPhoto photo, {Rect? origen}) compartir;

  const ClassPhotoShareButton({
    super.key,
    required this.photo,
    this.label = 'Compartir foto',
    this.kind = DashButtonKind.primary,
    this.height = 44,
    this.fontSize = 16,
    this.compartir = compartirClassPhoto,
  });

  @override
  State<ClassPhotoShareButton> createState() => _ClassPhotoShareButtonState();
}

class _ClassPhotoShareButtonState extends State<ClassPhotoShareButton> {
  bool _preparando = false;

  Future<void> _compartir() async {
    final box = context.findRenderObject() as RenderBox?;
    final origen = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _preparando = true);
    try {
      await widget.compartir(widget.photo, origen: origen);
    } catch (e) {
      debugPrint('❌ Error compartiendo la foto: $e');
      messenger.showSnackBar(
        const SnackBar(
          content: Text('No se pudo compartir la foto. Inténtalo de nuevo.'),
          backgroundColor: DashColors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _preparando = false);
    }
  }

  @override
  Widget build(BuildContext context) => DashButton(
    label: widget.label,
    icon: Icons.ios_share_rounded,
    kind: widget.kind,
    height: widget.height,
    fontSize: widget.fontSize,
    loading: _preparando,
    onPressed: _compartir,
  );
}
