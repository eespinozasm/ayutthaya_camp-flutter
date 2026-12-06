# Estado y pendientes — 2026-12-05

Resumen de la sesión del 4-5 de diciembre para retomar donde quedamos.

## ✅ Lo que quedó HECHO y funcionando

| Qué | Estado |
|---|---|
| Clase sábado 15:00 (Muay Thai, Dante, cupo 20) | Creada en prod (`class_schedules/w8q6ViltnCW9pV8APHVN`), visible en la app |
| Push a admins (registro/reserva/pago) | Fix desplegado en QA y prod: triggers `notifyAdminsOn*` en Cloud Functions (el cliente alumno no puede leer `users`; ese era el bug histórico). Runtime subido a Node 22 |
| Panel de anuncios admin → alumnos | Código completo y commiteado (página admin en Perfil → "Anuncios a alumnos", push + banner descartable). Reglas desplegadas. **Los alumnos lo verán con la próxima release de la app**; en la web ya está |
| Web redesplegada | `flutter build web` + hosting prod (incluye fix pantalla completa PWA y anuncios) |
| Contraseña cuenta admin | `eespinozasanmartin@gmail.com` → `Ayutthaya2026` (cambiarla por una propia cuando quiera) |
| Scripts nuevos en `scripts/` | `add_saturday_class_1500.py`, `check_admin_push.py`, `check_recent_activity.py`, `send_test_push.py`, `reset_user_password.py` |

## 🔍 Diagnóstico de push al teléfono de Exequiel (A MEDIO TERMINAR)

**Hallazgo clave:** el `fcmToken` guardado en sus cuentas es de **NAVEGADOR** (`platform: BROWSER` según la API de FCM) — los logins de ayer fueron por la web. Por eso las 3 push de prueba "enviadas OK" nunca aparecieron en el iPhone.

El iPhone (app App Store **1.0.2**, que SÍ incluye el fix de APNs de julio) **no está guardando su token** al iniciar sesión, causa aún desconocida.

### Próximo paso EXACTO al retomar:

1. Exequiel: cerrar la app de Ayutthaya **por completo** en el iPhone (botarla del selector) y reabrirla con la sesión admin iniciada; dejarla abierta ~20 segundos.
2. Correr: `python scripts/send_test_push.py eespinozasanmartin@gmail.com` (dry-run, solo muestra el token).
   - Si el token **cambió** (ya no termina en `R68oZJW8uSIc`) → el iPhone guardó el suyo → correr con `--execute` y confirmar que llega el banner.
   - Si **sigue igual** → el build iOS publicado no obtiene token APNs. Investigar: (a) clave APNs en Firebase Console → Configuración del proyecto → Cloud Messaging → "Configuración de apps de Apple"; (b) capability Push Notifications del build; (c) probar con otro iPhone de un alumno.
3. Preguntar a algún alumno con iPhone si le llegan los recordatorios de clase (30/15 min antes) — nadie lo ha confirmado nunca; si a Android sí llegan y a iOS no, refuerza el problema APNs.

## 📋 Pendientes restantes

1. **Franja negra en pantalla (img-mejora.jpeg)**: el proyecto iOS nativo está bien configurado; la web/PWA ya se redesplegó con el fix. Falta que Exequiel confirme con una captura nueva si persiste (y si tiene "Zoom de pantalla" activo en Ajustes). Si era la PWA: cerrarla y reabrirla o reinstalarla.
2. **Release nueva de la app** (Android + iOS): incluye el panel de anuncios para alumnos, la limpieza de notificaciones cliente y cualquier fix de pantalla. Considerar agregar presentación de notificaciones en primer plano (hoy iOS no muestra banner con la app abierta).
3. **Redesplegar TODAS las Cloud Functions** en algún momento para que las viejas pasen de Node 20 (decomisionado) a Node 22 — hoy solo las 3 nuevas están en 22.
4. **Commit pendiente previo**: fix es-MX en `ios/fastlane/Fastfile` (quedó de la release 1.0.2 iOS, sin commitear).
5. **Prueba e2e de anuncios** con usuarios reales cuando salga la release: publicar anuncio → push + banner en alumno → desactivar.
6. **Futuro (decidido, no urgente)**: clase del sábado 15:00 solo para mujeres → requiere campo género en registro/perfil, restricción en el horario y validación al reservar.

## Documentos de referencia

- Diseño: `docs/superpowers/specs/2026-12-04-mejoras-clase-sabado-notifs-anuncios-pantalla-design.md`
- Plan detallado: `docs/superpowers/plans/2026-12-04-clase-sabado-notifs-anuncios-pantalla.md`
