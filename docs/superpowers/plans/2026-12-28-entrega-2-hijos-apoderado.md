# Entrega 2: hijos a cargo de un apoderado · plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Que un apoderado cree a sus hijos desde su perfil, los agende, confirme su asistencia y haga su check-in, y que el Kru los vea como alumnos con su apoderado.

**Architecture:** Un hijo es un documento más de `users` (`accountType: 'dependent'`, `guardianUid`), sin cuenta de Auth. La app del alumno opera sobre un **perfil activo** (`AuthViewModel.perfilActivoId`), que por defecto es el uid del apoderado; `DashboardViewModel` se alimenta de él por `ChangeNotifierProxyProvider`. Las reglas aceptan "soy el apoderado" donde hoy exigen "soy el dueño". Las push a un hijo se escriben a nombre del apoderado con el nombre del hijo en el título.

**Tech Stack:** Flutter 3.41.7, Provider, cloud_firestore, fake_cloud_firestore, Cloud Functions (Node 22, node:test), `@firebase/rules-unit-testing` + emulador de Firestore.

**Spec:** `docs/superpowers/specs/2026-12-28-hijos-apoderado-y-publico-de-clases-design.md`.

## Desvíos respecto de la spec (hallados al mapear el código)

- No existían tests de reglas ni `@firebase/rules-unit-testing`: se agregan (Task 9).
- El QR no codifica al alumno: el alumno escanea el QR del gimnasio. Cambia solo el `userId`/`userName` que van a `processQRCheckIn`.
- La sección del perfil se llama "Datos personales", no "Cuenta". Mi familia va entre Mi Camino y Datos personales.
- `searchKey` no lo usa el buscador del panel (busca por nombre y correo en memoria). Se escribe igual, con el nombre, y el buscador suma el nombre del apoderado.
- Bug de entrega 1: `_checkPublico` deja pasar a un hijo a clases de "todos". Se corrige (Task 1).
- Membresía de un hijo nuevo: misma regla que un adulto (`AppFlags.freeAccessPhase ? 'active' : 'none'`), si no, en la fase libre no podría agendar.
- `payments` también exige dueño: se extiende a apoderado. `class_photos` (fotos de clase del hijo) y Storage quedan fuera: el apoderado no verá las fotos de clase del hijo hasta una entrega posterior.
- Anuncios: se omiten los dependientes al generar push (si no, el apoderado recibiría el anuncio una vez por hijo).

## Mapa de archivos

Nuevos:
- `lib/features/familia/models/hijo.dart` · modelo `Hijo` + `edadEn`.
- `lib/features/familia/services/familia_service.dart` · crear/editar/escuchar hijos.
- `lib/features/familia/presentation/widgets/perfil_selector.dart` · chips YO / MATEO.
- `lib/features/familia/presentation/widgets/mi_familia_section.dart` · sección del perfil.
- `lib/features/familia/presentation/widgets/hijo_sheet.dart` · hoja Agregar/Editar hijo/a.
- `functions/src/functions/dependientes.ts` · `resolverDestinatario`, `destinatarioDe`, `borrarDependientes`.
- `functions/src/functions/rules.test.ts` · tests de reglas (emulador).
- Tests Dart en `test/features/familia/`.

Modificados: `auth_viewmodel.dart`, `dashboard_viewmodel.dart`, `app/app.dart`, `dashboard_page.dart`, `agendar_page.dart`, `agendar_class_tile.dart` (etiqueta "Agendar a X"), `mis_clases_page.dart`, `qr_checkin_page.dart`, `pagos_page.dart`, `perfil_page.dart`, `perfil_widgets.dart`, `booking_service.dart`, `fcm_tokens.dart`, `announcement_service.dart`, `admin_alumnos_logic.dart`, `admin_alumnos_widgets.dart`, `admin_alumnos_page.dart`, `firestore.rules`, `attendance.ts`, `notifications.ts`, `adminNotifications.ts`, `confirmAccountDeletion.ts`, fakes de tests.

## Tareas

### Task 1: corregir `_checkPublico` (hijo en clase de todos)
- [ ] Test en `booking_service_test.dart`: dependiente reservando clase sin `audience` → lanza "solo adultos".
- [ ] Leer siempre el doc del usuario y aplicar `motivoBloqueo`.
- [ ] Commit `fix(agendar): el servicio también bloquea a un hijo en clases de adultos`.

### Task 2: modelo `Hijo` y `FamiliaService`
- [ ] `Hijo.fromDoc(id, data)`: `nombre`, `apellido`, `name`, `sex`, `birthDate`, `membershipStatus`, `planName`; `edadEn(DateTime hoy)`; `iniciales`.
- [ ] `FamiliaService({firestore})`: `Stream<List<Hijo>> watchHijos(guardianUid)` (where guardianUid, orden por nombre en cliente), `Future<String> crearHijo({guardianUid, schoolId, nombre, apellido, sexo, birthDate})` escribe `accountType 'dependent'`, `guardianUid`, `role 'student'`, `name`, `nombre`, `apellido`, `searchKey` (nombre en minúsculas), `sex`, `birthDate`, `membershipStatus` (regla de AppFlags), `schoolId`, `createdAt`, `updatedAt`; `editarHijo(id, {...})`.
- [ ] `datosHijoValidos`: nombre no vacío, nacimiento menor de 18 años.
- [ ] Tests con `FakeFirebaseFirestore`.
- [ ] Commit.

