/**
 * Notificaciones push (FCM)
 *
 * Migradas del index.js original (que nunca se desplegaba: el build usa
 * este árbol TypeScript). Flujo:
 *  - La app escribe en `notifications` -> sendImmediateNotification envía.
 *  - La app agenda en `scheduled_notifications` ->
 *    processScheduledNotifications (cada minuto) envía los vencidos.
 *  - cleanupOldNotifications borra los enviados hace más de 30 días.
 */

import {onDocumentCreated} from "firebase-functions/v2/firestore";
import {onSchedule} from "firebase-functions/v2/scheduler";
import * as admin from "firebase-admin";
import {logger} from "firebase-functions";
import {collectTokens, sendToTokens} from "./fcmTokens";
import {destinatarioDe} from "./dependientes";

// ============================================================================
// 1. Notificaciones inmediatas: se dispara al crear un doc en `notifications`
// ============================================================================
export const sendImmediateNotification = onDocumentCreated(
  "notifications/{notificationId}",
  async (event) => {
    const snapshot = event.data;
    if (!snapshot) {
      logger.warn("Evento sin datos, omitiendo");
      return null;
    }

    const notification = snapshot.data();
    logger.info("📨 Nueva notificación:", event.params.notificationId);

    try {
      if (notification.sent) {
        logger.warn("Notificación ya enviada, omitiendo");
        return null;
      }

      // Todos los dispositivos del usuario: docs nuevos traen `tokens`,
      // los antiguos solo `fcmToken`; como último recurso se resuelve
      // desde el doc del usuario.
      let tokens: string[] = Array.isArray(notification.tokens) ?
        notification.tokens.filter((t: unknown) => typeof t === "string") :
        [];
      if (tokens.length === 0 && notification.fcmToken) {
        tokens = [String(notification.fcmToken)];
      }
      if (tokens.length === 0 && notification.userId) {
        const userDoc = await admin
          .firestore()
          .collection("users")
          .doc(String(notification.userId))
          .get();
        tokens = collectTokens(userDoc.data());
      }
      if (tokens.length === 0) {
        await snapshot.ref.update({
          sent: false,
          error: "Sin fcmToken",
          errorAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        return null;
      }

      const result = await sendToTokens({
        userId: notification.userId,
        tokens,
        title: notification.title,
        body: notification.body,
        data: notification.data || {},
        channelId: "default",
      });

      if (result.successCount === 0) {
        throw new Error(result.firstError ?? "Envío falló en todos los tokens");
      }

      const summary = `${result.successCount}/${tokens.length} dispositivos`;
      logger.info("✅ Notificación enviada:", summary);

      await snapshot.ref.update({
        sent: true,
        sentAt: admin.firestore.FieldValue.serverTimestamp(),
        response: summary,
      });
      return {success: true, messageId: summary};
    } catch (error) {
      const msg = error instanceof Error ? error.message : String(error);
      logger.error("❌ Error enviando notificación:", msg);
      await snapshot.ref.update({
        sent: false,
        error: msg,
        errorAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      return {success: false, error: msg};
    }
  },
);

// ============================================================================
// 2. Recordatorios programados: corre cada minuto
// ============================================================================

/**
 * Antes de la clase hay un solo aviso, el de 15 minutos. Las versiones 1.0.3
 * y anteriores de la app siguen agendando también uno de 30.
 */
export const isRetiredReminder = (reminder: {
  data?: {minutesBefore?: unknown};
}): boolean => Number(reminder.data?.minutesBefore) === 30;

export const processScheduledNotifications = onSchedule(
  {
    schedule: "* * * * *",
    timeZone: "America/Santiago",
  },
  async () => {
    try {
      const now = admin.firestore.Timestamp.now();
      const fiveMinutesAgo = admin.firestore.Timestamp.fromMillis(
        now.toMillis() - 5 * 60 * 1000,
      );

      const snapshot = await admin
        .firestore()
        .collection("scheduled_notifications")
        .where("sent", "==", false)
        .where("scheduledFor", "<=", now)
        .where("scheduledFor", ">=", fiveMinutesAgo)
        .limit(50)
        .get();

      if (snapshot.empty) return;

      logger.info(`📋 ${snapshot.size} recordatorios para enviar`);
      const promises: Promise<unknown>[] = [];

      for (const doc of snapshot.docs) {
        const reminder = doc.data();

        if (isRetiredReminder(reminder)) {
          await doc.ref.update({
            sent: true,
            sentAt: admin.firestore.FieldValue.serverTimestamp(),
            response: "Omitido: aviso de 30 minutos retirado",
          });
          continue;
        }

        // Un recordatorio de un hijo va al apoderado, con su nombre.
        const dest = await destinatarioDe(admin.firestore(), reminder.userId);

        const tokens = dest.existe ? collectTokens(dest.data) : [];
        if (tokens.length === 0) {
          await doc.ref.update({
            sent: false,
            error: dest.existe ?
              "FCM token no disponible" :
              "Usuario no encontrado",
            errorAt: admin.firestore.FieldValue.serverTimestamp(),
          });
          continue;
        }

        // FCM exige que todos los valores de data sean strings; los docs
        // antiguos guardaban minutesBefore como número.
        const safeData: Record<string, string> = {};
        for (const [k, v] of Object.entries(reminder.data || {})) {
          safeData[k] = String(v);
        }

        promises.push(
          sendToTokens({
            userId: dest.userId,
            tokens,
            title: dest.prefijo + reminder.title,
            body: reminder.body,
            data: safeData,
            channelId: "class_reminders",
            category: "CLASS_REMINDER",
          })
            .then((result) => {
              if (result.successCount === 0) {
                throw new Error(
                  result.firstError ?? "Envío falló en todos los tokens",
                );
              }
              return doc.ref.update({
                sent: true,
                sentAt: admin.firestore.FieldValue.serverTimestamp(),
                response: `${result.successCount}/${tokens.length} dispositivos`,
              });
            })
            .catch((error) =>
              doc.ref.update({
                sent: false,
                error: error.message,
                errorAt: admin.firestore.FieldValue.serverTimestamp(),
              }),
            ),
        );
      }

      await Promise.all(promises);
      logger.info(`✅ ${promises.length} recordatorios procesados`);
    } catch (error) {
      logger.error("❌ Error procesando recordatorios:", error);
    }
  },
);

// ============================================================================
// 3. Limpieza diaria de notificaciones enviadas (> 30 días)
// ============================================================================
export const cleanupOldNotifications = onSchedule(
  {
    schedule: "0 2 * * *",
    timeZone: "America/Santiago",
  },
  async () => {
    try {
      const thirtyDaysAgo = admin.firestore.Timestamp.fromMillis(
        Date.now() - 30 * 24 * 60 * 60 * 1000,
      );

      const [notifications, reminders] = await Promise.all([
        admin
          .firestore()
          .collection("notifications")
          .where("sent", "==", true)
          .where("sentAt", "<=", thirtyDaysAgo)
          .limit(500)
          .get(),
        admin
          .firestore()
          .collection("scheduled_notifications")
          .where("sent", "==", true)
          .where("sentAt", "<=", thirtyDaysAgo)
          .limit(500)
          .get(),
      ]);

      const deletes = [
        ...notifications.docs.map((d) => d.ref.delete()),
        ...reminders.docs.map((d) => d.ref.delete()),
      ];
      await Promise.all(deletes);
      logger.info(`🧹 ${deletes.length} notificaciones antiguas eliminadas`);
    } catch (error) {
      logger.error("❌ Error en limpieza:", error);
    }
  },
);
