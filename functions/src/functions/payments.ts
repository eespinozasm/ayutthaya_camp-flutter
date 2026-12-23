/**
 * Pagos y membresía.
 *
 * Toda escritura de `payments` pasa por aquí (las reglas la prohíben desde la
 * app): el monto sale del plan, solo los dueños aprueban, y el pago y la
 * membresía cambian juntos o no cambian.
 *
 *  - requestPayment: el alumno informa un pago (transferencia o efectivo).
 *  - reviewPayment: un dueño lo aprueba o lo rechaza.
 *  - registerPayment: un dueño registra un pago que ya recibió.
 *  - voidPayment: un dueño anula un pago mal ingresado.
 */

import * as admin from "firebase-admin";
import {onCall, HttpsError, CallableRequest} from "firebase-functions/v2/https";
import {logger} from "firebase-functions";
import {receivesOwnerAlerts} from "./adminNotifications";
import {chileDateKey, chileInstant} from "./attendance";
import {collectTokens} from "./fcmTokens";

type Db = admin.firestore.Firestore;
type Tx = admin.firestore.Transaction;
type Data = admin.firestore.DocumentData;

const DAY = 24 * 60 * 60 * 1000;
const SCHOOL_ID = "ayutthaya-camp";

/** Medios que informa el alumno: los confirma un dueño. */
const REQUEST_METHODS = ["transfer", "cash"];
/** Medios que registra un dueño al recibir el dinero. */
const REGISTER_METHODS = ["cash", "transfer", "pos"];

const METHOD_LABEL: Record<string, string> = {
  cash: "efectivo",
  transfer: "transferencia",
  pos: "tarjeta",
  webpay: "Webpay",
};

export const methodLabel = (method: unknown): string =>
  METHOD_LABEL[String(method)] ?? "transferencia";

/** Campos del alumno que cambia un pago: se guardan para poder anularlo. */
const MEMBERSHIP_FIELDS = [
  "membershipStatus",
  "expirationDate",
  "planId",
  "planName",
  "planDisplayName",
  "classesPerMonth",
  "lastPaymentDate",
  "lastPaymentId",
  "enrollmentDate",
];

const fail = (message: string) =>
  new HttpsError("failed-precondition", message);

const text = (value: unknown): string =>
  typeof value === "string" ? value.trim() : "";

// ============================================================================
// Reglas puras
// ============================================================================

/** Los dueños manejan los pagos; los coaches (classVisibility 'own') no. */
export const isPaymentManager = (user: Data | undefined): boolean =>
  user?.role === "admin" && receivesOwnerAlerts(user);

/** Suma días a una fecha de calendario "YYYY-MM-DD". */
const addDays = (dateKey: string, days: number): string =>
  new Date(Date.parse(`${dateKey}T12:00:00Z`) + days * DAY)
    .toISOString().slice(0, 10);

const expirationMs = (user: Data | undefined): number | null =>
  user?.expirationDate?.toMillis?.() ?? null;

/** ¿Tiene una membresía que sirva hoy? Sin vencimiento es acceso libre. */
export function isActiveNow(user: Data | undefined, nowMs: number): boolean {
  if (user?.membershipStatus !== "active") return false;
  const end = expirationMs(user);
  return end === null || end > nowMs;
}

/**
 * Período que compra un pago. Parte hoy, o al terminar el plan vigente para
 * que quien renueva antes no pierda días. Termina al final del día en Chile.
 */
export function computePeriod(
  user: Data | undefined,
  nowMs: number,
  durationDays: number,
): {startMs: number; endMs: number} {
  const end = expirationMs(user);
  const startMs = isActiveNow(user, nowMs) && end !== null ? end : nowMs;
  const endKey = addDays(chileDateKey(startMs), durationDays);
  return {startMs, endMs: chileInstant(endKey, "23:59")};
}

