# Ayutthaya Camp — instrucciones para Claude

## Quién y cómo
- Dueño del proyecto: Exequiel (Kelo). Gimnasio de Muay Thai "Ayutthaya Camp", Chile.
- Responde SIEMPRE en español, con tildes. Identificadores y términos técnicos en su idioma original.
- Prefiere respuestas cortas que lleven con la conclusión. Antes de cambios visuales, muestra un preview
  (captura o maqueta) y espera aprobación. Cuando pida "avísame cuando esté listo", agenda un
  seguimiento y reporta el estado de web, Android e iOS.
- Los alumnos y el Kru usan la app a diario: nada llega a producción sin que Exequiel lo apruebe.

## Stack
- Flutter 3.41 / Dart 3, Provider, Clean Architecture (data/domain/presentation), cloud_firestore.
- Primitivas de UI en `lib/core/ui` (DashButton y DashSegmented van en MAYÚSCULAS; `dashDisplay`).
- Firebase prod `ayuthaya-camp`; QA `ayutthaya-camp-qa` (espejo, APP_ENV=qa, sin crons ni push).
- Cloud Functions en `functions/` (TypeScript, Node 22 obligatorio, `npm test`).
- Reglas en `firestore.rules`; pruebas de reglas con el emulador
  (`firebase emulators:exec --only firestore --project demo-reglas`).
- Scripts de administración en Python en `scripts/`, con `scripts/firebase-service-account.json` (prod,
  nunca se commitea).
- Web: login.ayutthayacamp.cl (manual: `flutter build web --release --dart-define=APP_ENV=prod` +
  `firebase deploy --only hosting --project ayuthaya-camp`).

## Reglas inquebrantables
- PRODUCCIÓN PROTEGIDA: jamás borrar ni modificar datos en prod por iniciativa propia. Si se pide,
  doble confirmación explícita. Los envíos masivos (push, anuncios) también se confirman antes.
- Nunca escribir el perfil de un usuario sin leerlo antes (hay reglas protectoras y una carrera conocida).
- Nunca desplegar índices con `--force`: prod tiene índices que no están en `firestore.indexes.json`.
- Reglas y functions a prod solo con aprobación explícita en el mismo mensaje.
- Jamás hacer fan-out a admins desde el cliente alumno: eso lo hacen triggers en functions.
- No crear usuarios en prod para probar: usar QA. Existe un alumno de prueba en prod para que el Kru
  vea la app como alumno.
- Notas de release sin `<` ni `>` (Apple las rechaza como HTML).
- Antes de cada release Android, verificar alineación 16 KB de los .so de 64 bits.
- Ninguna clave, token ni correo personal en archivos del repo: es público.

## Flujo de trabajo
- Rama por feature (`feat/…`, `fix/…`), tests primero cuando aplica, `flutter analyze` sin issues y
  `flutter test` completo en verde antes de abrir PR. Main no está protegido; se usa PR y merge por API.
- GitHub solo por REST (`gh api`). Repo `eespinozasm/ayutthaya_camp-flutter`.
- Release: subir versión en `pubspec.yaml` y `ios/fastlane/release_notes.txt` →
  `release.yml` por dispatch (platform=both|android|ios, app_env=prod) → Android queda en alpha y iOS en
  TestFlight → `promote.yml` (rollout=1.0) para Android → `testflight-status.yml` (version=X) hasta que la
  build esté VALID → `appstore.yml` envía a revisión con publicación automática. La web se publica a mano.
- Si un run no parte, revisar https://www.githubstatus.com antes de relanzar. Si un job macOS se cancela
  por "not acquired by Runner", relanzar solo iOS.
- Commits en español, imperativo, con prefijo (feat/fix/chore/ci).

## Modelo de datos (resumen)
- `users`: role student|admin; `accountType: 'dependent'` + `guardianUid` para hijos a cargo (sin email);
  `sexo` define público de clases (Muay Ying = peleadoras); `fcmTokens` es un mapa por dispositivo.
- `class_schedules` con `audience`; feriados entre semana usan el horario del sábado (decisión del dueño).
- `notifications` (push inmediato vía function) y `scheduled_notifications` (cron cada minuto, hora Chile).
- `announcements`: anuncios del admin, push + banner en inicio del alumno.
- Asistencia: confirmar = asistida hasta 20 min después del término; el Kru corrige.

## Estado y roadmap (actualizar al cerrar hitos)
- Última versión en prod: 1.2.4 (web, Android; iOS en revisión desde el 2026-12-31).
- Pagos (efectivo/transferencia/POS) vive en `feat/pagos`, solo QA y TestFlight 1.3.0; falta Webpay
  (trámite Transbank pendiente). Próximo paso: cargar la mensualidad por alumno que entregue Exequiel.
- Roadmap: edge-to-edge → notificaciones a alumnos segmentadas con foto → Webpay → gamificación.
- Documentación extendida en `docs/` y specs/planes en `docs/superpowers/`.
