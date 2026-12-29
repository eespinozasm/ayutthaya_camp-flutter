import 'package:ayutthaya_camp/features/growth/presentation/growth_tiers.dart';
import 'package:ayutthaya_camp/features/schedules/models/publico_clase.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GrowthTier.assetPara', () {
    test('una mujer ve a la peleadora de su tier', () {
      expect(
        growthTiers[0].assetPara(SexoAlumno.mujer),
        'assets/growth/tier1_mujer_cut.webp',
      );
      expect(
        growthTiers[2].assetPara(SexoAlumno.mujer),
        'assets/growth/tier3_mujer_cut.webp',
      );
    });

    test('hombre o sin sexo declarado siguen con el luchador', () {
      expect(
        growthTiers[0].assetPara(SexoAlumno.hombre),
        'assets/growth/tier1_cut.webp',
      );
      expect(growthTiers[1].assetPara(null), 'assets/growth/tier2_cut.webp');
    });

    test('Yod Muay reutiliza la ilustración de Nak Su en ambas versiones', () {
      final yod = growthTiers[3];
      expect(yod.assetPara(null), growthTiers[2].assetPara(null));
      expect(
        yod.assetPara(SexoAlumno.mujer),
        growthTiers[2].assetPara(SexoAlumno.mujer),
      );
      expect(yod.overlayDorado, isTrue);
    });
  });
}