const longDate = (ms: number): string =>
  new Date(ms).toLocaleDateString("es-CL", {
    timeZone: "America/Santiago",
    day: "numeric",
    month: "long",
    year: "numeric",
  });

/** El comprobante debe estar en la carpeta del propio alumno. */
export const isOwnReceipt = (url: string, uid: string): boolean =>
  url.startsWith("https://firebasestorage.googleapis.com/") &&
  url.includes(`/o/receipts%2F${uid}%2F`);

// ============================================================================
// Lecturas
// ============================================================================

interface Plan {
  id: string;
  name: string;
  price: number;
  durationDays: number;
  classesPerMonth: number | null;
}

const toPlan = (doc: admin.firestore.DocumentSnapshot): Plan => {
  const d = doc.data() ?? {};
  const price = Number(d.price);
  if (!doc.exists || d.active === false || !(price > 0)) {
    throw fail("Ese plan ya no está disponible.");
  }
  return {
    id: doc.id,
    name: String(d.name),
    price,
    durationDays: Number(d.durationDays) || 30,
    classesPerMonth:
      typeof d.classesPerMonth === "number" ? d.classesPerMonth : null,
  };
};

const readPlan = async (db: Db, tx: Tx, planId: string): Promise<Plan> => {
  if (!planId) throw new HttpsError("invalid-argument", "Elige un plan.");
  return toPlan(await tx.get(db.collection("plans").doc(planId)));
};

const readUser = async (db: Db, tx: Tx, uid: string): Promise<Data> => {
  if (!uid) throw new HttpsError("invalid-argument", "Falta el alumno.");
  const doc = await tx.get(db.collection("users").doc(uid));
  if (!doc.exists) throw new HttpsError("not-found", "Alumno no encontrado.");
  return doc.data() as Data;
};

const readManager = async (db: Db, tx: Tx, uid: string): Promise<string> => {
  const doc = await tx.get(db.collection("users").doc(uid));
  if (!isPaymentManager(doc.data())) {
    throw new HttpsError(
      "permission-denied", "Solo los dueños pueden manejar los pagos.",
    );
  }
  return displayName(doc.data());
};

const readEnrollmentPrice = async (db: Db, tx: Tx): Promise<number> => {
  const doc = await tx.get(db.collection("schools").doc(SCHOOL_ID));
  const price = Number(doc.data()?.registrationPrice);
  if (!(price >= 0)) throw fail("Falta configurar el precio de la matrícula.");
  return price;
};

const hasPending = async (db: Db, tx: Tx, uid: string): Promise<boolean> => {
  const pending = await tx.get(
    db.collection("payments")
      .where("userId", "==", uid)
      .where("status", "==", "pending")
      .limit(1),
  );
  return !pending.empty;
};

const readPayment = async (db: Db, tx: Tx, id: string) => {
  if (!id) throw new HttpsError("invalid-argument", "Falta el pago.");
  const ref = db.collection("payments").doc(id);
  const doc = await tx.get(ref);
  if (!doc.exists) throw new HttpsError("not-found", "Pago no encontrado.");
  return {ref, payment: doc.data() as Data};
};

const displayName = (user: Data | undefined): string =>
  text(user?.name) || text(user?.nombre) || text(user?.email) || "Sin nombre";

// ============================================================================
// Escrituras
// ============================================================================

const timestamp = (ms: number) => admin.firestore.Timestamp.fromMillis(ms);
const now = () => admin.firestore.FieldValue.serverTimestamp();
const remove = () => admin.firestore.FieldValue.delete();

const paymentBase = (
  uid: string,
  user: Data,
  plan: Plan,
  enrollment: boolean,
  enrollmentPrice: number,
  method: string,
): Data => ({
  userId: uid,
  userName: displayName(user),
  userEmail: text(user.email),
  type: enrollment ? "enrollment" : "monthly",
  method,
  planId: plan.id,
  // La app muestra "Matrícula" como concepto y el plan aparte.
  plan: enrollment ? "Matrícula" : plan.name,
  enrollmentPlan: enrollment ? plan.name : null,
  amount: plan.price + (enrollment ? enrollmentPrice : 0),
  // Estado al que se vuelve si el pago se rechaza o se anula.
  previousStatus:
    user.membershipStatus === "pending" ? "none" : user.membershipStatus ?? "none",
});

