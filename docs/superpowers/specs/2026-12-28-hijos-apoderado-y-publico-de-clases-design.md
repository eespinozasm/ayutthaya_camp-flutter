# Hijos a cargo de un apoderado y público de las clases

Fecha: 2026-12-28 · Estado: en revisión · Mockup: `mockups/hijos_perfil.html`

## Problema

La app asume que una cuenta de Firebase Auth es un alumno: el documento en
`users/{uid}` lleva el mismo id que la cuenta y de él cuelgan reservas,
asistencia, membresía, pagos, Mi Camino y notificaciones. Las reglas de
Firestore refuerzan eso (solo puedes crear tu propio documento y reservar
con tu propio uid).

Parte un horario de niños. Los niños no tienen teléfono ni correo, así que
no pueden tener cuenta. Quien los inscribe es el padre, madre o tutor, que
puede además ser alumno regular. Hace falta separar "quién inicia sesión"
de "quién entrena".

Además, el sábado habrá una clase solo para mujeres (Muay Ying). Hoy la app
no sabe el sexo de nadie ni a quién va dirigida cada clase.

## Decisiones tomadas con el usuario

- Los hijos son **perfiles dependientes** bajo la cuenta del apoderado, sin
  cuenta de Auth propia (opción 1 de las tres evaluadas).
- **El apoderado crea a sus hijos** desde su perfil. El panel admin no los
  crea en esta etapa.
- **El apoderado agenda y confirma** la asistencia de sus hijos desde su
  teléfono, igual que un alumno adulto.
- El **sexo** pasa a ser obligatorio en el registro y en cada hijo.
- Cada clase del horario declara su **público**: todos, mujeres o niños.
  Los hijos solo pueden agendar clases de niños. Muay Ying es una clase de
  público "mujeres"; el cambio de nombre es un dato del horario, no código.

## Alcance

Dos entregas, en este orden. La primera no depende de la segunda y permite
publicar Muay Ying de inmediato.

**Entrega 1: sexo y público de las clases.**
Sexo en el registro, sexo pedido una vez a las cuentas existentes, campo
`audience` en los horarios con su editor en el panel admin, y filtro al
agendar.

**Entrega 2: hijos a cargo de un apoderado.**
Modelo de dependiente, reglas, sección "Mi familia" en el perfil, perfil
activo con selector, reservas, confirmación, QR, Mi Camino y pagos como el
hijo, push al apoderado, y "Apoderado: X" en el panel admin.

Fuera de alcance: crear hijos desde el panel admin, rangos de edad por
clase, varios apoderados por hijo, que un hijo pase a tener cuenta propia.

## Modelo de datos

### `users/{id}`: campos nuevos

| Campo | Tipo | Quién lo lleva | Notas |
|---|---|---|---|
| `sex` | `'female' \| 'male'` | todos los alumnos | obligatorio en registro y en hijos; a cuentas existentes se pide una vez |
| `accountType` | `'account' \| 'dependent'` | todos | ausente = `'account'` (compatibilidad con datos actuales) |
| `guardianUid` | string | solo dependientes | uid del apoderado; es el único vínculo |
| `birthDate` | Timestamp | solo dependientes | para mostrar la edad; los adultos ya tienen `nacimiento` opcional en el perfil |

Un dependiente es un documento más de `users`, con id generado por
Firestore (nunca un uid de Auth), `role: 'student'`, `membershipStatus:
'none'`, `schoolId` copiado del apoderado, `email` ausente y `searchKey`
con el nombre en minúsculas (hoy `searchKey` es el correo; el buscador del
panel admin busca por `searchKey`, así que los hijos se encuentran por
nombre). Todo lo que hoy funciona "por userId" (reservas, asistencia,
membresía, pagos, Mi Camino) funciona sin cambios para un dependiente,
porque sigue siendo un documento de `users`.

### `schedules/{id}`: campo nuevo

| Campo | Valores | Notas |
|---|---|---|
| `audience` | `'all' \| 'women' \| 'kids'` | ausente = `'all'` |

### Quién puede agendar qué

| Perfil activo | `all` | `women` | `kids` |
|---|---|---|---|
| Adulto hombre | sí | no | no |
| Adulto mujer | sí | sí | no |
| Hijo (cualquier sexo) | no | no | sí |

