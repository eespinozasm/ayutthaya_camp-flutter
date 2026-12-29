import 'package:flutter/material.dart';

import '../../schedules/models/publico_clase.dart';

/// Parámetros visuales de cada tier, validados en el mockup
/// mockups/mi_camino_bounce.html (aprobado 2026-12-18).
class GrowthTier {
  final String nombre;
  final Color color;
  final String asset;

  /// Ilustración de la peleadora (alumnas e hijas).
  final String assetMujer;

  /// Overlay dorado para Yod Muay mientras no exista su ilustración propia.
  final bool overlayDorado;
  final Duration periodoRebote;
  final double amplitudRebote;
  final Duration periodoBalanceo;
  final double gradosBalanceo;
  final int brasas;

  const GrowthTier({
    required this.nombre,
    required this.color,
    required this.asset,
    required this.assetMujer,
    this.overlayDorado = false,
    required this.periodoRebote,
    required this.amplitudRebote,
    required this.periodoBalanceo,
    required this.gradosBalanceo,
    required this.brasas,
  });

  /// Asset según el sexo del perfil: solo una mujer ve a la peleadora;
  /// hombre o sin sexo declarado siguen con el luchador.
  String assetPara(SexoAlumno? sexo) =>
      sexo == SexoAlumno.mujer ? assetMujer : asset;

  /// Ilustración del tier lista para pintar, con el tinte dorado de
  /// Yod Muay aplicado cuando corresponde.
  Widget ilustracion({required double height, SexoAlumno? sexo}) {
    final imagen = Image.asset(
      assetPara(sexo),
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );
    if (!overlayDorado) return imagen;
    return ColorFiltered(
      colorFilter: ColorFilter.mode(
        color.withValues(alpha: 0.35),
        BlendMode.srcATop,
      ),
      child: imagen,
    );
  }
}

const growthTiers = [
  GrowthTier(
    nombre: 'Nak Rian',
    color: Color(0xFF6DA8FF),
    asset: 'assets/growth/tier1_cut.webp',
    assetMujer: 'assets/growth/tier1_mujer_cut.webp',
    periodoRebote: Duration(milliseconds: 950),
    amplitudRebote: 13,
    periodoBalanceo: Duration(milliseconds: 3400),
    gradosBalanceo: 1.0,
    brasas: 7,
  ),
  GrowthTier(
    nombre: 'Nak Muay',
    color: Color(0xFFFF6A00),
    asset: 'assets/growth/tier2_cut.webp',
    assetMujer: 'assets/growth/tier2_mujer_cut.webp',
    periodoRebote: Duration(milliseconds: 800),
    amplitudRebote: 18,
    periodoBalanceo: Duration(milliseconds: 2800),
    gradosBalanceo: 1.4,
    brasas: 16,
  ),
  GrowthTier(
    nombre: 'Nak Su',
    color: Color(0xFFE8689F),
    asset: 'assets/growth/tier3_cut.webp',
    assetMujer: 'assets/growth/tier3_mujer_cut.webp',
    periodoRebote: Duration(milliseconds: 680),
    amplitudRebote: 24,
    periodoBalanceo: Duration(milliseconds: 2200),
    gradosBalanceo: 1.8,
    brasas: 28,
  ),
  GrowthTier(
    nombre: 'Yod Muay',
    color: Color(0xFFD4AF37),
    // Sin ilustración propia aún: usa la del tier 3 con overlay dorado.
    asset: 'assets/growth/tier3_cut.webp',
    assetMujer: 'assets/growth/tier3_mujer_cut.webp',
    overlayDorado: true,
    periodoRebote: Duration(milliseconds: 620),
    amplitudRebote: 26,
    periodoBalanceo: Duration(milliseconds: 2000),
    gradosBalanceo: 2.0,
    brasas: 34,
  ),
];

/// Tier visual para un rango dado (índice global 0..15 → tier 0..3).
GrowthTier tierParaRango(int rankIndex) =>
    growthTiers[(rankIndex ~/ 4).clamp(0, growthTiers.length - 1)];
