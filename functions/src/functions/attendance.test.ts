/**
 * Tests del cierre automático de asistencia (node:test).
 * La lógica corre siempre con `npm test`. El barrido completo necesita el
 * emulador: npm run build && firebase emulators:exec --only firestore
 *   --project demo-ayutthaya "node --test functions/lib/functions"
 */
import {test} from "node:test";
import * as assert from "node:assert/strict";
import * as admin from "firebase-admin";
import {
  chileDateKey,
  chileInstant,
  chileTime,
  classEnd,
  decide,
  isFirstClass,
  sweepAttendance,
} from "./attendance";

const MINUTE = 60 * 1000;
const WEEKDAYS = [1, 2, 3, 4, 5];
const schedules = [
  {id: "s0700", time: "07:00", daysOfWeek: WEEKDAYS},
  {id: "s1900", time: "19:00", daysOfWeek: WEEKDAYS},
  {id: "sab0900", time: "09:00", daysOfWeek: [6]},
  {id: "sab1030", time: "10:30", daysOfWeek: [6]},
];
const LUNES = "2026-12-21";

test("chileInstant respeta el horario de verano e invierno", () => {
  assert.equal(
    new Date(chileInstant("2026-12-21", "19:00")).toISOString(),
    "2026-12-21T22:00:00.000Z",
  );
  assert.equal(
    new Date(chileInstant("2026-07-24", "19:00")).toISOString(),
    "2026-07-24T23:00:00.000Z",
  );
});

test("chileDateKey y chileTime usan la fecha de Chile, no la UTC", () => {
  const ms = Date.parse("2026-12-22T01:30:00Z");
  assert.equal(chileDateKey(ms), "2026-12-21");
  assert.equal(chileTime(ms), "22:30");
});

test("primera clase del día, también en feriado (horario de sábado)", () => {
  assert.equal(isFirstClass("s0700", "07:00", LUNES, schedules), true);
  assert.equal(isFirstClass("s1900", "19:00", LUNES, schedules), false);
  // Viernes 25 de diciembre: se reservan los horarios del sábado.
  assert.equal(isFirstClass("sab0900", "09:00", "2026-12-25", schedules), true);
  assert.equal(
    isFirstClass("sab1030", "10:30", "2026-12-25", schedules), false,
  );
  assert.equal(isFirstClass("x", "07:00", LUNES, []), false);
});

test("la primera clase dura 60 minutos y las demás 90", () => {
  assert.equal(chileTime(classEnd("s0700", "07:00", LUNES, schedules)), "08:00");
  assert.equal(chileTime(classEnd("s1900", "19:00", LUNES, schedules)), "20:30");
});

test("decide: aviso al terminar, otro a los 10 y cierre a los 20", () => {
  const end = classEnd("s1900", "19:00", LUNES, schedules);
  const at = (min: number, extra = {}) =>
    decide({status: "confirmed", ...extra}, end, false, end + min * MINUTE);

  assert.equal(at(-1), "none");
  assert.equal(at(0), "prompt");
  assert.equal(at(5, {attendancePromptAt: "ya"}), "none");
  assert.equal(at(10, {attendancePromptAt: "ya"}), "lastCall");
  // Si el primer aviso no alcanzó a salir, no llegan los dos juntos.
  assert.equal(at(12), "lastCall");
  assert.equal(at(15, {attendanceLastCallAt: "ya"}), "none");
  assert.equal(at(19, {attendanceLastCallAt: "ya"}), "none");
  assert.equal(at(12, {userConfirmedAttendance: true}), "attended");
  assert.equal(at(20, {attendancePromptAt: "ya"}), "noShow");
  assert.equal(at(20), "noShow");
});

test("decide: no toca lo ya resuelto", () => {
  for (const status of ["attended", "noShow", "cancelled", "rejected"]) {
    assert.equal(decide({status}, 0, false, 1e15), "none");
  }
});

test("decide: suspendida se cancela y lo confirmado queda asistido", () => {
  assert.equal(decide({status: "confirmed"}, 100, true, 99), "none");
  assert.equal(decide({status: "confirmed"}, 100, true, 100), "cancelled");
  assert.equal(
    decide({status: "confirmed", userConfirmedAttendance: true}, 0, false, 1e9),
    "attended",
  );
  assert.equal(
    decide({status: "pendingApproval"}, 1e15, false, 0), "attended",
  );
});

