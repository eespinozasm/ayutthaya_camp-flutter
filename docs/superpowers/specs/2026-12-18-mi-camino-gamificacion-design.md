# Mi Camino — Crecimiento gamificado del alumno

**Fecha:** 2026-12-18 · **Estado:** aprobado por Exequiel (brainstorm 2026-12-17/18)

## Objetivo

Darle al alumno una experiencia de progresión estilo Solo Leveling alimentada por sus clases asistidas: un tab propio con avatar que evoluciona, rangos Muay Thai, racha semanal, misiones y una pantalla dramática al subir de rango.

## Decisiones cerradas

| Tema | Decisión |
|---|---|
| Ubicación | Tab propio **"Mi Camino"** (5ª pestaña del shell, entre Inicio y Reservas) |
| Progresión | Se mantienen los 16 rangos Muay Thai existentes; sube **una división cada 8 clases asistidas** (antes 12). Máximo Yod Muay I = 120 clases. Retroactivo automático. |
| Avatar | **Ilustraciones anime del nak muay** generadas con IA (4 etapas, una por tier). El aura viene pintada en la imagen; Flutter agrega vida (respiración, pulso de brillo, partículas). Mientras no exista la 4ª imagen (Yod Muay), ese tier usa la ilustración del tier 3 con overlay dorado. Plan B permanente: avatar geométrico CustomPaint con la misma interfaz de widget. |
| Racha | Semanas consecutivas (lunes-domingo, hora local del dispositivo) con **≥1 clase asistida**. La semana en curso suma si ya entrenó y no rompe mientras no termine. |
| Misiones v1 | Fijas en código, semanales: 🥊 Primer golpe (1 clase), ⚡ Doble sesión (2), 🔥 Imparable (3). Completadas se iluminan; total histórico de misiones derivado del historial. |
| Arquitectura | **Todo derivado client-side** desde los bookings `attended` del usuario (enfoque A). Único estado persistido: `lastSeenRankIndex` en el doc del usuario. |
| Subida de rango | Overlay a pantalla completa al abrir Mi Camino si `rangoActual.index > lastSeenRankIndex`; se muestra una vez y actualiza el campo. Con el cambio 12→8, muchos alumnos lo verán en su primer ingreso (debut intencional). |

## Arquitectura

```
lib/features/growth/
├── domain/services/
│   ├── streak_service.dart      # pura: List<DateTime> → racha de semanas
│   └── mission_service.dart     # pura: asistencias de la semana → estado de misiones
└── presentation/
    ├── pages/mi_camino_page.dart
    ├── viewmodels/growth_viewmodel.dart   # ChangeNotifier; 1 query a bookings attended
    └── widgets/
        ├── fighter_avatar.dart   # ilustración por tier + efectos (respiración/brillo/partículas) + anillo de progreso
        ├── rank_progress_card.dart
        ├── streak_card.dart
        ├── mission_card.dart
        └── rank_up_overlay.dart
```

- `RankingService` (existente, `lib/core/services/`): `clasesPorDivision` 12 → **8**. Es el único cambio fuera de la feature junto con el tab en `shell_page.dart` y el registro del ViewModel en `app.dart`.
- La sección "Tu Progreso" del perfil **no se toca** en v1 (hereda el umbral 8 automáticamente).
- Firestore: sin colecciones nuevas ni cambios de reglas (el usuario ya puede escribir su propio doc; `lastSeenRankIndex` viaja ahí).

## Assets

- `assets/growth/tier1.webp … tier4.webp` (ilustraciones optimizadas, alto ≤1024px, ≤300 KB c/u; original en `assets/growth_raw/`, gitignored si pesa). Declarar en pubspec.
- Estado actual: tier1 (guardia, aura azul), tier2 (aura fuego), tier3 (rodillazo, aura carmesí) generadas y aprobadas; tier4 (Wai Kru dorado) pendiente de generación por el usuario.

## UI del tab (orden vertical)

1. Avatar protagonista: ilustración del tier con anillo de progreso hacia la próxima división (x/8) y efectos animados.
2. Rango: nombre en grande con glow del color del tier + "N clases para {siguiente}".
3. Racha: card 🔥 "N semanas entrenando" + hint para mantenerla.
4. Misiones de la semana: 3 cards; completadas con borde/check dorado y progreso (ej. 2/3).
5. Stats: total clases históricas · misiones cumplidas.

**Rank-up overlay:** fondo negro, destello radial del color del nuevo tier, ilustración del tier, "⬆ {RANGO}" con escala+glow, vibración háptica, botón "Continuar mi camino". Dismissible.

**Colores por tier:** Nak Rian azul `#6DA8FF` · Nak Muay naranja `#FF6A00` · Nak Su carmesí `#E8689F` · Yod Muay dorado `#D4AF37`.

## Estados y errores

- Cargando: shimmer. Error de red: mensaje + reintentar. Cero clases: estado motivacional ("Tu camino comienza con la primera clase") con avatar tier 1.
- Si la escritura de `lastSeenRankIndex` falla, el overlay podría repetirse en la próxima apertura: aceptable, no bloquea.

## Testing

- Unit: `StreakService` (sin clases, racha activa, rota, semana en curso, cruce de año), `MissionService` (0/1/2/3+ clases), `RankingService` actualizado al umbral 8 (ajustar tests existentes).
- Widget test básico de `MiCaminoPage` (estados vacío y con datos).
- `flutter analyze` + `dart format` + prueba manual en dispositivo.

## Fuera de alcance v1

Misiones configurables desde Firestore (evolución natural), stats tipo atributos, leaderboard entre alumnos, variante femenina del personaje (duplica el set de ilustraciones; decidir después).
