/**
 * Tokens FCM multi-dispositivo.
 *
 * Históricamente cada usuario tenía UN `fcmToken` y el último login (web o
 * teléfono) pisaba al anterior, dejando al otro dispositivo sin push. Ahora
 * la app guarda un token por dispositivo en el mapa `fcmTokens` y los envíos
 * van a la unión de todos; `fcmToken` se mantiene por compatibilidad con
 * versiones antiguas de la app.
 */

import * as admin from "firebase-admin";
import {logger} from "firebase-functions";

/** Códigos de error de FCM que indican que el token ya no sirve. */
const DEAD_TOKEN_CODES = new Set([
  "messaging/registration-token-not-registered",
  "messaging/invalid-registration-token",
]);

/**
 * Une el token legacy `fcmToken` con las llaves del mapa `fcmTokens`.
 * @param {Record<string, unknown>|undefined} data Datos del doc del usuario.
 * @return {string[]} Tokens únicos del usuario (puede ser vacío).
 */
export function collectTokens(
  data: Record<string, unknown> | undefined,
): string[] {
  const tokens = new Set<string>();
  const legacy = data?.fcmToken;
  if (typeof legacy === "string" && legacy.length > 0) tokens.add(legacy);
  const map = data?.fcmTokens;
  if (map && typeof map === "object") {
    for (const key of Object.keys(map)) {
      if (key.length > 0) tokens.add(key);
    }
  }
  return [...tokens];
}

/**
 * Tokens cuyo envío falló porque el registro ya no existe en FCM.
 * @param {string[]} tokens Tokens enviados, en el mismo orden del batch.
 * @param {Array<{success: boolean, error?: {code?: string}}>} responses
 *   Respuestas de sendEachForMulticast alineadas a `tokens`.
 * @return {string[]} Tokens muertos que hay que eliminar del usuario.
 */
export function deadTokensFrom(
  tokens: string[],
  responses: Array<{success: boolean; error?: {code?: string}}>,
): string[] {
  const dead: string[] = [];
  responses.forEach((resp, i) => {
    if (!resp.success && DEAD_TOKEN_CODES.has(resp.error?.code ?? "")) {
      dead.push(tokens[i]);
    }
  });
  return dead;
}

/**
 * Elimina del doc del usuario los tokens muertos (entrada del mapa
 * `fcmTokens` y el campo legacy `fcmToken` si coincide).
 * @param {string|undefined} userId Uid del usuario dueño de los tokens.
 * @param {string[]} dead Tokens a eliminar.
 */
export async function pruneDeadTokens(
  userId: string | undefined,
  dead: string[],
): Promise<void> {
  if (!userId || dead.length === 0) return;
  try {
    const ref = admin.firestore().collection("users").doc(userId);
    const snap = await ref.get();
    if (!snap.exists) return;

    // Las llaves del mapa llevan caracteres especiales (':'), así que se
    // actualizan con FieldPath, no con rutas de string.
    const ops: unknown[] = [];
    for (const token of dead) {
      ops.push(new admin.firestore.FieldPath("fcmTokens", token));
      ops.push(admin.firestore.FieldValue.delete());
    }
    if (dead.includes(String(snap.data()?.fcmToken))) {
      ops.push(new admin.firestore.FieldPath("fcmToken"));
      ops.push(admin.firestore.FieldValue.delete());
    }
    await ref.update(
      ops[0] as admin.firestore.FieldPath,
      ops[1],
      ...ops.slice(2),
    );
    logger.info(`🧹 ${dead.length} token(s) muertos eliminados de ${userId}`);
  } catch (error) {
    // La limpieza es best-effort: no debe botar el envío.
    logger.warn(`No se pudieron limpiar tokens de ${userId}:`, error);
  }
}

/**
 * Envía la misma notificación a todos los tokens y limpia los muertos.
 * @param {object} opts Destino y contenido.
 * @param {string|undefined} opts.userId Uid (para limpiar tokens muertos).
 * @param {string[]} opts.tokens Tokens destino.
 * @param {string} opts.title Título de la push.
 * @param {string} opts.body Cuerpo de la push.
 * @param {Record<string, string>} opts.data Datos (valores string).
 * @param {string} opts.channelId Canal Android.
 * @param {string} [opts.category] Categoría APNs opcional.
 * @return {Promise<{successCount: number, failureCount: number,
 *   firstError?: string}>} Resumen del envío.
 */
export async function sendToTokens(opts: {
  userId?: string;
  tokens: string[];
  title: string;
  body: string;
  data: Record<string, string>;
  channelId: string;
  category?: string;
}): Promise<{
  successCount: number;
  failureCount: number;
  firstError?: string;
}> {
  const aps: admin.messaging.Aps = {sound: "default", badge: 1};
  if (opts.category) aps.category = opts.category;

  const response = await admin.messaging().sendEachForMulticast({
    tokens: opts.tokens,
    notification: {title: opts.title, body: opts.body},
    data: opts.data,
    android: {
      notification: {
        sound: "default",
        channelId: opts.channelId,
        priority: "high",
      },
    },
    apns: {payload: {aps}},
  });

  await pruneDeadTokens(
    opts.userId,
    deadTokensFrom(opts.tokens, response.responses),
  );

  const firstError = response.responses.find((r) => !r.success)?.error;
  return {
    successCount: response.successCount,
    failureCount: response.failureCount,
    firstError: firstError ? firstError.message : undefined,
  };
}