La regla vive en una función pura `puedeAgendar(perfil, clase)` en
`lib/features/bookings/services/` con tests unitarios, y la usan la lista
de agendar (muestra la clase bloqueada con el motivo), el servicio de
reservas (rechaza) y el check-in por QR (rechaza). El admin que agrega a un
alumno a una clase desde el panel no pasa por esta regla: el Kru decide.

## Reglas de Firestore

- `users` **crear**: además del caso actual (mi propio documento), un
  usuario autenticado puede crear un documento cuyo id no sea su uid si
  `accountType == 'dependent'`, `guardianUid == request.auth.uid`,
  `role == 'student'`, sin `email`, y con las mismas restricciones de
  membresía y campos del servidor que hoy.
- `users` **leer** y **actualizar**: se agrega el caso "soy el apoderado"
  (`resource.data.guardianUid == request.auth.uid`) con las mismas
  limitaciones que tiene el propio usuario sobre su documento (no toca
  `role`, no activa membresía, no cambia `guardianUid` ni `accountType`).
- `bookings` **crear/actualizar**: donde hoy se exige
  `userId == request.auth.uid` se acepta también que
  `get(users/userId).guardianUid == request.auth.uid`.
- `notifications`: sin cambios (ver Push).
- Los tests de reglas en `functions/src/functions/rules.test.ts` cubren:
  crear hijo propio (ok), crear hijo para otro apoderado (falla), hijo con
  `role: 'admin'` (falla), reservar por mi hijo (ok), reservar por un hijo
  ajeno (falla), activar membresía de mi hijo desde el cliente (falla).

Las reglas se despliegan en QA primero y en prod junto con la versión que
las usa, como con la protección del perfil.

## App del alumno

### Registro y cuentas existentes (entrega 1)

- `register_page.dart`: selector Mujer / Hombre, obligatorio, entre el
  correo y la contraseña, con la línea "Define qué clases puedes agendar".
  Se guarda como `sex` al crear el documento.
- Cuentas existentes sin `sex`: al entrar, una hoja de una sola pregunta
  (mismo selector) que no se puede cerrar sin responder. Se muestra desde
  el guard de sesión, después del cambio de contraseña obligatorio y antes
  del recorrido. Los admins no la ven (no agendan).
- `perfil_inicial.dart` no cambia: una cuenta recuperada sin perfil cae en
  la misma hoja.

### Perfil activo (entrega 2)

Concepto nuevo: **perfil activo**, el documento de `users` sobre el que la
app opera. Por defecto es el del apoderado (su uid). Vive en
`AuthViewModel` como `activeProfileId` y `activeProfile` (datos del doc),
se persiste en SharedPreferences por uid, y se reinicia al cerrar sesión.

`DashboardViewModel` hoy se reinicia cuando cambia el uid de Auth;
pasa a reiniciarse cuando cambia `activeProfileId`. Todo lo que hoy lee
`FirebaseAuth.instance.currentUser!.uid` para datos del alumno (inicio,
agendar, mis clases, Mi Camino, QR de check-in, pagos) pasa a leer
`activeProfileId`. La pestaña Perfil es la excepción: siempre muestra al
apoderado, con su sección Mi familia.

Selector de perfil: una fila de chips (avatar + nombre) en la cabecera de
Inicio y de Agendar, solo si el apoderado tiene al menos un hijo. Cambiar
de chip cambia el perfil activo en toda la app. Un hijo activo se nota
también en la barra: el título de Inicio dice "Hola, Mateo" y el QR lleva
su nombre.

### Mi familia (entrega 2)

- Nueva sección en el perfil, arriba de Cuenta. Lista a los hijos
  (`users` donde `guardianUid == uid`, listener en tiempo real). Cada
  tarjeta: iniciales, nombre, edad, sexo, plan o "sin membresía", clases
  del mes y en total (de `bookings` del hijo), próxima clase, botón
  Agendar (activa el perfil y va a Agendar) y botón editar.
- Hoja Agregar hijo/a: nombre, apellido, fecha de nacimiento (menor de 18;
  no se valida más que eso), sexo. Sin correo ni teléfono. Guardar crea el
  documento dependiente y lo deja como perfil activo.
