import 'package:cloud_firestore/cloud_firestore.dart';

/// Tokens FCM multi-dispositivo.
///
/// Históricamente cada usuario tenía UN `fcmToken` y el último login (web o
/// teléfono) pisaba al anterior, dejando al otro dispositivo sin push. Ahora
/// cada dispositivo guarda su token como llave del mapa `fcmTokens` y los
/// envíos van a la unión de todos; `fcmToken` se mantiene por compatibilidad
/// con versiones antiguas de la app y de las Cloud Functions.

/// Une el token legacy `fcmToken` con las llaves del mapa `fcmTokens`.
List<String> fcmTokensFromUser(Map<String, dynamic>? data) {
  final tokens = <String>{};
  final legacy = data?['fcmToken'];
  if (legacy is String && legacy.isNotEmpty) tokens.add(legacy);
  final map = data?['fcmTokens'];
  if (map is Map) {
    for (final key in map.keys) {
      if (key is String && key.isNotEmpty) tokens.add(key);
    }
  }
  return tokens.toList();
}

/// Guarda el token del dispositivo actual sin pisar los de otros dispositivos
/// (set con merge: agrega/actualiza solo su entrada del mapa).
Future<void> saveFcmToken(
  FirebaseFirestore firestore, {
  required String userId,
  required String token,
  required String platform,
}) {
  return firestore.collection('users').doc(userId).set({
    'fcmToken': token,
    'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
    'fcmTokens': {
      token: {'platform': platform, 'updatedAt': FieldValue.serverTimestamp()},
    },
  }, SetOptions(merge: true));
}

/// Guarda el resultado del último intento de registro de push en el doc del
/// usuario (campo `pushDiag`), para poder diagnosticar remotamente teléfonos
/// que no reciben notificaciones. Best-effort: nunca lanza.
Future<void> savePushDiag(
  FirebaseFirestore firestore, {
  required String userId,
  required Map<String, dynamic> diag,
}) async {
  try {
    // update y no set con merge: al iniciar sesión el doc puede no estar aún en
    // la caché local, y el merge dejaría ahí uno parcial, sin `role`, que
    // AuthViewModel leería como alumno aunque la cuenta sea admin.
    await firestore.collection('users').doc(userId).update({
      'pushDiag': {...diag, 'at': FieldValue.serverTimestamp()},
    });
  } catch (_) {
    // Si ni esto se puede escribir, el problema es Firestore/sesión y se
    // nota por la AUSENCIA de pushDiag.
  }
}

/// Crea el doc en `notifications` (que envía la Cloud Function) dirigido a
/// TODOS los dispositivos del usuario. Si no se entrega [userData], lee el
/// doc del usuario. Devuelve false si el usuario no tiene ningún token.
Future<bool> createPushForUser(
  FirebaseFirestore firestore, {
  required String userId,
  Map<String, dynamic>? userData,
  required String title,
  required String body,
  Map<String, dynamic>? data,
}) async {
  final user =
      userData ??
      (await firestore.collection('users').doc(userId).get()).data();
  final tokens = fcmTokensFromUser(user);
  if (tokens.isEmpty) return false;

  await firestore.collection('notifications').add({
    'userId': userId,
    'fcmToken': tokens.first,
    'tokens': tokens,
    'title': title,
    'body': body,
    'data': data ?? {},
    'createdAt': FieldValue.serverTimestamp(),
    'sent': false,
  });
  return true;
}
