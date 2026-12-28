import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fcm_tokens.dart';

/// Servicio para manejar notificaciones push con Firebase Cloud Messaging
class NotificationService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  /// Identifica el dispositivo en el mapa fcmTokens ('web', 'ios', 'android').
  String get _platformName =>
      kIsWeb ? 'web' : defaultTargetPlatform.name.toLowerCase();

  /// Inicializar el servicio de notificaciones
  Future<void> initialize() async {
    try {
      // En web, las notificaciones solo funcionan en HTTPS o localhost
      if (kIsWeb) {
        debugPrint('🌐 Inicializando notificaciones en web...');
        debugPrint('   Nota: Requiere HTTPS o localhost');
      }

      // Solicitar permisos
      NotificationSettings settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      debugPrint(
        '📱 Permisos de notificación: ${settings.authorizationStatus}',
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        debugPrint('✅ Notificaciones autorizadas');

        // iOS: sin esto los push NO se muestran con la app en primer plano
        // (llegan a onMessage pero no hay banner ni sonido).
        // badge: false a propósito: con la app abierta el badge del ícono
        // solo se limpia al volver a primer plano (AppDelegate), así que un
        // push recibido en primer plano dejaría el "1" pegado al salir.
        await _messaging.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: false,
          sound: true,
        );

        // Configurar handlers
        _setupMessageHandlers();
      } else {
        debugPrint('❌ Notificaciones no autorizadas');
      }

      // Los listeners se registran SIEMPRE, incluso sin permiso: así el
      // diagnóstico pushDiag queda escrito en el doc del usuario y, si el
      // permiso se activa después en Ajustes, el próximo arranque guarda el
      // token sin más cambios.
      //
      // OJO: en este punto del arranque currentUser aún es null (Firebase
      // Auth restaura la sesión de forma asíncrona), por eso se escucha
      // authStateChanges: emite al restaurar la sesión persistida y también
      // en cada login.
      FirebaseAuth.instance.authStateChanges().listen((user) {
        if (user != null) {
          saveUserToken(user.uid);
        }
      });

      // Y re-guardar automáticamente cuando FCM rote el token.
      _messaging.onTokenRefresh.listen((newToken) async {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid == null) return;
        try {
          await saveFcmToken(
            _firestore,
            userId: uid,
            token: newToken,
            platform: _platformName,
          );
          debugPrint('🔄 FCM token rotado y guardado');
        } catch (e) {
          debugPrint('⚠️ Error guardando token rotado: $e');
        }
      });
    } catch (e) {
      debugPrint('❌ Error inicializando notificaciones: $e');
      // No lanzar error, continuar sin notificaciones
    }
  }

  /// Configurar handlers para mensajes
  void _setupMessageHandlers() {
    // Mensaje cuando app está en foreground
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint('📨 Mensaje recibido (foreground):');
      debugPrint('   Título: ${message.notification?.title}');
      debugPrint('   Cuerpo: ${message.notification?.body}');
      debugPrint('   Data: ${message.data}');

      // Aquí puedes mostrar un diálogo o notificación local
    });

    // Mensaje cuando app está en background y usuario toca notificación
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      debugPrint('📬 Mensaje abierto (background):');
      debugPrint('   Data: ${message.data}');

      // Navegar a una página específica según el tipo de notificación
      _handleNotificationTap(message.data);
    });

    // Verificar si la app se abrió desde una notificación
    _messaging.getInitialMessage().then((message) {
      if (message != null) {
        debugPrint('🚀 App iniciada desde notificación:');
        debugPrint('   Data: ${message.data}');
        _handleNotificationTap(message.data);
      }
    });
  }

  /// Manejar tap en notificación
  void _handleNotificationTap(Map<String, dynamic> data) {
    final type = data['type'];
    debugPrint('👆 Notificación tocada - Tipo: $type');

    // Aquí puedes navegar a páginas específicas según el tipo
    switch (type) {
      case 'payment_approved':
        // Navegar a lista de alumnos o pagos
        break;
      case 'class_reminder':
        // Navegar a mis clases
        break;
      default:
        break;
    }
  }

  /// Guardar FCM token del usuario en Firestore.
  /// Pase lo que pase, deja la evidencia del intento en `pushDiag` (campo
  /// del doc del usuario) para poder diagnosticar dispositivos a distancia.
  Future<void> saveUserToken(String userId) async {
    String? permission;
    String? apnsState;
    String? token;
    String? errorMsg;
    try {
      final settings = await _messaging.getNotificationSettings();
      permission = settings.authorizationStatus.name;

      // En web, verificar si estamos en un contexto seguro (HTTPS)
      if (kIsWeb) {
        debugPrint('🌐 Intentando obtener FCM token en web...');

        // Verificar si el navegador soporta notificaciones
        if (!await _isNotificationSupported()) {
          debugPrint('⚠️ Navegador no soporta notificaciones push');
          errorMsg = 'navegador sin soporte o permiso denegado';
        }
      }

      // iOS: getToken() lanza "apns-token-not-set" si se llama antes de que
      // Apple entregue el token APNs (carrera típica justo tras el arranque
      // o el login). Esperamos hasta ~15 s a que esté disponible.
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        String? apnsToken;
        for (var i = 0; i < 15; i++) {
          apnsToken = await _messaging.getAPNSToken();
          if (apnsToken != null) break;
          debugPrint('⏳ Esperando token APNs... (${i + 1}s)');
          await Future.delayed(const Duration(seconds: 1));
        }
        apnsState = apnsToken != null ? 'ok' : 'no llegó en 15s';
      }

      if (errorMsg == null) {
        token = await _messaging.getToken(
          vapidKey: kIsWeb
              ? dotenv.env['VAPID_KEY'] // ✅ Desde .env (más seguro)
              : null,
        );

        if (token != null) {
          // Guarda el token de ESTE dispositivo sin pisar los de otros
          // (mapa fcmTokens; el campo fcmToken queda por compatibilidad).
          await saveFcmToken(
            _firestore,
            userId: userId,
            token: token,
            platform: _platformName,
          );

          debugPrint('✅ FCM Token guardado para usuario: $userId');
        } else {
          debugPrint('⚠️ No se pudo obtener FCM token');
        }
      }
    } catch (e) {
      errorMsg = e.toString();
      // Manejar específicamente el error del service worker en web
      if (errorMsg.contains('failed-service-worker-registration')) {
        debugPrint('⚠️ Service Worker no disponible en este entorno');
        debugPrint(
          '   Las notificaciones push solo funcionan en HTTPS o localhost',
        );
      } else {
        debugPrint('❌ Error guardando FCM token: $e');
      }
      // No lanzar el error, solo registrar
    }

    // El AppDelegate deja en NSUserDefaults el resultado del registro APNs
    // nativo (llegó / falló / sin respuesta de Apple); súbelo también.
    String? apnsNativo;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      try {
        apnsNativo = (await SharedPreferences.getInstance()).getString(
          'apnsNativeDiag',
        );
      } catch (_) {}
    }

    await savePushDiag(
      _firestore,
      userId: userId,
      diag: {
        'platform': _platformName,
        'permission': permission,
        'apns': apnsState,
        'apnsNativo': apnsNativo,
        'tokenObtenido': token != null,
        'error': errorMsg,
      },
    );
  }

  /// Verificar si las notificaciones están soportadas
  Future<bool> _isNotificationSupported() async {
    if (!kIsWeb) return true;

    try {
      // En web, verificar permisos
      NotificationSettings settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      return settings.authorizationStatus != AuthorizationStatus.denied;
    } catch (e) {
      debugPrint('⚠️ Error verificando soporte de notificaciones: $e');
      return false;
    }
  }

  /// Enviar notificación a un usuario específico
  Future<void> sendNotificationToUser({
    required String userId,
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    try {
      final created = await createPushForUser(
        _firestore,
        userId: userId,
        title: title,
        body: body,
        data: data,
      );

      if (created) {
        debugPrint('✅ Notificación creada para usuario: $userId');
      } else {
        debugPrint('⚠️ Usuario $userId no tiene FCM token');
      }
    } catch (e) {
      debugPrint('❌ Error enviando notificación: $e');
    }
  }

  /// Enviar notificación a todos los admins.
  /// Solo funciona desde una sesión admin: las reglas de Firestore impiden a
  /// los alumnos leer `users` (los eventos de alumnos los cubren los triggers
  /// notifyAdminsOn* en Cloud Functions).
  Future<void> sendNotificationToAdmins({
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    try {
      final adminsSnapshot = await _firestore
          .collection('users')
          .where('role', isEqualTo: 'admin')
          .get();

      var created = 0;
      for (var doc in adminsSnapshot.docs) {
        final ok = await createPushForUser(
          _firestore,
          userId: doc.id,
          userData: doc.data(),
          title: title,
          body: body,
          data: data,
        );
        if (ok) created++;
      }

      debugPrint('✅ Notificaciones creadas para $created admins');
    } catch (e) {
      debugPrint('❌ Error enviando notificaciones a admins: $e');
    }
  }

  /// El único aviso antes de la clase coincide con el momento en que se abre
  /// la confirmación de asistencia (ver AttendanceWindow).
  static const classReminderLead = Duration(minutes: 15);

  /// Programar el recordatorio de una clase
  Future<void> scheduleClassReminder({
    required String bookingId,
    required String userId,
    required String className,
    required String classTime,
    required DateTime classDate,
  }) async {
    try {
      final timeParts = classTime.split(':');
      final classDateTime = DateTime(
        classDate.year,
        classDate.month,
        classDate.day,
        int.parse(timeParts[0]),
        int.parse(timeParts[1]),
      );

      final reminderTime = classDateTime.subtract(classReminderLead);
      // Quien reserva sobre la hora ya sabe que la clase está por empezar.
      if (reminderTime.isBefore(DateTime.now())) return;

      final minutos = classReminderLead.inMinutes;

      // Crear documento de recordatorio programado.
      // OJO: los valores de 'data' deben ser strings (requisito de FCM).
      await _firestore.collection('scheduled_notifications').add({
        'bookingId': bookingId,
        'userId': userId,
        'title': 'Tu clase empieza en $minutos minutos 🥊',
        'body':
            '$className a las $classTime. Cuando llegues, confirma tu '
            'asistencia en la app o escanea el QR.',
        'data': {
          'type': 'class_reminder',
          'bookingId': bookingId,
          'minutesBefore': '$minutos',
        },
        'scheduledFor': Timestamp.fromDate(reminderTime),
        'sent': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

      debugPrint(
        '⏰ Recordatorio programado para $minutos min antes: $reminderTime',
      );
    } catch (e) {
      debugPrint('❌ Error programando recordatorio: $e');
    }
  }

  /// Cancelar recordatorios de una clase
  Future<void> cancelClassReminders(String bookingId) async {
    try {
      final reminders = await _firestore
          .collection('scheduled_notifications')
          .where('bookingId', isEqualTo: bookingId)
          .where('sent', isEqualTo: false)
          .get();

      for (var doc in reminders.docs) {
        await doc.reference.delete();
      }

      debugPrint('✅ Recordatorios cancelados para booking: $bookingId');
    } catch (e) {
      debugPrint('❌ Error cancelando recordatorios: $e');
    }
  }
}
