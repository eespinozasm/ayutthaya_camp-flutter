# Diseño: clase sábado, diagnóstico de push admin, pantalla completa y panel de anuncios

**Fecha:** 2026-12-04
**Estado:** Aprobado por Exequiel (conversación 2026-12-04)
**Orden de ejecución:** A → B → C → D (B es prerrequisito del push de D)

---

## A. Nueva clase del sábado 15:00

**Qué:** Agregar una clase a la parrilla del sábado.

**Cómo:** Crear un documento en la colección `class_schedules` de **producción**:

```json
{
  "time": "15:00",
  "instructor": "Dante",
  "type": "Muay Thai",
  "capacity": 20,
  "daysOfWeek": [6],
  "active": true,
  "displayOrder": 13,
  "createdAt": "<SERVER_TIMESTAMP>",
  "updatedAt": null
}
```

- Sin cambios de código: el calendario de agendamiento lee esta colección en tiempo real.
- Ejecutar con doble confirmación (regla de producción protegida). Probar antes en QA si se desea.

**Fuera de alcance (futuro):** restricción "solo mujeres". Requerirá: campo de género en registro/perfil del alumno, campo de restricción en el horario (p. ej. `allowedGender`), y validación en `BookingService` al reservar. Se diseñará por separado cuando se decida activarlo.

---

## B. Diagnóstico: push al admin no llegan

**Síntoma:** La lógica de notificar a admins ya existe (registro: `auth_viewmodel.dart`; reserva: `booking_service.dart` → `sendNotificationToClassAdmins`; pago: `payment_service.dart`), pero al admin no le llega **ninguna** push.

**Plan de diagnóstico (en orden):**

1. Verificar que el documento del usuario admin en `users` tenga `fcmToken` (o campo equivalente) poblado y reciente.
2. Verificar que los docs se estén creando en la colección `notifications` cuando ocurre un registro/reserva/pago (si no se crean, el fallo está en la app; si se crean, está en el envío).
3. Revisar que la Cloud Function `sendImmediateNotification` esté desplegada y revisar sus logs (`firebase functions:log`) buscando errores (token inválido, permisos, payload).
4. Verificar permisos de notificación del dispositivo del admin y, en iOS, el token APNs.
5. Prueba end-to-end en QA: registrar usuario de prueba → confirmar push en el dispositivo admin.

**Criterio de éxito:** el admin recibe push en su teléfono al registrarse un alumno, al reservar y al subir un pago.

---

## C. Pantalla completa (franja negra superior en iPhone)

**Síntoma:** En iPhone (ver `img-mejora.jpeg`) el contenido no se dibuja detrás de la barra de estado: queda una franja negra sobre el fondo degradado del login.

**Hipótesis:** `SafeArea` envolviendo el fondo en lugar de solo el contenido, o color de fondo del `Scaffold` distinto al degradado, o configuración edge-to-edge ausente.

**Cómo:**
- Identificar el patrón en las pantallas base (login y layout general) y corregirlo de forma que el fondo se extienda bajo la barra de estado y la home indicator, manteniendo el contenido dentro del área segura.
- Aplicar el fix de forma transversal (widget/scaffold base), no pantalla por pantalla, si la estructura lo permite.
- Verificar en iPhone (captura) y Android; revisar también la barra inferior.

**Criterio de éxito:** el degradado ocupa toda la pantalla en login y pantallas principales, sin franjas negras, y el contenido no queda tapado por la barra de estado.

---

## D. Panel de anuncios (admin → alumnos)

**Qué:** Los admins publican noticias (suspensión de clases por pesajes, venta de productos, avisos generales) que llegan por push a todos los alumnos y quedan visibles dentro de la app.

### Datos

Nueva colección `announcements`:

| Campo | Tipo | Notas |
|---|---|---|
| `title` | string | título corto |
| `message` | string | cuerpo del anuncio |
| `type` | string | `general` \| `suspension` \| `producto` |
| `active` | bool | permite desactivar sin borrar |
| `createdAt` | timestamp | |
| `createdBy` | string | uid del admin autor |
| `authorName` | string | para mostrar en historial |

Reglas Firestore: lectura para usuarios autenticados; escritura solo rol admin.

### Lado admin

- Nueva pantalla **"Anuncios"**, accesible desde el perfil admin (misma zona que "Crear administradores").
- Formulario: título, mensaje, tipo (con íconos 📢 / 🚫 / 🛍️).
- Historial de anuncios enviados con opción de **desactivar**.
- Al publicar: se crea el doc en `announcements` y se generan las push (ver abajo).
- Disponible para todos los admins (incluidos los de visibilidad restringida).

### Push a alumnos

- Reutilizar la infraestructura existente: un documento en `notifications` por cada alumno (rol `student`), enviados por la Cloud Function `sendImmediateNotification` ya desplegada.
- Escala esperada (decenas–cientos de alumnos) es adecuada para este patrón; no se introduce FCM topics por ahora (YAGNI).
- Depende de que B esté resuelto.

### Lado alumno

- En el dashboard de inicio: tarjeta/banner con los anuncios **activos** más recientes (orden descendente por fecha).
- Descartable por el alumno (estado local por anuncio); si llega un anuncio nuevo, vuelve a aparecer.
- Estilo según tipo (color/ícono) consistente con el tema oscuro/naranja de la app.

### Arquitectura

Seguir el patrón del proyecto: `lib/features/announcements/` con `models/`, `services/` (AnnouncementService: crear, listar stream, desactivar, fan-out de notificaciones) y `presentation/` (página admin + ViewModel; widget de banner para el dashboard del alumno). Registrar ViewModel en el MultiProvider de `app.dart`.

### Testing

- Unit tests del ViewModel y del servicio (creación, desactivación, fan-out).
- `flutter analyze` + `flutter test` antes de cerrar.
- Prueba manual en QA: publicar anuncio → verificar banner en alumno y push recibida.

**Criterio de éxito:** un admin publica un anuncio y (1) todos los alumnos reciben push, (2) el anuncio aparece como banner en el inicio del alumno hasta que lo descarta o el admin lo desactiva.
