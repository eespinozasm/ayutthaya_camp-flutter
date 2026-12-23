import 'package:flutter/material.dart';

/// Cinta "QA" en la esquina cuando la app usa el proyecto de pruebas, para no
/// confundir ese build con el real. No intercepta toques.
class QaBanner extends StatelessWidget {
  final bool activo;
  final Widget child;

  const QaBanner({super.key, required this.activo, required this.child});

  @override
  Widget build(BuildContext context) {
    if (!activo) return child;
    return Banner(
      message: 'QA',
      location: BannerLocation.topStart,
      child: child,
    );
  }
}