/** Activa la membresía y devuelve lo que se anota en el pago. */
const activate = (
  db: Db,
  tx: Tx,
  uid: string,
  user: Data,
  plan: Plan,
  paymentId: string,
  enrollment: boolean,
  nowMs: number,
): Data => {
  const {startMs, endMs} = computePeriod(user, nowMs, plan.durationDays);
  const previous: Data = {};
  for (const field of MEMBERSHIP_FIELDS) previous[field] = user[field] ?? null;

  tx.update(db.collection("users").doc(uid), {
    membershipStatus: "active",
    expirationDate: timestamp(endMs),
    planId: plan.id,
    planName: plan.name,
    planDisplayName: plan.name,
    classesPerMonth: plan.classesPerMonth ?? remove(),
    lastPaymentDate: timestamp(nowMs),
    lastPaymentId: paymentId,
    ...(enrollment ? {enrollmentDate: timestamp(nowMs)} : {}),
    updatedAt: now(),
  });
  return {
    status: "approved",
    periodStart: timestamp(startMs),
    periodEnd: timestamp(endMs),
    previousMembership: previous,
  };
};

const notifyStudent = async (
  db: Db,
  uid: string,
  title: string,
  body: string,
  paymentId: string,
  type: string,
): Promise<void> => {
  try {
    const user = await db.collection("users").doc(uid).get();
    const tokens = collectTokens(user.data());
    if (tokens.length === 0) return;
    await db.collection("notifications").add({
      userId: uid,
      fcmToken: tokens[0],
      tokens,
      title,
      body,
      data: {type, paymentId},
      createdAt: now(),
      sent: false,
    });
  } catch (error) {
    // El pago ya quedó guardado: que falle el aviso no debe deshacerlo.
    logger.warn(`No se pudo avisar al alumno ${uid}:`, error);
  }
};

const notifyApproved = (
  db: Db, uid: string, planName: string, endMs: number, paymentId: string,
) => notifyStudent(
  db, uid,
  "✅ Pago confirmado",
  `Tu ${planName} está activo hasta el ${longDate(endMs)}.`,
  paymentId, "payment_approved",
);

// ============================================================================
// Operaciones
// ============================================================================

export interface PaymentResult {
  paymentId: string;
  /** Hasta cuándo queda activo (ms), si el pago activó la membresía. */
  expiresAt?: number;
}

export async function requestPaymentCore(
  db: Db, uid: string, input: Data, nowMs: number,
): Promise<PaymentResult> {
  const method = text(input.method);
  if (!REQUEST_METHODS.includes(method)) {
    throw new HttpsError("invalid-argument", "Elige cómo vas a pagar.");
  }
  const receiptUrl = text(input.receiptUrl);
  if (method === "transfer" && !isOwnReceipt(receiptUrl, uid)) {
    throw new HttpsError(
      "invalid-argument", "Adjunta el comprobante de la transferencia.",
    );
  }
  const paidAt = Number(input.paymentDateMs);
  const enrollment = input.enrollment === true;
  const ref = db.collection("payments").doc();

  await db.runTransaction(async (tx) => {
    const user = await readUser(db, tx, uid);
    const plan = await readPlan(db, tx, text(input.planId));
    const price = enrollment ? await readEnrollmentPrice(db, tx) : 0;
    if (await hasPending(db, tx, uid)) {
      throw fail("Ya tienes un pago en revisión. Espera la respuesta antes de enviar otro.");
    }
    tx.create(ref, {
      ...paymentBase(uid, user, plan, enrollment, price, method),
      status: "pending",
      receiptUrl: method === "transfer" ? receiptUrl : "",
      paymentDate: timestamp(paidAt > 0 && paidAt <= nowMs ? paidAt : nowMs),
      createdAt: now(),
    });
    // Mientras se revisa no puede reservar, salvo que le queden días pagados.
    if (!isActiveNow(user, nowMs)) {
      tx.update(db.collection("users").doc(uid), {
        membershipStatus: "pending", updatedAt: now(),
      });
    }
  });
  return {paymentId: ref.id};
}