### Task 3: perfil activo en `AuthViewModel`
- [ ] Estado: `_hijos`, `_hijosSub`, `_perfilActivoId` (persistido en prefs `perfil_activo_<uid>`).
- [ ] Getters: `hijos`, `tieneHijos`, `perfilActivoId` (fallback uid), `perfilActivoEsHijo`, `hijoActivo`, `perfilActivoNombre`, `perfilActivoEmail` (siempre el del apoderado), `perfilAgendable` (del hijo activo si lo hay), `perfilActivoMembresia`, `perfilActivoVence`.
- [ ] `activarPerfil(String? id)` persiste y notifica; `_escucharHijos(uid)` tras cargar el rol (solo alumnos); si el id persistido ya no existe, vuelve a "yo". Reset en logout y en la rama sin usuario.
- [ ] Tests en `auth_viewmodel_test.dart` con fake firestore + prefs.
- [ ] Commit.

### Task 4: `DashboardViewModel` por perfil
- [ ] Constructor inyectable `({FirebaseAuth? auth, FirebaseFirestore? firestore})`; se elimina el listener de auth; `usarPerfil(String? id)` reemplaza `_onAuthChanged`.
- [ ] `_cargarDashboard` usa `_currentUid`; `crearPerfilSiFalta` solo si `_currentUid == _auth.currentUser?.uid`; contador `_generacion` para descartar cargas viejas.
- [ ] `app.dart`: `ChangeNotifierProxyProvider<AuthViewModel, DashboardViewModel>` con `update: (_, auth, vm) => vm!..usarPerfil(auth.perfilActivoId)`.
- [ ] Test unitario con fake firestore: cambiar de perfil recarga nombre y no crea perfil para un hijo.
- [ ] Commit.

### Task 5: selector de perfil + Inicio, Agendar, Mis clases, QR, Pagos
- [ ] `PerfilSelector` (chips con iniciales y nombre; "YO" primero). Test de widget.
- [ ] `dashboard_page.dart`: selector bajo el AppBar si `tieneHijos`; `_cargarCamino` con `perfilActivoId` y recarga al cambiar; `_AgendaSection` con `key: ValueKey(perfilId)` y stream del perfil activo; la campana sigue con el uid de Auth.
- [ ] `agendar_page.dart`: selector bajo el header; reservas/puntos y contador del perfil activo (resuscribir al cambiar); `ClassScheduleCard` key con el perfil; `_bookClass` con `perfilActivoId/Nombre/Email`; etiqueta "AGENDAR A MATEO" (nuevo parámetro `nombreHijo` en `AgendarClassTile`).
- [ ] `mis_clases_page.dart`: `_streamFor(perfilActivoId)`.
- [ ] `qr_checkin_page.dart`: `_registrarCheckIn` usa `context.read<AuthViewModel>()` (perfil activo); email del apoderado.
- [ ] `pagos_page.dart`: uid, estado y vencimiento del perfil activo.
- [ ] Fakes de tests (`agendar`, `misclases`, `pagos`) implementan los getters nuevos.
- [ ] Commit.

### Task 6: Mi familia en el perfil
- [ ] `HijoSheet` (nombre, apellido, nacimiento con date picker, `SexoSelector`; devuelve `DatosHijo`). Test de widget: no guarda sin nombre ni sin sexo.
- [ ] `MiFamiliaSection`: tarjetas (iniciales, nombre, edad, sexo, membresía, clases del mes/total vía `BookingViewModel.getUserBookings`), botones Agendar y Editar, botón "Agregar hijo/a", texto de ayuda. Test de widget con fakes.
- [ ] `PerfilView.miFamilia` (opcional) entre Mi Camino y Datos personales. `PerfilPage` lo arma y cierra con `PerfilPage.resultadoAgendar` cuando se pide agendar; `dashboard_page._abrirPerfil` navega a Agendar.
- [ ] Commit.

### Task 7: push a hijos (cliente) y anuncios
- [ ] `createPushForUser`: si el destinatario es dependiente, tokens del apoderado, `userId = guardianUid`, `forUserId`, título con "Nombre: ". Test en `fcm_tokens_test.dart`.
- [ ] `announcement_service.publish` omite dependientes. Test.
- [ ] Commit.

### Task 8: panel admin
- [ ] `AlumnoItem.guardianName`, `esHijo`, `subtitulo` ('Apoderado: X' o email); `buildAlumnos` resuelve el nombre del apoderado desde los docs; `filterAlumnos` busca también por apoderado. Tests.
- [ ] Fila y historial muestran `subtitulo`.
- [ ] Commit.

### Task 9: reglas de Firestore + tests con emulador
- [ ] `esApoderadoDe(userId)` helper; `users` read/create/update y `bookings` create/update/delete y `payments` read/create aceptan apoderado. En `users` create de dependiente: `accountType == 'dependent'`, `guardianUid == uid`, `role == 'student'`, sin `email`. En update por apoderado no se tocan `role`, `expirationDate`, `guardianUid`, `accountType`.
- [ ] `functions/src/functions/rules.test.ts` con los seis casos de la spec + listar mis hijos. Script `npm run test:rules` (emulador).
- [ ] Commit.

### Task 10: Cloud Functions
- [ ] `dependientes.ts`: `resolverDestinatario(userId, data)` puro + `destinatarioDe(db, userId)`; `borrarDependientes(db, guardianUid)` (reservas + docs).
- [ ] `attendance.sendPrompt` y `processScheduledNotifications` usan el destinatario resuelto (`forUserId`, prefijo en el título). `notifyAdminsOnUserCreated`: texto para hijos. `confirmAccountDeletion` borra dependientes antes del usuario.
- [ ] Tests `dependientes.test.ts` (puros) + `npm test` verde + `npm run lint`.
- [ ] Commit.

### Task 11: cierre
- [ ] `flutter analyze`, `flutter test`, tests de functions y de reglas.
- [ ] Desplegar reglas a QA; reglas a prod cuando el usuario lo apruebe (junto con el build que las usa).
- [ ] `release_notes.txt`, versión 1.2.3, TestFlight.
