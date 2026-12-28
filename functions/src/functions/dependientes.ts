/**
 * Hijos a cargo de un apoderado (perfiles dependientes).
 *
 * Un hijo es un documento de `users` con accountType 'dependent' y
 * guardianUid; no tiene cuenta de Auth ni dispositivos. Toda push dirigida
 * a un hijo va al apoderado, con el nombre del hijo al inicio del título.
 */
import * as admin from "firebase-admin";

export interface Destinatario {
  /** A quién se le escribe la notificación (uid con dispositivos). */
  userId: string;
  /** El hijo al que se refiere, si el destinatario original era un hijo. */
  forUserId?: string;
  /** "Mateo: " para un hijo; vacío para un alumno normal. */
  prefijo: string;
}

export function esDependiente(
  data: admin.firestore.DocumentData | undefined,
): boolean {
  const guardian = data?.guardianUid;
  return data?.accountType === "dependent" &&
    typeof guardian === "string" && guardian.length > 0;
}

export function nombreDe(data: admin.firestore.DocumentData | undefined): string {
  return String(data?.nombre ?? data?.name ?? "").trim();
}

/** Decide a quién va una notificación para `userId` según su documento. */
export function resolverDestinatario(
  userId: string,
  data: admin.firestore.DocumentData | undefined,
): Destinatario {
  if (!esDependiente(data)) return {userId, prefijo: ""};
  const nombre = nombreDe(data);
  return {
    userId: String(data?.guardianUid),
    forUserId: userId,
    prefijo: nombre ? `${nombre}: ` : "",
  };
}

/**
 * Lee `users/{userId}` y, si es un hijo, también a su apoderado. Devuelve
 * el destinatario y los datos del documento que tiene los dispositivos.
 */
export async function destinatarioDe(
  db: admin.firestore.Firestore,
  userId: string,
): Promise<Destinatario & {data?: admin.firestore.DocumentData; existe: boolean}> {
  const snap = await db.collection("users").doc(userId).get();
  const dest = resolverDestinatario(userId, snap.data());
  if (!dest.forUserId) return {...dest, data: snap.data(), existe: snap.exists};
  const guardian = await db.collection("users").doc(dest.userId).get();
  return {...dest, data: guardian.data(), existe: guardian.exists};
}

/**
 * Borra a los hijos de un apoderado y sus reservas. Devuelve cuántos hijos
 * borró. Se usa al eliminar la cuenta del apoderado.
 */
export async function borrarDependientes(
  db: admin.firestore.Firestore,
  guardianUid: string,
): Promise<number> {
  const hijos = await db.collection("users")
    .where("guardianUid", "==", guardianUid).get();
  for (const hijo of hijos.docs) {
    const reservas = await db.collection("bookings")
      .where("userId", "==", hijo.id).get();
    let batch = db.batch();
    let n = 0;
    for (const r of reservas.docs) {
      batch.delete(r.ref);
      if (++n % 400 === 0) {
        await batch.commit();
        batch = db.batch();
      }
    }
    batch.delete(hijo.ref);
    await batch.commit();
  }
  return hijos.size;
}
