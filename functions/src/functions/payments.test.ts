/**
 * Tests de pagos y membresía (node:test).
 * Las reglas puras corren siempre con `npm test`; las operaciones necesitan
 * el emulador: npm run build && firebase emulators:exec --only firestore
 *   --project demo-ayutthaya "node --test functions/lib/functions"
 */
import {test} from "node:test";
import * as assert from "node:assert/strict";
import * as admin from "firebase-admin";
import {chileDateKey, chileInstant, chileTime} from "./attendance";
import {
  computePeriod,
  isActiveNow,
  isOwnReceipt,
  isPaymentManager,
  registerPaymentCore,
  requestPaymentCore,
  reviewPaymentCore,
  voidPaymentCore,
} from "./payments";

const AHORA = chileInstant("2026-12-22", "20:00");
const ts = (ms: number) => admin.firestore.Timestamp.fromMillis(ms);
const vence = (dia: string) => ts(chileInstant(dia, "23:59"));

test("solo los dueños manejan pagos", () => {
  assert.equal(isPaymentManager({role: "admin"}), true);
  assert.equal(isPaymentManager({role: "admin", classVisibility: "all"}), true);
  assert.equal(isPaymentManager({role: "admin", classVisibility: "own"}), false);
  assert.equal(isPaymentManager({role: "student"}), false);
  assert.equal(isPaymentManager(undefined), false);
});

test("sin vencimiento está activo; vencido no", () => {
  assert.equal(isActiveNow({membershipStatus: "active"}, AHORA), true);
  assert.equal(isActiveNow(
    {membershipStatus: "active", expirationDate: vence("2026-12-22")}, AHORA,
  ), true);
  assert.equal(isActiveNow(
    {membershipStatus: "active", expirationDate: vence("2026-12-21")}, AHORA,
  ), false);
  assert.equal(isActiveNow({membershipStatus: "pending"}, AHORA), false);
});

test("el plan parte hoy y termina al final del día 30", () => {
  const casos = [
    {membershipStatus: "none"},
    {membershipStatus: "active"},
    {membershipStatus: "active", expirationDate: vence("2026-12-01")},
  ];
  for (const user of casos) {
    const {startMs, endMs} = computePeriod(user, AHORA, 30);
    assert.equal(startMs, AHORA);
    assert.equal(chileDateKey(endMs), "2027-01-21");
    assert.equal(chileTime(endMs), "23:59");
  }
});

test("quien renueva antes no pierde los días que le quedan", () => {
  const user = {membershipStatus: "active", expirationDate: vence("2026-12-28")};
  const {endMs} = computePeriod(user, AHORA, 30);
  assert.equal(chileDateKey(endMs), "2027-01-27");
});

test("el vencimiento no se corre con el cambio de hora", () => {
  const {endMs} = computePeriod({}, chileInstant("2027-03-20", "10:00"), 30);
  assert.equal(chileDateKey(endMs), "2027-04-19");
  assert.equal(chileTime(endMs), "23:59");
});

test("el comprobante debe ser del propio alumno", () => {
  const base = "https://firebasestorage.googleapis.com/v0/b/x/o/receipts%2F";
  assert.equal(isOwnReceipt(`${base}ana%2F1.jpg?alt=media`, "ana"), true);
  assert.equal(isOwnReceipt(`${base}otro%2F1.jpg?alt=media`, "ana"), false);
  assert.equal(isOwnReceipt("https://malo.com/o/receipts%2Fana%2F1.jpg", "ana"), false);
  assert.equal(isOwnReceipt("", "ana"), false);
});

const emulator = process.env.FIRESTORE_EMULATOR_HOST;