- Editar: los mismos campos. No hay borrar en esta etapa; el Kru lo
  desactiva desde el panel si hace falta.
- Un apoderado puede no ser alumno: su propia tarjeta en Inicio muestra
  "sin membresía" y la app no lo empuja a matricularse mientras tenga un
  hijo con membresía activa (`membership_guard.dart` mira el perfil
  activo, no la cuenta).

### Agendar, confirmar, QR, Mi Camino, pagos (entrega 2)

Operan sobre el perfil activo sin lógica nueva, salvo:

- Agendar: filtra con `puedeAgendar`; las clases no permitidas se muestran
  bloqueadas con el motivo (mockup, pantalla 4). El botón dice "Agendar a
  Mateo" cuando el perfil activo es un hijo.
- Confirmar asistencia: la regla de los 20 minutos tras el término se
  aplica igual; confirma el apoderado desde su teléfono.
- QR: `qr_checkin_page.dart` codifica el id del perfil activo. El Kru
  escanea el teléfono del apoderado una vez por alumno.
- Pagos (feat/pagos): el admin registra efectivo/transferencia/POS sobre
  el alumno que elige, hijos incluidos. Webpay, cuando llegue, cobra al
  apoderado y activa la membresía del perfil activo.

## Panel admin

- Horarios (entrega 1): campo Público (Todos / Mujeres / Niños) en el
  formulario de clase; chip en la lista. Para Muay Ying basta editar la
  clase del sábado: nombre y público.
- Alumnos (entrega 2): los hijos aparecen como alumnos normales con la
  línea "Apoderado: Camila Rojas" y su edad. La ficha del alumno muestra
  los datos del apoderado (nombre y correo) para contacto. Los reportes no
  distinguen.
- Lista de la clase y foto de clase: sin cambios; el hijo es un alumno.

## Push y notificaciones

Los recordatorios de clase y avisos se generan hoy con `userId` del
alumno, y `notifications.ts` resuelve los tokens leyendo `users/{userId}`.
Un dependiente no tiene tokens. Regla: al escribir una notificación cuyo
destinatario es un dependiente, se escribe con `userId = guardianUid`,
`forUserId = id del hijo` y el nombre del hijo al inicio del título
("Mateo: tu clase es a las 11:30"). Así la campana del apoderado, las
reglas de `notifications` y el envío por tokens siguen iguales. El cambio
está en quien crea la notificación: `createPushForUser` en la app y los
recordatorios en `attendance.ts`/`notifications.ts` consultan
`guardianUid` antes de escribir. Tests en functions para ambos casos.

## Eliminación de cuenta

`requestAccountDeletion` / `confirmAccountDeletion` borran también los
dependientes del apoderado (sus documentos y reservas futuras), igual que
hoy hacen con la cuenta. Se documenta en el correo de confirmación.

## Datos existentes y despliegue

- `audience` y `accountType` ausentes se leen como `'all'` y `'account'`;
  no hay migración.
- `sex` ausente dispara la hoja de una pregunta; no hay migración.
- Reglas: QA primero, luego prod junto con la versión de la app que crea
  dependientes. Versiones anteriores de la app no se rompen: no leen los
  campos nuevos.
- Orden de salida: entrega 1 en la versión que sigue a la 1.2.2; entrega 2
  en la siguiente. El horario de niños se carga como datos cuando el
  usuario lo entregue, con `audience: 'kids'`.

## Pruebas

- Unitarias: `puedeAgendar` (tabla de arriba, más edge: perfil sin sexo,
  clase sin `audience`), cálculo de edad, `searchKey` de dependientes.
- Reglas (emulador): los seis casos listados en Reglas de Firestore.
- Functions: notificación a dependiente llega al apoderado con el nombre
  del hijo; a un alumno normal, igual que hoy.
- Widget: selector de sexo obligatorio en registro; hoja de una pregunta no
  se cierra sin responder; Mi familia lista y crea un hijo (Firestore
  falso); clase bloqueada muestra el motivo.
- Manual en QA (antes de prod): apoderado alumno con un hijo agenda,
  confirma, escanea QR, recibe el recordatorio del hijo en su teléfono; el
  Kru ve al hijo en la lista con su apoderado.
