# Peleadora en Mi camino (variante femenina del avatar)

**Fecha:** 2026-12-29 · **Rama:** `feat/hijos-apoderado` · **Aprobado por el usuario** en conversación.

## Problema
Las ilustraciones de Mi camino muestran siempre un luchador. Las alumnas (y las hijas de un apoderado) deben ver una peleadora.

## Decisiones
- **Ilustraciones:** tres nuevas, generadas con IA (Higgsfield, Seedream 5.5) a partir de cada ilustración masculina como referencia de pose/aura, y la primera aprobada como referencia de personaje. Personaje: cola de caballo alta, top deportivo negro, mismos shorts naranjos, mongkol, pra jiad y vendas. Fondo recortado localmente con `rembg` (modelo `isnet-anime`). Archivos `assets/growth/tier{1,2,3}_mujer_cut.webp`, 683×1024 RGBA, ≤ 90 KB. Yod Muay sigue usando la de Nak Su con tinte dorado.
- **Regla:** `GrowthTier.assetPara(sexo)` devuelve el asset femenino solo si `sexo == SexoAlumno.mujer`; hombre o sin sexo declarado → ilustración actual.
- **Sexo del perfil activo:** `AuthViewModel.perfilActivoSexo` = sexo del hijo activo, o del propio alumno. Lo usan Mi camino (Perfil: sexo propio, porque ahí el camino es del apoderado), la tarjeta Mi camino del inicio (perfil activo), el overlay de subida de rango y el avatar.
- **Fuera de alcance:** la tarjeta de rango del historial en el panel admin sigue con la ilustración masculina (no recibe el sexo del alumno).

## Verificación
Tests unitarios de `assetPara` y `perfilActivoSexo`; `flutter analyze` y suite completa; TestFlight 1.2.3 (2).
