/**
 * Cierre automático de asistencia.
 *
 * Regla de negocio (igual que AttendanceWindow en la app): el alumno puede
 * confirmar hasta 20 minutos después de que TERMINA la clase. La primera
 * clase del día dura 60 minutos y las demás 90. Al terminar se le recuerda
 * por push, y otra vez 10 minutos después; si no confirma, la reserva queda
 * como no asistida.
 *
 * Se hace aquí y no en la app para que ocurra aunque el alumno no la abra.
 */

import {onSchedule} from "firebase-functions/v2/scheduler";
import * as admin from "firebase-admin";
import {logger} from "firebase-functions";
import {collectTokens} from "./fcmTokens";
import {destinatarioDe} from "./dependientes";

const TZ = "America/Santiago";
const MINUTE = 60 * 1000;
const DAY = 24 * 60 * MINUTE;

const FIRST_CLASS_MINUTES = 60;
const CLASS_MINUTES = 90;
const GRACE_MINUTES = 20;

/** Segundo aviso: deja 10 minutos para reaccionar antes del cierre. */
const LAST_CALL_MINUTES = 10;

/** Días hacia atrás que se revisan, por si la función estuvo caída. */
const LOOKBACK_DAYS = 2;

// ============================================================================
// Lógica pura
// ============================================================================

export interface ScheduleInfo {
  id: string;
  time: string;
  daysOfWeek: number[];
}

export type Decision =
  "none" | "prompt" | "lastCall" | "noShow" | "attended" | "cancelled";

const partsFormat = new Intl.DateTimeFormat("en-US", {
  timeZone: TZ,
  hourCycle: "h23",
  year: "numeric",
  month: "2-digit",
  day: "2-digit",
  hour: "2-digit",
  minute: "2-digit",
  second: "2-digit",
});

function chileParts(ms: number): Record<string, string> {
  const parts: Record<string, string> = {};
  for (const p of partsFormat.formatToParts(new Date(ms))) {
    parts[p.type] = p.value;
  }
  return parts;
}

/** Fecha de calendario en Chile, "YYYY-MM-DD". */
export function chileDateKey(ms: number): string {
  const p = chileParts(ms);
  return `${p.year}-${p.month}-${p.day}`;
}

/** Hora en Chile, "HH:mm". */
export function chileTime(ms: number): string {
  const p = chileParts(ms);
  return `${p.hour}:${p.minute}`;
}

/** Instante (ms UTC) de una fecha y hora de pared en Chile. */
export function chileInstant(dateKey: string, hhmm: string): number {
  const [y, mo, d] = dateKey.split("-").map(Number);
  const [h, m] = hhmm.split(":").map(Number);
  const wall = Date.UTC(y, mo - 1, d, h, m);
  const offset = (ms: number) => {
    const p = chileParts(ms);
    return Date.UTC(
      +p.year, +p.month - 1, +p.day, +p.hour, +p.minute, +p.second,
    ) - ms;
  };
  // Segunda pasada: corrige el desfase si cae junto a un cambio de hora.
  return wall - offset(wall - offset(wall));
}

const toMinutes = (hhmm: string) => {
  const [h, m] = hhmm.split(":").map(Number);
  return h * 60 + m;
};

/**
 * ¿Es la primera clase del día? Los feriados de lunes a viernes usan el
 * horario del sábado: se detecta porque el horario reservado no incluye el
 * día real de la semana.
 */
export function isFirstClass(
  scheduleId: string,
  time: string,
  dateKey: string,
  schedules: ScheduleInfo[],
): boolean {
  const weekday = new Date(`${dateKey}T12:00:00Z`).getUTCDay() || 7;
  const own = schedules.find((s) => s.id === scheduleId);
  const day = own && !own.daysOfWeek.includes(weekday) ? 6 : weekday;
  const times = schedules
    .filter((s) => s.daysOfWeek.includes(day))
    .map((s) => toMinutes(s.time));
  return times.length > 0 && toMinutes(time) <= Math.min(...times);
}

/** Instante en que termina la clase. */
export function classEnd(
  scheduleId: string,
  time: string,
  dateKey: string,
  schedules: ScheduleInfo[],
): number {
  const minutes = isFirstClass(scheduleId, time, dateKey, schedules) ?
    FIRST_CLASS_MINUTES :
    CLASS_MINUTES;
  return chileInstant(dateKey, time) + minutes * MINUTE;
}

/** Hasta cuándo se puede confirmar una clase que termina en [endMs]. */
export const confirmDeadline = (endMs: number) =>
  endMs + GRACE_MINUTES * MINUTE;

/** Qué hacer con una reserva en [nowMs]. */
export function decide(
  booking: {
    status?: string;
    userConfirmedAttendance?: boolean;
    attendancePromptAt?: unknown;
    attendanceLastCallAt?: unknown;
  },
  endMs: number,
  suspended: boolean,
  nowMs: number,
): Decision {
  // Las versiones 1.0.3 y anteriores de la app dejan la confirmación
  // esperando una aprobación que ya no existe.
  if (booking.status === "pendingApproval") return "attended";
  if (booking.status !== "confirmed" || nowMs < endMs) return "none";
  // Clase suspendida: no se dictó, no puede contar como inasistencia.
  if (suspended) return "cancelled";
  if (booking.userConfirmedAttendance === true) return "attended";
  if (nowMs >= confirmDeadline(endMs)) return "noShow";
  if (nowMs >= endMs + LAST_CALL_MINUTES * MINUTE) {
    return booking.attendanceLastCallAt ? "none" : "lastCall";
  }
  return booking.attendancePromptAt ? "none" : "prompt";
}

