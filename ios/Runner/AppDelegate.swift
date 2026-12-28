import Flutter
import UIKit
import UserNotifications
import FirebaseCore
import FirebaseMessaging

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Registro APNs explícito: no depender de que el plugin lo invoque.
    logApnsDiag("registerForRemoteNotifications llamado, sin respuesta aún")
    application.registerForRemoteNotifications()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }

  // Las functions envían cada push con aps.badge = 1 para que el ícono
  // muestre el globo rojo. iOS NO lo borra solo: hay que ponerlo en 0 al
  // abrir o volver a la app, si no el "1" queda pegado para siempre.
  override func applicationDidBecomeActive(_ application: UIApplication) {
    clearAppBadge()
    super.applicationDidBecomeActive(application)
  }

  private func clearAppBadge() {
    if #available(iOS 16.0, *) {
      UNUserNotificationCenter.current().setBadgeCount(0) { error in
        if let error = error {
          NSLog("Badge: no se pudo limpiar: \(error.localizedDescription)")
        }
      }
    } else {
      UIApplication.shared.applicationIconBadgeNumber = 0
    }
  }

  // Deja el estado del registro APNs donde Dart puede leerlo:
  // shared_preferences usa NSUserDefaults con el prefijo "flutter.".
  // La app lo sube a Firestore en pushDiag para diagnóstico remoto.
  private func logApnsDiag(_ message: String) {
    let stamp = ISO8601DateFormatter().string(from: Date())
    UserDefaults.standard.set("\(stamp) \(message)", forKey: "flutter.apnsNativeDiag")
    NSLog("APNs diag: \(message)")
  }

  // Reenvía el token a Firebase Messaging. OJO: Firebase se configura desde
  // Dart (async tras el arranque); si el token APNs llega ANTES —típico en un
  // teléfono que ya registró antes y lo recibe del cache de iOS al instante—
  // no se puede descartar: se reintenta hasta ~30 s.
  private func forwardApnsToken(_ deviceToken: Data, attempt: Int = 0) {
    if FirebaseApp.app() != nil {
      Messaging.messaging().apnsToken = deviceToken
      // El hex del token permite probar la entrega directa contra APNs
      // (diagnóstico del topic); solo queda en el doc del propio usuario.
      let hex = deviceToken.map { String(format: "%02x", $0) }.joined()
      logApnsDiag("token APNs entregado a Firebase (reintento \(attempt)) hex=\(hex)")
    } else if attempt < 30 {
      DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
        self?.forwardApnsToken(deviceToken, attempt: attempt + 1)
      }
    } else {
      logApnsDiag("token APNs DESCARTADO: Firebase no se configuró en 30s")
    }
  }

  // Reenvío explícito del token APNs a Firebase Messaging: con la plantilla
  // implicit-engine de Flutter el swizzling del plugin no engancha este
  // callback y getToken() queda esperando el token APNs para siempre
  // ("apns-token-not-set").
  override func application(
    _ application: UIApplication,
    didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    logApnsDiag("Apple entregó el token APNs")
    forwardApnsToken(deviceToken)
    super.application(
      application,
      didRegisterForRemoteNotificationsWithDeviceToken: deviceToken
    )
  }

  override func application(
    _ application: UIApplication,
    didFailToRegisterForRemoteNotificationsWithError error: Error
  ) {
    logApnsDiag("FALLO registro APNs: \(error.localizedDescription)")
    super.application(
      application,
      didFailToRegisterForRemoteNotificationsWithError: error
    )
  }
}
