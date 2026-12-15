# Estado y pendientes — 2026-12-15

Continúa `PENDIENTES-2026-12-05.md`. Sesión centrada en push iOS y preparación
de la release.

## 🔍 Diagnóstico push iPhone — CERRADO (causa raíz encontrada)

Evidencia recolectada con scripts nuevos de solo lectura
(`check_push_tokens_platform.py`, `check_apns_dryrun.py`):

- **El build 1.0.2 del App Store SÍ registra tokens iOS**: un alumno
  (eduardo_huidobro@) tiene token `IOS` válido guardado el 12-nov con esa
  versión. Queda descartado el binario como causa.
- **La clave APNs en Firebase está bien**: envío `dry_run` a ese token iOS
  aceptado por FCM.
- **Causa raíz 1 (arquitectura, probada con datos)**: había UN solo
  `fcmToken` por usuario; cada login web pisaba el token del teléfono. Las
  dos cuentas de Exequiel comparten el mismo token `BROWSER`
  (`...R68oZJW8uSIc`), y su `fcmTokenUpdatedAt` quedó en el 21-jul.
- **Causa raíz 2 (dispositivo, por confirmar en el iPhone)**: su iPhone no
  guarda ningún token desde julio. Lo más probable: permiso de notificaciones
  denegado en iOS (el código sale temprano si no está autorizado y no vuelve
  a preguntar). Verificar: Ajustes → Notificaciones → Ayutthaya Camp.

Panorama de tokens en prod al 15-dic: 33 ANDROID válidos, 1 IOS, 2 BROWSER
(ambos de Exequiel), 5 inválidos.

## ✅ Fix implementado (commiteado, SIN desplegar aún)

Tokens FCM multi-dispositivo (mapa `fcmTokens` por usuario; `fcmToken` legacy
se mantiene por compatibilidad):

- App: `lib/core/services/fcm_tokens.dart` — guardado por dispositivo sin
  pisar los demás; `NotificationService` y `AnnouncementService` lo usan.
- Functions: `functions/src/functions/fcmTokens.ts` — las 3 rutas de envío
  (`sendImmediateNotification`, `processScheduledNotifications`,
  `notifyAdmins*`) envían a TODOS los dispositivos del usuario
  (`sendEachForMulticast`) y eliminan tokens muertos al fallar.
- Tests: `flutter test` 144 OK; `npm test` en functions (nuevo script,
  node:test) 5 OK. No requiere cambios de reglas Firestore.

## 📋 Próximos pasos

1. **Desplegar functions a prod** (`cd functions && npm run deploy`) — de paso
   TODAS las functions quedan en Node 22 (pendiente que venía del 5-dic).
2. **Redesplegar la web** (`flutter build web` + hosting) para que el guardado
   multi-dispositivo quede activo en login.ayutthayacamp.cl.
3. **Exequiel, en su iPhone**: revisar Ajustes → Notificaciones → Ayutthaya
   Camp (permitir si está apagado); abrir la app con sesión iniciada ~20 s;
   correr `python scripts/send_test_push.py eespinozasanmartin@gmail.com`
   (el token del iPhone ahora queda en el mapa aunque use la web).
4. **Release Android + iOS** (anuncios, multi-dispositivo, foreground banner
   iOS, limpieza cliente). Recordar: verificar login de admin@ayutthaya.com
   antes de enviar a revisión; países de Play production a mano.
5. Prueba e2e de anuncios con usuarios reales tras la release.
6. Franja negra en pantalla: sigue pendiente de confirmación con captura.
