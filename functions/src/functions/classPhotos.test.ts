/**
 * Tests de quién puede ver la foto de la clase (node:test). La sincronización
 * necesita el emulador, igual que attendance.test.ts.
 */
import {test} from "node:test";
import * as assert from "node:assert/strict";
import * as admin from "firebase-admin";
import {chileInstant} from "./attendance";
import {affectsAttendees, attendeesOf, syncAttendees} from "./classPhotos";

const ts = admin.firestore.Timestamp;
const DIA = "2026-11-10";
const reserva = (
  userId: string, status: string, scheduleId = "s1", dia = DIA,
) => ({
  userId, status, scheduleId,
  classDate: ts.fromMillis(chileInstant(dia, "00:00")),
});

test("solo quienes asistieron a esa clase y ese día", () => {
  assert.deepEqual(
    attendeesOf(`s1_${DIA}`, [
      reserva("zoe", "attended"),
      reserva("ana", "attended"),
      reserva("ana", "attended"),
      reserva("no-fue", "noShow"),
      reserva("sin-confirmar", "confirmed"),
      reserva("otra-hora", "attended", "s2"),
      reserva("otro-dia", "attended", "s1", "2026-11-11"),
    ]),
    ["ana", "zoe"],
  );
});

test("solo importa entrar o salir de asistida", () => {
  const de = (status?: string) => status ? {status} : undefined;
  assert.equal(affectsAttendees(de("confirmed"), de("attended")), true);
  assert.equal(affectsAttendees(de("attended"), de("noShow")), true);
  assert.equal(affectsAttendees(undefined, de("attended")), true);
  assert.equal(affectsAttendees(de("attended"), undefined), true);
  assert.equal(affectsAttendees(de("attended"), de("attended")), false);
  assert.equal(affectsAttendees(undefined, de("confirmed")), false);
});

test("sincroniza la lista de la foto con las reservas", {
  skip: !process.env.FIRESTORE_EMULATOR_HOST && "requiere el emulador",
}, async () => {
  if (admin.apps.length === 0) {
    admin.initializeApp({projectId: process.env.GCLOUD_PROJECT});
  }
  const db = admin.firestore();
  const id = `s1_${DIA}`;
  const foto = db.collection("class_photos").doc(id);
  const asistentes = async () => (await foto.get()).data()?.attendees;

  await db.collection("bookings").doc("f1").set(reserva("ana", "attended"));
  await db.collection("bookings").doc("f2").set(reserva("beto", "confirmed"));

  assert.equal(await syncAttendees(db, id), false, "sin foto no crea nada");
  assert.equal((await foto.get()).exists, false);

  await foto.set({url: "https://x"});
  assert.equal(await syncAttendees(db, id), true);
  assert.deepEqual(await asistentes(), ["ana"]);
  assert.equal(await syncAttendees(db, id), false, "sin cambios no escribe");

  await db.collection("bookings").doc("f1").update({status: "noShow"});
  await db.collection("bookings").doc("f2").update({status: "attended"});
  await syncAttendees(db, id);
  assert.deepEqual(await asistentes(), ["beto"]);

  await db.collection("bookings").doc("f2").update({status: "noShow"});
  assert.equal(await syncAttendees(db, id), true);
  assert.deepEqual(await asistentes(), []);
  assert.equal(await syncAttendees(db, id), false, "vacía tampoco repite");
});