test("barrido completo", {
  skip: !process.env.FIRESTORE_EMULATOR_HOST && "requiere el emulador",
}, async (t) => {
  if (admin.apps.length === 0) {
    admin.initializeApp({projectId: process.env.GCLOUD_PROJECT});
  }
  const db = admin.firestore();
  const ts = admin.firestore.Timestamp;

  for (const s of schedules) {
    await db.collection("class_schedules").doc(s.id).set({
      time: s.time, daysOfWeek: s.daysOfWeek, active: true,
    });
  }
  await db.collection("users").doc("con").set({fcmTokens: {tokA: {}}});
  await db.collection("users").doc("sin").set({name: "sin telefono"});
  const booking = (
    id: string, user: string, scheduleId: string, time: string,
    status: string, dateKey = LUNES, extra = {},
  ) => db.collection("bookings").doc(id).set({
    userId: user, scheduleId, scheduleTime: time, scheduleType: "Muay Thai",
    classDate: ts.fromMillis(chileInstant(dateKey, "00:00")), status, ...extra,
  });
  await booking("tarde1", "con", "s1900", "19:00", "confirmed");
  await booking("tarde2", "sin", "s1900", "19:00", "confirmed");
  await booking("manana", "con", "s0700", "07:00", "confirmed");
  await booking("legado", "con", "s0700", "07:00", "pendingApproval", LUNES, {
    attendanceConfirmedAt: ts.fromMillis(chileInstant(LUNES, "07:50")),
  });
  await booking("kru", "con", "s0700", "07:00", "noShow", LUNES, {
    attendedBy: "admin1",
  });
  await booking("futura", "con", "s1900", "19:00", "confirmed", "2026-12-23");
  await booking("suspendida", "con", "s1900", "19:00", "confirmed", "2026-12-20");
  await db.collection("schedule_overrides").doc("s1900_2026-12-20").set({
    scheduleId: "s1900", dateKey: "2026-12-20", disabled: true,
  });
  await booking("rota", "con", "s1900", "", "confirmed", LUNES, {
    scheduleTime: null,
  });
  const status = async (id: string) =>
    (await db.collection("bookings").doc(id).get()).data()?.status;

  await t.test("al terminar la de las 19:00", async () => {
    await sweepAttendance(db, chileInstant(LUNES, "20:32"));
    assert.equal(await status("tarde1"), "confirmed");
    assert.equal(await status("manana"), "noShow");
    assert.equal(await status("legado"), "attended");
    assert.equal(await status("kru"), "noShow");
    assert.equal(await status("futura"), "confirmed");
    assert.equal(await status("suspendida"), "cancelled");

    const legado = (await db.collection("bookings").doc("legado").get()).data();
    assert.equal(legado?.attendedVia, "app");
    assert.equal(
      legado?.attendedAt.toMillis(), chileInstant(LUNES, "07:50"),
    );
    const avisos = await db.collection("notifications").get();
    assert.deepEqual(avisos.docs.map((d) => d.data().userId), ["con"]);
    assert.match(avisos.docs[0].data().body, /19:00 antes de las 20:50/);
  });

  await t.test("no repite el recordatorio", async () => {
    await sweepAttendance(db, chileInstant(LUNES, "20:37"));
    assert.equal((await db.collection("notifications").get()).size, 1);
  });

  await t.test("un único último aviso a los 10 minutos", async () => {
    await sweepAttendance(db, chileInstant(LUNES, "20:40"));
    await sweepAttendance(db, chileInstant(LUNES, "20:45"));
    const avisos = (await db.collection("notifications").get()).docs
      .map((d) => d.data()).filter((d) => /^Último/.test(d.title));
    assert.equal(avisos.length, 1);
    assert.equal(avisos[0].userId, "con");
    assert.match(avisos[0].body, /19:00, confírmala antes de las 20:50/);
  });

  await t.test("si confirma se respeta; si no, cierra a las 20:50", async () => {
    await db.collection("bookings").doc("tarde1").update({status: "attended"});
    await sweepAttendance(db, chileInstant(LUNES, "20:50"));
    assert.equal(await status("tarde1"), "attended");
    assert.equal(await status("tarde2"), "noShow");
    assert.equal((await db.collection("notifications").get()).size, 2);
  });
});
