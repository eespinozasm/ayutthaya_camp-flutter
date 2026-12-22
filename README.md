# Ayutthaya Camp

App del gimnasio de Muay Thai Ayutthaya Camp. Los alumnos reservan clases, confirman su asistencia y ven su progreso; el Kru y los coaches administran clases, alumnos y avisos desde la misma app.

Disponible en iOS, Android y web ([login.ayutthayacamp.cl](https://login.ayutthayacamp.cl)).

- [Qué hace](#qué-hace)
- [Modo de uso](#modo-de-uso)
- [Reglas de negocio](#reglas-de-negocio)
- [Tecnologías](#tecnologías)
- [Infraestructura](#infraestructura)
- [Estructura del código](#estructura-del-código)
- [Desarrollo local](#desarrollo-local)
- [Publicación](#publicación)
- [Seguridad y secretos](#seguridad-y-secretos)

## Qué hace

### Alumno

| Sección | Funciones |
|---|---|
| Inicio | Próxima clase, confirmación de asistencia, avisos del gimnasio y campana de notificaciones |
| Agendar | Clases por día con cupos, calendario mensual, feriados chilenos y clases suspendidas |
| Mis Clases | Próximas, completadas y canceladas; cancelar, confirmar asistencia y ver la foto de la clase |
| Escanear | Marca la asistencia con el QR del gimnasio (solo en el teléfono) |
| Mi Perfil | Datos, foto, contraseña, **Mi Camino** (rango, racha semanal y misiones) y eliminación de cuenta |
| Pagos | Oculta mientras dure el acceso libre (ver [Reglas de negocio](#reglas-de-negocio)) |

### Administrador (Kru y coaches)

| Sección | Funciones |
|---|---|
| Inicio | Resumen del día, clase en curso, alumnos nuevos y membresías por vencer |
| Alumnos | Búsqueda, filtros por estado y ficha con historial |
| Clases | Pasar lista, corregir asistencia, agregar a quien fue sin reservar, suspender una clase y subir la foto |
| Reportes | Diario, semanal y mensual |
| Perfil | Anuncios a alumnos, código QR del gimnasio, crear administradores y cambio de vista |

Un admin puede ver todas las clases o solo las que dicta. Los coaches que también entrenan alternan entre el panel y la app de alumno.

## Modo de uso

### Como alumno

1. Regístrate con tu correo y confírmalo desde el mensaje que te llega.
2. En **Agendar**, elige el día y reserva. Puedes cancelar hasta 24 horas antes.
3. Quince minutos antes recibes un aviso. Desde ese momento, confirma con el botón o escanea el QR del gimnasio.
4. Si se te olvida, tienes hasta 20 minutos después de que termina la clase. Te avisamos al terminar y otra vez a los 10 minutos.
5. Revisa tu rango y tu racha en **Mi Perfil → Mi Camino**.

### Como administrador

1. En **Clases**, toca una clase y luego **Pasar lista**. La marca de cada alumno se puede cambiar cuando quieras.
2. **Agregar alumno** suma a alguien registrado que fue sin reservar.
3. Al terminar, sube la foto con **Cámara** o **Galería** y compártela en el grupo con **Compartir foto**. Solo la ven los admins y quienes asistieron.
4. **Suspender** bloquea las reservas nuevas de esa clase en esa fecha.
5. En **Perfil → Anuncios a alumnos** envías un aviso con notificación.
6. **Perfil → Ver como alumno** aparece solo en las cuentas que también entrenan. Para volver: **Mi Perfil → Volver al panel admin**.

## Reglas de negocio

| Tema | Regla | Dónde se define |
|---|---|---|
| Duración | La primera clase del día dura 60 minutos; las demás, 90 | `attendance_window.dart` y `attendance.ts` |
| Confirmación | Desde 15 minutos antes de empezar hasta 20 después de terminar | los mismos dos archivos |
| Sin confirmar | La reserva pasa sola a "No asistió"; el Kru puede corregirla | `attendance.ts` |
| Clase suspendida | Las reservas se cancelan y no cuentan como inasistencia | `attendance.ts` |
| Feriados | De lunes a viernes se usa el horario del sábado | `chilean_holidays.dart` |
| Rangos | 16 rangos (4 niveles con 4 divisiones); se sube uno cada 8 clases asistidas | `ranking_service.dart` |
| Acceso libre | Con `AppFlags.freeAccessPhase = true` no se exige membresía y Pagos queda oculto | `app_constants.dart` |

> La ventana de asistencia está escrita en la app **y** en el servidor. Si cambias una, cambia la otra.

## Tecnologías

| Capa | Tecnología |
|---|---|
| App | Flutter y Dart, con Provider para el estado |
| Backend | Cloud Functions v2 en TypeScript (Node.js 22) |
| Base de datos | Cloud Firestore |
| Archivos | Firebase Storage |
| Cuentas | Firebase Authentication (correo y contraseña) |
| Notificaciones | Firebase Cloud Messaging; en iOS, a través de APNs |
| Correos | Resend |
| Integración continua | GitHub Actions y Fastlane (Ruby) |
| Scripts de administración | Python y Bash |

## Infraestructura

```mermaid
flowchart LR
  App[App iOS, Android y web] --> Auth[Firebase Auth]
  App --> FS[(Firestore)]
  App --> ST[(Storage)]
  App --> CF[Cloud Functions]
  FS -- cambios --> CF
  Cron[Cloud Scheduler] --> CF
  CF --> FCM[FCM y APNs] --> Tel[Teléfonos]
  CF --> Resend[Resend] --> Mail[Correo]
```

### Entornos

| Entorno | Proyecto Firebase | Cómo se usa |
|---|---|---|
| Producción | `ayuthaya-camp` | Por defecto |
| QA | `ayutthaya-camp-qa` | `--dart-define=APP_ENV=qa` |

QA contiene una copia de datos reales: no despliegues ahí las funciones programadas.

### Colecciones de Firestore

| Colección | Contenido |
|---|---|
| `users` | Perfil, rol, estado de membresía y teléfonos registrados para notificaciones |
| `class_schedules` | Horarios; `capacity_tracking` lleva los cupos por fecha |
| `schedule_overrides` | Clases suspendidas en una fecha |
| `bookings` | Reservas y asistencia |
| `class_photos` | Foto de cada clase y quiénes pueden verla |
| `announcements` | Anuncios a los alumnos |
| `notifications`, `scheduled_notifications` | Cola de envíos inmediatos y programados |
| `plans`, `payments` | Planes y pagos |
| `schools` | Escuelas disponibles al registrarse |
| `config` | Configuración remota y modo mantenimiento |
| `beta_signups` | Inscripciones a la beta de Android |

### Cloud Functions

| Función | Se activa | Qué hace |
|---|---|---|
| `closeAttendance` | Cada 5 minutos | Avisa al terminar la clase y cierra la asistencia |
| `processScheduledNotifications` | Cada minuto | Envía los recordatorios de clase |
| `cleanupOldNotifications` | Todos los días a las 2:00 | Borra avisos enviados hace más de 30 días |
| `sendImmediateNotification` | Aviso nuevo | Envía la notificación a los teléfonos |
| `notifyAdminsOnUserCreated`, `…BookingCreated`, `…PaymentCreated` | Registro nuevo | Avisa a los admins |
| `onClassPhotoWritten`, `onBookingAttendanceChanged` | Cambio de foto o asistencia | Mantiene la lista de quienes ven la foto |
| `sendVerificationEmail`, `sendPasswordResetEmail` | Desde la app | Correos de cuenta |
| `requestAccountDeletion`, `confirmAccountDeletion` | Desde la app y el correo | Elimina la cuenta con doble confirmación |
| `createAdminUser` | Desde el panel | Crea un admin con contraseña temporal |
| `joinBeta` | Web `/beta` | Inscribe a la beta de Android |

## Estructura del código

```
lib/
├── app/             Inicio de la app, rutas y tema
├── core/
│   ├── config/      Constantes y funciones activables
│   ├── services/    Notificaciones, asistencia, feriados, rangos
│   └── ui/          Componentes visuales compartidos (dash_*)
└── features/        Una carpeta por área: auth, dashboard, admin, bookings,
                     class_photos, growth, notifications, announcements…
functions/src/       Cloud Functions y sus tests
test/                Tests de la app, con la misma estructura que lib/
ios/fastlane/        Compilación, firma y publicación en Apple
.github/workflows/   Integración continua y publicación
scripts/             Tareas de administración; varias escriben en producción
firestore.rules, storage.rules, firestore.indexes.json
```

## Desarrollo local

Necesitas Flutter 3.35 o superior (GitHub Actions usa 3.41.7), Java 17, Node.js 22 y Firebase CLI. Para compilar iOS, también una Mac con Xcode 26.

```bash
flutter pub get
flutter run --dart-define=APP_ENV=qa   # contra QA
flutter run                            # contra PRODUCCIÓN
```

Antes de subir cambios:

```bash
dart format lib test
flutter analyze
flutter test --test-randomize-ordering-seed=random
```

Backend:

```bash
cd functions && npm install && npm test   # lógica
cd .. && firebase emulators:exec --only firestore --project demo-ayutthaya \
  "node --test functions/lib/functions"   # con base de datos simulada
```

## Publicación

El mismo archivo que se prueba es el que se publica; para producción no se vuelve a compilar.

1. **Probar.** El workflow **Release** sube la app a TestFlight (iOS) o a la prueba cerrada de Google Play (Android).

   ```bash
   gh workflow run release.yml --ref <rama> -f platform=ios -f app_env=prod
   ```

2. **Preparar.** Si la versión de `pubspec.yaml` ya está publicada, súbela con `./scripts/versioning.sh bump patch`. Actualiza también `ios/fastlane/release_notes.txt`.
3. **Publicar.** Un pull request de `main` a `prd` envía el último build de TestFlight a revisión de Apple y promueve la versión de Android a producción.

Si el último build de TestFlight es de QA, sube uno de producción antes de publicar.

El backend se despliega aparte y por partes:

```bash
cd functions && npm run build && cd ..
firebase deploy --only firestore:rules,storage,functions:<nombre> --project ayuthaya-camp
```

En un proyecto nuevo, las reglas de Storage necesitan que la cuenta de servicio de Firebase Storage tenga el rol `roles/firebaserules.firestoreServiceAgent`. Sin él, los admins no pueden subir fotos.

## Seguridad y secretos

- Las claves de firma, las cuentas de servicio y las llaves de Apple no se guardan en el repositorio: están en los secretos de GitHub Actions y en el equipo de quien publica.
- `.env` se incluye dentro de la app, así que solo puede tener valores públicos.
- El acceso a los datos lo deciden `firestore.rules` y `storage.rules`, no la app.
- Los scripts que borran o modifican usuarios actúan sobre datos reales: revisa a qué proyecto apuntan antes de ejecutarlos.
