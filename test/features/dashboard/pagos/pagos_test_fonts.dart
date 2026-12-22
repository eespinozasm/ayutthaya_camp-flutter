import 'dart:io';

import 'package:flutter/services.dart';

/// Carga en los tests las fuentes reales de la app (Barlow Condensed) y
/// Roboto, la fuente por defecto de Material.
///
/// Por defecto flutter_test dibuja todo con Ahem, donde cada letra es un
/// cuadrado del ancho de su tamaño: sirve para detectar overflows extremos,
/// pero hace que componentes compartidos pensados para tipografías
/// condensadas (como la tira de días) se desborden en 375 pt aunque en un
/// teléfono real quepan sobrados. Las pruebas de pantalla completa usan estas
/// fuentes para medir el layout como se vería en el dispositivo.
Future<void> cargarFuentesReales() async {
  await _cargar('BarlowCondensed', [
    'assets/fonts/BarlowCondensed-Bold.ttf',
    'assets/fonts/BarlowCondensed-ExtraBold.ttf',
  ]);

  final dirFuentes = _dirMaterialFonts();
  if (dirFuentes != null) {
    await _cargar('Roboto', [
      '$dirFuentes/roboto-regular.ttf',
      '$dirFuentes/roboto-medium.ttf',
      '$dirFuentes/roboto-bold.ttf',
    ]);
  }
}

Future<void> _cargar(String familia, List<String> rutas) async {
  final loader = FontLoader(familia);
  var alguna = false;
  for (final ruta in rutas) {
    final archivo = File(ruta);
    if (!archivo.existsSync()) continue;
    loader.addFont(
      Future.value(ByteData.sublistView(archivo.readAsBytesSync())),
    );
    alguna = true;
  }
  if (alguna) await loader.load();
}

/// Carpeta de fuentes Material dentro del SDK de Flutter, o null si no se
/// encuentra (entonces el texto normal sigue en Ahem).
String? _dirMaterialFonts() {
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 10; i++) {
    final candidata = Directory(
      '${dir.path}${Platform.pathSeparator}bin${Platform.pathSeparator}cache'
      '${Platform.pathSeparator}artifacts${Platform.pathSeparator}material_fonts',
    );
    if (candidata.existsSync()) return candidata.path;
    final padre = dir.parent;
    if (padre.path == dir.path) break;
    dir = padre;
  }
  return null;
}