export async function registerPaymentCore(
  db: Db, managerId: string, input: Data, nowMs: number,
): Promise<PaymentResult> {
  const method = text(input.method);
  if (!REGISTER_METHODS.includes(method)) {
    throw new HttpsError("invalid-argument", "Elige el medio de pago.");
  }
  // El id lo pone la app: reintentar el mismo registro no cobra dos veces.
  const requestId = text(input.requestId);
  if (!/^[A-Za-z0-9]{16,40}$/.test(requestId)) {
    throw new HttpsError("invalid-argument", "Falta el identificador del pago.");
  }
  const uid = text(input.userId);
  const enrollment = input.enrollment === true;
  const ref = db.collection("payments").doc(requestId);

  const result = await db.runTransaction(async (tx) => {
    const manager = await readManager(db, tx, managerId);
    const existing = await tx.get(ref);
    if (existing.exists) {
      return {
        repeated: true,
        planName: "",
        expiresAt: existing.data()?.periodEnd?.toMillis?.() ?? nowMs,
      };
    }
    const user = await readUser(db, tx, uid);
    const plan = await readPlan(db, tx, text(input.planId));
    const price = enrollment ? await readEnrollmentPrice(db, tx) : 0;
    if (await hasPending(db, tx, uid)) {
      throw fail("Este alumno tiene un pago por revisar. Apruébalo o recházalo en Pagos.");
    }
    const applied = activate(
      db, tx, uid, user, plan, ref.id, enrollment, nowMs,
    );
    tx.create(ref, {
      ...paymentBase(uid, user, plan, enrollment, price, method),
      ...applied,
      receiptUrl: "",
      paymentDate: timestamp(nowMs),
      createdAt: now(),
      registeredBy: managerId,
      reviewedBy: managerId,
      reviewedByName: manager,
      reviewedAt: now(),
    });
    return {
      repeated: false,
      planName: plan.name,
      expiresAt: applied.periodEnd.toMillis() as number,
    };
  });

  if (!result.repeated) {
    await notifyApproved(db, uid, result.planName, result.expiresAt, ref.id);
  }
  return {paymentId: ref.id, expiresAt: result.expiresAt};
}

export async function reviewPaymentCore(
  db: Db, managerId: string, input: Data, nowMs: number,
): Promise<PaymentResult> {
  const approve = input.approve === true;
  const reason = text(input.reason);
  if (!approve && !reason) {
    throw new HttpsError("invalid-argument", "Escribe el motivo del rechazo.");
  }

  const result = await db.runTransaction(async (tx) => {
    const manager = await readManager(db, tx, managerId);
    const {ref, payment} = await readPayment(db, tx, text(input.paymentId));
    if (payment.status !== "pending") throw fail("Este pago ya fue revisado.");
    const uid = String(payment.userId);
    const user = await readUser(db, tx, uid);
    const reviewed = {
      reviewedBy: managerId, reviewedByName: manager, reviewedAt: now(),
    };

    if (!approve) {
      tx.update(ref, {...reviewed, status: "rejected", rejectionReason: reason});
      if (user.membershipStatus === "pending") {
        tx.update(db.collection("users").doc(uid), {
          membershipStatus: payment.previousStatus ?? "none", updatedAt: now(),
        });
      }
      return {uid, paymentId: ref.id, planName: "", expiresAt: undefined};
    }

    const plan = await readPlan(db, tx, text(payment.planId));
    const applied = activate(
      db, tx, uid, user, plan, ref.id, payment.type === "enrollment", nowMs,
    );
    tx.update(ref, {...applied, ...reviewed});
    return {
      uid,
      paymentId: ref.id,
      planName: plan.name,
      expiresAt: applied.periodEnd.toMillis() as number,
    };
  });

  if (result.expiresAt !== undefined) {
    await notifyApproved(
      db, result.uid, result.planName, result.expiresAt, result.paymentId,
    );
  } else {
    await notifyStudent(
      db, result.uid,
      "❌ No pudimos confirmar tu pago",
      `Motivo: ${reason}. Revísalo y vuelve a enviarlo desde Pagos.`,
      result.paymentId, "payment_rejected",
    );
  }
  return {paymentId: result.paymentId, expiresAt: result.expiresAt};
}

