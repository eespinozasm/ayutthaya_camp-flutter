/**
 * Foto de la clase.
 *
 * Un admin la sube a `class_photos/{scheduleId}_{YYYY-MM-DD}`. Solo pueden
 * verla los admins y quienes asistieron: las reglas comparan al alumno con
 * `attendees`, que se mantiene aquí a partir de las reservas para que siga al
 * día cuando el Kru corrige la lista después de subirla.
 */

import {onDocumentWritten} from "firebase-functions/v2/firestore";
import * as admin from "firebase-admin";
import {logger} from "firebase-functions";
import {chileDateKey, chileInstant} from "./attendance";

const DAY = 24 * 60 * 60 * 1000;

type Data = admin.firestore.DocumentData;

export const photoIdFor = (booking: Data): string =>
  `${booking.scheduleId}_${chileDateKey(booking.classDate.toMillis())}`;

/** Alumnos que asistieron a la clase de la foto, sin repetir y en orden. */
export function attendeesOf(photoId: string, bookings: Data[]): string[] {
  const uids = bookings
    .filter((b) => b.status === "attended" && b.userId && b.classDate)
    .filter((b) => photoIdFor(b) === photoId)
    .map((b) => String(b.userId));
  return [...new Set(uids)].sort();
}

/** ¿El cambio de la reserva puede alterar quién ve la foto? */
export function affectsAttendees(before?: Data, after?: Data): boolean {
  return (before?.status === "attended") !== (after?.status === "attended");
}

export async function syncAttendees(
  db: admin.firestore.Firestore,
  photoId: string,
): Promise<boolean> {
  const ref = db.collection("class_photos").doc(photoId);
  const start = chileInstant(photoId.slice(-10), "00:00");
  const ts = admin.firestore.Timestamp;

  return db.runTransaction(async (tx) => {
    const photo = (await tx.get(ref)).data();
    if (!photo) return false;
    // Por día y no por horario: así no requiere un índice compuesto.
    const bookings = await tx.get(
      db.collection("bookings")
        .where("classDate", ">=", ts.fromMillis(start))
        .where("classDate", "<", ts.fromMillis(start + DAY)),
    );
    const attendees = attendeesOf(photoId, bookings.docs.map((d) => d.data()));
    const current = Array.isArray(photo.attendees) ? photo.attendees : null;
    // Escribir siempre volvería a disparar este mismo trigger sin fin.
    if (current && current.join() === attendees.join()) return false;
    tx.update(ref, {attendees});
    return true;
  });
}

export const onClassPhotoWritten = onDocumentWritten(
  "class_photos/{photoId}",
  async (event) => {
    if (!event.data?.after.exists) return;
    if (await syncAttendees(admin.firestore(), event.params.photoId)) {
      logger.info("📸 Asistentes de la foto:", event.params.photoId);
    }
  },
);

export const onBookingAttendanceChanged = onDocumentWritten(
  "bookings/{bookingId}",
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    if (!affectsAttendees(before, after)) return;
    const booking = after ?? before;
    if (!booking?.scheduleId || !booking.classDate) return;
    await syncAttendees(admin.firestore(), photoIdFor(booking));
  },
);