// ============================================================================
// Barrido
// ============================================================================

const updateFor = (
  decision: Exclude<Decision, "none">,
  booking: admin.firestore.DocumentData,
): admin.firestore.UpdateData<admin.firestore.DocumentData> => {
  const now = admin.firestore.FieldValue.serverTimestamp();
  switch (decision) {
  case "attended":
    return {
      status: "attended",
      attendedAt: booking.attendanceConfirmedAt ?? now,
      attendedVia: "app",
      updatedAt: now,
    };
  case "noShow":
    return {status: "noShow", updatedAt: now};
  case "cancelled":
    return {
      status: "cancelled",
      cancelledAt: now,
      cancellationReason: "Clase suspendida",
      updatedAt: now,
    };
  case "prompt":
    return {attendancePromptAt: now};
  case "lastCall":
    return {attendanceLastCallAt: now};
  }
};

async function sendPrompt(
  db: admin.firestore.Firestore,
  kind: "prompt" | "lastCall",
  bookingId: string,
  booking: admin.firestore.DocumentData,
  endMs: number,
): Promise<void> {
  // Si la reserva es de un hijo, el aviso va al apoderado con su nombre.
  const dest = await destinatarioDe(db, booking.userId);
  const tokens = collectTokens(dest.data);
  if (tokens.length === 0) return;
  const clase = `${booking.scheduleType} de las ${booking.scheduleTime}`;
  const limite = chileTime(confirmDeadline(endMs));
  await db.collection("notifications").add({
    userId: dest.userId,
    ...(dest.forUserId ? {forUserId: dest.forUserId} : {}),
    fcmToken: tokens[0],
    tokens,
    title: dest.prefijo + (kind === "prompt" ?
      "¿Entrenaste hoy? 🥊" :
      "Último aviso: confirma tu clase ⏳"),
    body: kind === "prompt" ?
      `Confirma tu clase de ${clase} antes de las ${limite} para sumarla a ` +
        "Mi Camino." :
      `Si fuiste a ${clase}, confírmala antes de las ${limite} o quedará ` +
        "como no asistida.",
    data: {type: "attendance_prompt", bookingId},
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    sent: false,
  });
}

export async function sweepAttendance(
  db: admin.firestore.Firestore,
  nowMs: number,
): Promise<Record<string, number>> {
  const counts: Record<string, number> = {};
  const today = chileInstant(chileDateKey(nowMs), "00:00");
  const ts = admin.firestore.Timestamp;

  const snapshot = await db
    .collection("bookings")
    .where("classDate", ">=", ts.fromMillis(today - LOOKBACK_DAYS * DAY))
    .where("classDate", "<", ts.fromMillis(today + DAY))
    .get();
  const open = snapshot.docs.filter((d) =>
    ["confirmed", "pendingApproval"].includes(d.data().status));
  if (open.length === 0) return counts;

  const [schedulesSnap, overridesSnap] = await Promise.all([
    db.collection("class_schedules").where("active", "==", true).get(),
    db.collection("schedule_overrides").where("dateKey", "in", [
      ...new Set(open.map((d) => chileDateKey(d.data().classDate.toMillis()))),
    ]).get(),
  ]);
  const schedules: ScheduleInfo[] = schedulesSnap.docs.map((d) => ({
    id: d.id,
    time: d.data().time,
    daysOfWeek: d.data().daysOfWeek ?? [],
  }));
  const suspended = new Set(
    overridesSnap.docs
      .filter((d) => d.data().disabled === true)
      .map((d) => `${d.data().scheduleId}_${d.data().dateKey}`),
  );

  for (const doc of open) {
    try {
      const first = doc.data();
      const dateKey = chileDateKey(first.classDate.toMillis());
      const endMs = classEnd(
        first.scheduleId, first.scheduleTime, dateKey, schedules,
      );
      const isSuspended = suspended.has(`${first.scheduleId}_${dateKey}`);

      // Se decide con el dato releído: el alumno o el Kru pudieron marcarla
      // mientras corría el barrido.
      const decision = await db.runTransaction(async (tx) => {
        const booking = (await tx.get(doc.ref)).data();
        if (!booking) return "none";
        const d = decide(booking, endMs, isSuspended, nowMs);
        if (d !== "none") tx.update(doc.ref, updateFor(d, booking));
        return d;
      });
      if (decision === "none") continue;
      counts[decision] = (counts[decision] ?? 0) + 1;
      if (decision === "prompt" || decision === "lastCall") {
        await sendPrompt(db, decision, doc.id, first, endMs);
      }
    } catch (e) {
      // Una reserva mal formada no debe frenar al resto.
      logger.error(`❌ Asistencia: reserva ${doc.id}`, e);
    }
  }
  return counts;
}

export const closeAttendance = onSchedule(
  {schedule: "*/5 * * * *", timeZone: TZ},
  async () => {
    const counts = await sweepAttendance(admin.firestore(), Date.now());
    if (Object.keys(counts).length > 0) logger.info("🥊 Asistencia:", counts);
  },
);