export async function voidPaymentCore(
  db: Db, managerId: string, input: Data,
): Promise<PaymentResult> {
  const reason = text(input.reason);
  if (!reason) {
    throw new HttpsError("invalid-argument", "Escribe el motivo de la anulación.");
  }

  const result = await db.runTransaction(async (tx) => {
    const manager = await readManager(db, tx, managerId);
    const {ref, payment} = await readPayment(db, tx, text(input.paymentId));
    if (payment.status !== "approved") {
      throw fail("Solo se puede anular un pago aprobado.");
    }
    const uid = String(payment.userId);
    const user = await readUser(db, tx, uid);
    const previous = payment.previousMembership as Data | undefined;
    if (!previous) {
      throw fail("Este pago es anterior al sistema actual y no se puede anular aquí.");
    }
    if (user.lastPaymentId !== ref.id) {
      throw fail("Este alumno tiene un pago más reciente. Anula primero ese.");
    }

    const restored: Data = {updatedAt: now()};
    for (const field of MEMBERSHIP_FIELDS) {
      restored[field] = previous[field] ?? remove();
    }
    restored.membershipStatus = previous.membershipStatus === "pending" ?
      payment.previousStatus ?? "none" :
      previous.membershipStatus ?? "none";
    tx.update(db.collection("users").doc(uid), restored);
    tx.update(ref, {
      status: "voided",
      voidReason: reason,
      voidedBy: managerId,
      voidedByName: manager,
      voidedAt: now(),
    });
    return {uid, paymentId: ref.id};
  });

  await notifyStudent(
    db, result.uid,
    "Se anuló un pago",
    `Motivo: ${reason}. Si crees que es un error, habla con el gimnasio.`,
    result.paymentId, "payment_voided",
  );
  return {paymentId: result.paymentId};
}

// ============================================================================
// Funciones que llama la app
// ============================================================================

const callable = (
  name: string,
  run: (db: Db, uid: string, data: Data) => Promise<PaymentResult>,
) => onCall(
  {region: "us-central1", cors: true},
  async (request: CallableRequest<Data>): Promise<PaymentResult> => {
    const uid = request.auth?.uid;
    if (!uid) {
      throw new HttpsError("unauthenticated", "Inicia sesión para continuar.");
    }
    try {
      const result = await run(admin.firestore(), uid, request.data ?? {});
      logger.info(`💳 ${name}`, {by: uid, ...result});
      return result;
    } catch (error) {
      if (error instanceof HttpsError) throw error;
      logger.error(`❌ ${name}`, error);
      throw new HttpsError(
        "internal", "No se pudo guardar el pago. Inténtalo de nuevo.",
      );
    }
  },
);

export const requestPayment = callable("requestPayment",
  (db, uid, data) => requestPaymentCore(db, uid, data, Date.now()));

export const registerPayment = callable("registerPayment",
  (db, uid, data) => registerPaymentCore(db, uid, data, Date.now()));

export const reviewPayment = callable("reviewPayment",
  (db, uid, data) => reviewPaymentCore(db, uid, data, Date.now()));

export const voidPayment = callable("voidPayment",
  (db, uid, data) => voidPaymentCore(db, uid, data));
