# Push de pagos y nuevos usuarios solo para dueños

**Fecha:** 2026-12-22 · **Estado:** aprobado

## Problema

Las push de "Nuevo Comprobante de Pago" y "Nuevo Usuario Registrado" llegan a
todos los admins. Felipe Román es coach: solo le interesan las reservas de sus
propias clases, no la gestión de pagos ni de inscripciones.

## Decisión

Reutilizar `classVisibility` (ya existe en los docs de `users`): los admins con
`classVisibility == 'own'` son coaches y **no** reciben las push de nuevos
usuarios ni de comprobantes. Los que ven todo (`'all'` o sin campo) sí las
reciben. No se agregan campos nuevos ni se tocan datos en prod (Felipe ya tiene
`'own'` desde 2026-10-21).

Destinatarios resultantes en prod: Francisco Poveda ✓, Cristián Valdés ✓,
Kelo ✓, Felipe ✗ (solo reservas de sus clases). Cuando la app esté estable,
Kelo pasará a alumno (cambio futuro, fuera de alcance).

## Cambios

- `functions/src/functions/adminNotifications.ts`:
  - Función pura exportada `receivesOwnerAlerts(data)` → `classVisibility !== 'own'`.
  - `notifyAdmins()` acepta `ownersOnly?: boolean` y salta a los coaches.
  - `notifyAdminsOnUserCreated` y `notifyAdminsOnPaymentCreated` usan
    `ownersOnly: true`. `notifyAdminsOnBookingCreated` queda igual.
- `functions/src/functions/adminNotifications.test.ts`: tests de
  `receivesOwnerAlerts` (node:test, patrón de `attendance.test.ts`).

## Descartado

Campo nuevo `adminNotifications: 'all' | 'classes'`: más explícito pero exige
script de migración en prod y mantiene dos campos para una distinción que hoy
coincide 1:1 con `classVisibility` (YAGNI).