test("operaciones", {skip: !emulator && "requiere el emulador"}, async (t) => {
  // Proyecto propio: los otros tests usan el emulador al mismo tiempo.
  const app = admin.initializeApp({projectId: "demo-pagos"}, "payments");
  const db = app.firestore();
  t.after(() => app.delete());

  const comprobante =
    "https://firebasestorage.googleapis.com/v0/b/x/o/receipts%2Fana%2F1.jpg";
  const user = async (id: string) =>
    (await db.collection("users").doc(id).get()).data() ?? {};
  const pago = async (id: string) =>
    (await db.collection("payments").doc(id).get()).data() ?? {};
  const avisos = async () =>
    (await db.collection("notifications").get()).docs.map((d) => d.data());
  const falla = (p: Promise<unknown>, patron: RegExp) =>
    assert.rejects(p, (e: Error) => patron.test(e.message));

  t.beforeEach(async () => {
    for (const c of ["users", "payments", "plans", "schools", "notifications"]) {
      await db.recursiveDelete(db.collection(c));
    }
    await db.collection("plans").doc("guerrero").set({
      name: "Plan Guerrero", price: 45000, durationDays: 30,
      classesPerMonth: 8, active: true,
    });
    await db.collection("plans").doc("peleador").set({
      name: "Plan Peleador", price: 65000, durationDays: 30,
      classesPerMonth: null, active: true,
    });
    await db.collection("schools").doc("ayutthaya-camp")
      .set({registrationPrice: 10000});
    await db.collection("users").doc("fran")
      .set({role: "admin", name: "Francisco"});
    await db.collection("users").doc("feli")
      .set({role: "admin", name: "Felipe", classVisibility: "own"});
    await db.collection("users").doc("ana").set({
      role: "student", name: "Ana", email: "ana@t.cl",
      membershipStatus: "active", fcmToken: "tok",
    });
  });

  const registrar = (extra = {}) => registerPaymentCore(db, "fran", {
    requestId: "abcdefghij1234567890", userId: "ana", planId: "guerrero",
    method: "cash", ...extra,
  }, AHORA);

  await t.test("registrar deja activo, con plan y vencimiento", async () => {
    const r = await registrar();
    const ana = await user("ana");
    assert.equal(ana.membershipStatus, "active");
    assert.equal(ana.planName, "Plan Guerrero");
    assert.equal(ana.classesPerMonth, 8);
    assert.equal(chileDateKey(ana.expirationDate.toMillis()), "2027-01-21");
    const p = await pago(r.paymentId);
    assert.equal(p.status, "approved");
    assert.equal(p.amount, 45000);
    assert.equal(p.method, "cash");
    assert.equal(p.reviewedByName, "Francisco");
    const [aviso] = await avisos();
    assert.match(aviso.body, /Plan Guerrero está activo hasta el 21 de enero de 2027/);
  });

  await t.test("repetir el mismo registro no cobra dos veces", async () => {
    await registrar();
    await registrar();
    assert.equal((await db.collection("payments").get()).size, 1);
    assert.equal(
      chileDateKey((await user("ana")).expirationDate.toMillis()), "2027-01-21",
    );
    assert.equal((await avisos()).length, 1);
  });

  await t.test("la matrícula se suma al plan", async () => {
    const r = await registrar({enrollment: true, planId: "peleador"});
    const p = await pago(r.paymentId);
    assert.equal(p.amount, 75000);
    assert.equal(p.plan, "Matrícula");
    assert.equal(p.enrollmentPlan, "Plan Peleador");
    const ana = await user("ana");
    assert.equal(ana.classesPerMonth, undefined);
    assert.ok(ana.enrollmentDate);
  });

  await t.test("un coach o un alumno no pueden registrar ni aprobar", async () => {
    for (const quien of ["feli", "ana", "nadie"]) {
      await falla(registerPaymentCore(db, quien, {
        requestId: "abcdefghij1234567890", userId: "ana", planId: "guerrero",
        method: "cash",
      }, AHORA), /Solo los dueños/);
    }
    const r = await requestPaymentCore(db, "ana", {
      planId: "guerrero", method: "cash",
    }, AHORA);
    await falla(reviewPaymentCore(db, "feli", {
      paymentId: r.paymentId, approve: true,
    }, AHORA), /Solo los dueños/);
    assert.equal((await pago(r.paymentId)).status, "pending");
  });

  await t.test("pedido del alumno: queda pendiente y con el monto del plan", async () => {
    await db.collection("users").doc("ana").update({membershipStatus: "none"});
    const r = await requestPaymentCore(db, "ana", {
      planId: "guerrero", method: "transfer", receiptUrl: comprobante,
      enrollment: true, amount: 1,
    }, AHORA);
    const p = await pago(r.paymentId);
    assert.equal(p.status, "pending");
    assert.equal(p.amount, 55000);
    assert.equal((await user("ana")).membershipStatus, "pending");
  });

  await t.test("si le quedan días pagados sigue activo mientras se revisa", async () => {
    await db.collection("users").doc("ana")
      .update({expirationDate: vence("2026-12-25")});
    const r = await requestPaymentCore(db, "ana", {
      planId: "guerrero", method: "cash",
    }, AHORA);
    assert.equal((await user("ana")).membershipStatus, "active");
    await reviewPaymentCore(
      db, "fran", {paymentId: r.paymentId, approve: true}, AHORA,
    );
    assert.equal(
      chileDateKey((await user("ana")).expirationDate.toMillis()), "2027-01-24",
    );
  });

  await t.test("transferencia sin comprobante y Webpay se rechazan", async () => {
    await falla(requestPaymentCore(db, "ana", {
      planId: "guerrero", method: "transfer",
    }, AHORA), /comprobante/);
    await falla(requestPaymentCore(db, "ana", {
      planId: "guerrero", method: "webpay",
    }, AHORA), /cómo vas a pagar/);
    await falla(registrar({method: "webpay"}), /medio de pago/);
  });

  await t.test("un solo pago pendiente por alumno", async () => {
    await requestPaymentCore(db, "ana", {planId: "guerrero", method: "cash"}, AHORA);
    await falla(requestPaymentCore(db, "ana", {
      planId: "guerrero", method: "cash",
    }, AHORA), /en revisión/);
    await falla(registrar(), /pago por revisar/);
  });

  await t.test("rechazar devuelve el estado anterior y deja reintentar", async () => {
    await db.collection("users").doc("ana").update({membershipStatus: "none"});
    const r = await requestPaymentCore(db, "ana", {
      planId: "guerrero", method: "cash",
    }, AHORA);
    await falla(reviewPaymentCore(db, "fran", {
      paymentId: r.paymentId, approve: false,
    }, AHORA), /motivo/);
    await reviewPaymentCore(db, "fran", {
      paymentId: r.paymentId, approve: false, reason: "No llegó",
    }, AHORA);
    assert.equal((await user("ana")).membershipStatus, "none");
    assert.equal((await pago(r.paymentId)).rejectionReason, "No llegó");
    await requestPaymentCore(db, "ana", {planId: "guerrero", method: "cash"}, AHORA);
  });

  await t.test("no se puede revisar dos veces", async () => {
    const r = await requestPaymentCore(db, "ana", {
      planId: "guerrero", method: "cash",
    }, AHORA);
    const aprobar = () => reviewPaymentCore(
      db, "fran", {paymentId: r.paymentId, approve: true}, AHORA,
    );
    const resultados = await Promise.allSettled([aprobar(), aprobar()]);
    assert.equal(
      resultados.filter((x) => x.status === "fulfilled").length, 1,
    );
    assert.equal(
      chileDateKey((await user("ana")).expirationDate.toMillis()), "2027-01-21",
    );
  });

  await t.test("anular deja la membresía como estaba", async () => {
    await registrar();
    const segundo = await registrar({
      requestId: "zzzzzzzzzz1234567890", planId: "peleador",
    });
    assert.equal(
      chileDateKey((await user("ana")).expirationDate.toMillis()), "2027-02-20",
    );
    await falla(voidPaymentCore(db, "fran", {
      paymentId: "abcdefghij1234567890", reason: "error",
    }), /más reciente/);

    await voidPaymentCore(db, "fran", {
      paymentId: segundo.paymentId, reason: "Plan equivocado",
    });
    let ana = await user("ana");
    assert.equal(ana.planName, "Plan Guerrero");
    assert.equal(ana.classesPerMonth, 8);
    assert.equal(chileDateKey(ana.expirationDate.toMillis()), "2027-01-21");
    assert.equal((await pago(segundo.paymentId)).status, "voided");

    await voidPaymentCore(db, "fran", {
      paymentId: "abcdefghij1234567890", reason: "Era de otro alumno",
    });
    ana = await user("ana");
    assert.equal(ana.membershipStatus, "active");
    assert.equal(ana.expirationDate, undefined);
    assert.equal(ana.planName, undefined);
    await falla(voidPaymentCore(db, "fran", {
      paymentId: "abcdefghij1234567890", reason: "otra vez",
    }), /aprobado/);
  });
});
