import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Barras del sistema transparentes con iconos claros: la app dibuja su fondo
/// oscuro hasta los bordes del teléfono (pantalla completa) en iOS y Android.
///
/// En iOS los iconos de la barra de estado se deciden con `statusBarBrightness`
/// (Brightness.dark = iconos claros); en Android con `statusBarIconBrightness`.
const SystemUiOverlayStyle kDashSystemUiStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: Colors.transparent,
  systemNavigationBarIconBrightness: Brightness.light,
  systemNavigationBarDividerColor: Colors.transparent,
  systemNavigationBarContrastEnforced: false,
  systemStatusBarContrastEnforced: false,
);

/// Activa el modo pantalla completa y aplica [kDashSystemUiStyle]. Se llama
/// una vez al arrancar, antes de `runApp`.
Future<void> configureDashSystemUi() async {
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(kDashSystemUiStyle);
}
