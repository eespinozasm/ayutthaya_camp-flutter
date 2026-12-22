import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import 'pagos_logic.dart';

/// Comprobante elegido por el alumno: en móvil llega como [file]; en web,
/// como [bytes] con su [nombre].
class ComprobanteElegido {
  final File? file;
  final Uint8List? bytes;
  final String? nombre;

  const ComprobanteElegido({this.file, this.bytes, this.nombre});

  /// Nombre para mostrar: el de la web o el último tramo de la ruta.
  String get nombreVisible {
    if (bytes != null && nombre != null) return nombre!;
    final ruta = file?.path;
    if (ruta == null) return '';
    return ruta.split(RegExp(r'[\\/]')).last;
  }

  bool get esPdf => nombreVisible.toLowerCase().endsWith('.pdf');
}

/// Resultado de abrir un selector: comprobante, cancelación o un aviso que
/// la hoja muestra dentro de sí misma.
class ResultadoSeleccion {
  final ComprobanteElegido? comprobante;
  final String? aviso;

  /// El aviso es por un permiso denegado de forma permanente: la hoja ofrece
  /// abrir los ajustes del sistema.
  final bool ofrecerAjustes;

  const ResultadoSeleccion._({
    this.comprobante,
    this.aviso,
    this.ofrecerAjustes = false,
  });

  const ResultadoSeleccion.elegido(ComprobanteElegido comprobante)
    : this._(comprobante: comprobante);

  /// El usuario cerró el selector sin elegir nada.
  const ResultadoSeleccion.cancelado() : this._();

  const ResultadoSeleccion.error(String aviso) : this._(aviso: aviso);

  const ResultadoSeleccion.permisoDenegado(String aviso)
    : this._(aviso: aviso, ofrecerAjustes: true);
}

/// Origen del comprobante. La hoja de pago depende de esta interfaz para
/// poder probarse sin plugins.
abstract class SelectorComprobante {
  Future<ResultadoSeleccion> galeria();
  Future<ResultadoSeleccion> documento();
  Future<ResultadoSeleccion> camara();
  Future<void> abrirAjustes();
}

/// Implementación real: image_picker, file_picker y permission_handler, con
/// los mismos permisos y mensajes de siempre.
class SelectorComprobanteReal implements SelectorComprobante {
  final ImagePicker _picker = ImagePicker();

  @override
  Future<void> abrirAjustes() async {
    await openAppSettings();
  }

  Future<bool> _permisoAlmacenamiento(void Function(String) avisar) async {
    if (kIsWeb) return true;

    // Android 13+ (API 33+)
    if (await Permission.photos.isGranted) return true;

    var status = await Permission.photos.request();
    if (status.isGranted) return true;

    // Android 12 e inferiores
    status = await Permission.storage.request();

    if (status.isPermanentlyDenied) {
      avisar(
        'Necesitas habilitar los permisos de almacenamiento en la configuración',
      );
      return false;
    }
    return status.isGranted;
  }

  Future<bool> _permisoCamara(void Function(String) avisar) async {
    if (kIsWeb) return true;

    if (await Permission.camera.isGranted) return true;

    final status = await Permission.camera.request();

    if (status.isPermanentlyDenied) {
      avisar('Necesitas habilitar los permisos de cámara en la configuración');
      return false;
    }
    return status.isGranted;
  }

  Future<ResultadoSeleccion> _imagen(ImageSource fuente) async {
    final XFile? imagen = await _picker.pickImage(
      source: fuente,
      maxWidth: 1920,
      maxHeight: 1080,
      imageQuality: 85,
    );
    if (imagen == null) return const ResultadoSeleccion.cancelado();

    if (kIsWeb) {
      final bytes = await imagen.readAsBytes();
      return ResultadoSeleccion.elegido(
        ComprobanteElegido(bytes: bytes, nombre: imagen.name),
      );
    }
    return ResultadoSeleccion.elegido(
      ComprobanteElegido(file: File(imagen.path)),
    );
  }

  @override
  Future<ResultadoSeleccion> galeria() async {
    try {
      String? permisoAviso;
      if (!await _permisoAlmacenamiento((m) => permisoAviso = m)) {
        return permisoAviso == null
            ? const ResultadoSeleccion.cancelado()
            : ResultadoSeleccion.permisoDenegado(permisoAviso!);
      }
      return await _imagen(ImageSource.gallery);
    } catch (e) {
      debugPrint('Error al seleccionar imagen: $e');
      return ResultadoSeleccion.error(
        'Error al seleccionar imagen: ${limpiarMensajeError(e)}',
      );
    }
  }

  @override
  Future<ResultadoSeleccion> camara() async {
    try {
      String? permisoAviso;
      if (!await _permisoCamara((m) => permisoAviso = m)) {
        return permisoAviso == null
            ? const ResultadoSeleccion.cancelado()
            : ResultadoSeleccion.permisoDenegado(permisoAviso!);
      }
      return await _imagen(ImageSource.camera);
    } catch (e) {
      debugPrint('Error al tomar foto: $e');
      return ResultadoSeleccion.error(
        'Error al tomar foto: ${limpiarMensajeError(e)}',
      );
    }
  }

  @override
  Future<ResultadoSeleccion> documento() async {
    try {
      debugPrint('=== _pickDocument iniciado ===');
      debugPrint('Plataforma: ${kIsWeb ? "Web" : "Móvil"}');

      String? permisoAviso;
      if (!kIsWeb && !await _permisoAlmacenamiento((m) => permisoAviso = m)) {
        debugPrint('❌ Permiso de almacenamiento denegado');
        return permisoAviso == null
            ? const ResultadoSeleccion.cancelado()
            : ResultadoSeleccion.permisoDenegado(permisoAviso!);
      }

      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
        withData: kIsWeb, // Solo cargar bytes en web
      );

      if (result == null) {
        debugPrint('Usuario canceló la selección de archivo');
        return const ResultadoSeleccion.cancelado();
      }

      final archivo = result.files.single;
      debugPrint('Archivo seleccionado: ${archivo.name} (${archivo.size} B)');

      if (kIsWeb) {
        final bytes = archivo.bytes;
        if (bytes == null) {
          debugPrint('❌ ERROR: Bytes del archivo son null');
          return const ResultadoSeleccion.error(
            'Error: No se pudo leer el archivo',
          );
        }
        return ResultadoSeleccion.elegido(
          ComprobanteElegido(bytes: bytes, nombre: archivo.name),
        );
      }

      final path = archivo.path;
      if (path == null) {
        debugPrint('❌ ERROR: Path del archivo es null');
        return const ResultadoSeleccion.error(
          'Error: No se pudo obtener la ruta del archivo',
        );
      }
      return ResultadoSeleccion.elegido(ComprobanteElegido(file: File(path)));
    } catch (e, stackTrace) {
      debugPrint('❌ ERROR en _pickDocument: $e');
      debugPrint('StackTrace: $stackTrace');
      return ResultadoSeleccion.error(
        'Error al seleccionar documento: ${limpiarMensajeError(e)}',
      );
    }
  }
}
