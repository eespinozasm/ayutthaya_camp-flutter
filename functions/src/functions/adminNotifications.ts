/**
 * Notificaciones push a administradores (server-side).
 *
 * Antes la app intentaba notificar a los admins desde el dispositivo del
 * alumno, pero las reglas de Firestore (correctamente) impiden que un alumno
 * lea la colección `users`, así que fallaba en silencio y ninguna push
 * llegaba. Estos triggers corren con Admin SDK (sin reglas) y reutilizan el
 * pipeline existente: crean docs en `notifications` que envía
 * sendImmediateNotification.
 */

import {onDocumentCreated} from "firebase-functions/v2/firestore";
import * as admin from "firebase-admin";
import {logger} from "firebase-functions";
import {collectTokens} from "./fcmTokens";
import {esDependiente, nombreDe} from "./dependientes";

/**
 * Los coaches (classVisibility == 'own') solo gestionan sus clases: las
 * alertas de gestión del gimnasio (nuevos usuarios, comprobantes de pago)
 * son para los dueños, que ven todas las clases ('all' o sin campo).
 * @param {Record<string, unknown>|undefined} data Datos del doc del admin.
 * @return {boolean} true si el admin recibe las alertas de dueño.
 */
export function receivesOwnerAlerts(
  data: Record<string, unknown> | undefined,
): boolean {
  return data?.classVisibility !== "own";
}

/**
 * Crea un doc en `notifications` por cada admin con fcmToken.
 * Si se pasa `instructor`, respeta la visibilidad por clase: los admins con
 * classVisibility == 'own' solo reciben notificaciones de sus propias clases
 * (instructorName == instructor); el resto ('all' o sin campo) recibe todas.
 * Con `ownersOnly`, los coaches quedan fuera aunque haya instructor.
 */
async function notifyAdmins(opts: {
  title: string;
  body: string;
  data?: Record<string, string>;
  instructor?: string;
  ownersOnly?: boolean;
}): Promise<number> {
  const admins = await admin
    .firestore()
    .collection("users")
    .where("role", "==", "admin")
    .get();

  let created = 0;
  for (const doc of admins.docs) {
    const d = doc.data();

    if (opts.ownersOnly && !receivesOwnerAlerts(d)) continue;

    if (opts.instructor) {
      const classVisibility = d.classVisibility ?? "all";
      const isOwner =
        classVisibility === "own" && d.instructorName === opts.instructor;
      const seesAll = classVisibility !== "own";
      if (!isOwner && !seesAll) continue;
    }

    const tokens = collectTokens(d);
    if (tokens.length === 0) continue;

    await admin.firestore().collection("notifications").add({
      userId: doc.id,
      fcmToken: tokens[0],
      tokens,
      title: opts.title,
      body: opts.body,
      data: opts.data ?? {},
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      sent: false,
    });
    created++;
  }
  return created;
}

/** Formatea un Timestamp como dd/mm/yyyy en hora de Chile. */
function formatDate(ts?: admin.firestore.Timestamp): string {
  if (!ts) return "";
  return ts.toDate().toLocaleDateString("es-CL", {
    timeZone: "America/Santiago",
    day: "numeric",
    month: "numeric",
    year: "numeric",
  });
}

// ============================================================================
// 1. Nuevo alumno registrado -> notificar a todos los admins
// ============================================================================
export const notifyAdminsOnUserCreated = onDocumentCreated(
  "users/{userId}",
  async (event) => {
    const snapshot = event.data;
    if (!snapshot) return;

    const user = snapshot.data();
    if (user.role !== "student") return;

    const name = user.name || user.email || "Nuevo alumno";
    let title = "👤 Nuevo Usuario Registrado";
    let body = `${name} se ha registrado en la aplicación`;
    if (esDependiente(user)) {
      // Hijo creado por su apoderado desde la app.
      const guardian = await admin.firestore()
        .collection("users").doc(String(user.guardianUid)).get();
      const apoderado = nombreDe(guardian.data()) || guardian.data()?.email;
      title = "👤 Nuevo alumno a cargo";
      body = apoderado ?
        `${name} fue inscrito por su apoderado ${apoderado}` :
        `${name} fue inscrito por su apoderado`;
    }
    const count = await notifyAdmins({
      ownersOnly: true,
      title,
      body,
      data: {
        type: "new_user",
        userId: event.params.userId,
        userEmail: String(user.email ?? ""),
      },
    });
    logger.info(`👤 Nuevo usuario ${event.params.userId}: ${count} admin(s) notificados`);
  },
);

// ============================================================================
// 2. Nueva reserva -> notificar al admin dueño de la clase (classVisibility)
// ============================================================================
export const notifyAdminsOnBookingCreated = onDocumentCreated(
  "bookings/{bookingId}",
  async (event) => {
    const snapshot = event.data;
    if (!snapshot) return;

    const booking = snapshot.data();
    // La agregó un admin al pasar lista: no es una inscripción del alumno.
    if (booking.addedBy) return;

    const date = formatDate(booking.classDate);
    const count = await notifyAdmins({
      instructor: booking.instructor || undefined,
      title: "📅 Nueva Reserva de Clase",
      body:
        `${booking.userName} se registró a ${booking.scheduleType} - ` +
        `${date} a las ${booking.scheduleTime}`,
      data: {
        type: "new_booking",
        bookingId: event.params.bookingId,
        userId: String(booking.userId ?? ""),
        classDate: date,
        classTime: String(booking.scheduleTime ?? ""),
      },
    });
    logger.info(`📅 Nueva reserva ${event.params.bookingId}: ${count} admin(s) notificados`);
  },
);

// ============================================================================
// 3. Nuevo comprobante de pago -> notificar a todos los admins (Fase 2)
// ============================================================================
export const notifyAdminsOnPaymentCreated = onDocumentCreated(
  "payments/{paymentId}",
  async (event) => {
    const snapshot = event.data;
    if (!snapshot) return;

    const payment = snapshot.data();
    const typeText = payment.type === "enrollment" ? "Matrícula" : "Mensualidad";
    const count = await notifyAdmins({
      ownersOnly: true,
      title: "💳 Nuevo Comprobante de Pago",
      body: `${payment.userName} subió comprobante de ${typeText} - Plan: ${payment.plan}`,
      data: {
        type: "new_payment",
        paymentId: event.params.paymentId,
        userId: String(payment.userId ?? ""),
        paymentType: String(payment.type ?? ""),
        plan: String(payment.plan ?? ""),
        amount: String(payment.amount ?? ""),
      },
    });
    logger.info(`💳 Nuevo pago ${event.params.paymentId}: ${count} admin(s) notificados`);
  },
);
