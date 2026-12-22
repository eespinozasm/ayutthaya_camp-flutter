# Plan: clase sábado, push admin, pantalla completa y panel de anuncios

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Agregar la clase del sábado 15:00 (Dante), diagnosticar por qué no llegan push a los admins, corregir la franja negra superior en iPhone, y construir el panel de anuncios admin → alumnos (push + banner en la app).

**Architecture:** Los horarios son datos en Firestore (`class_schedules`), sin código. Los anuncios siguen el patrón del proyecto: `lib/features/announcements/` con `models/` + `services/` (Firestore inyectable, testeable con `fake_cloud_firestore`) + `presentation/` (ViewModel `ChangeNotifier` registrado en el `MultiProvider` de `app.dart`). El push reutiliza la colección `notifications` + Cloud Function `sendImmediateNotification` ya desplegada.

**Tech Stack:** Flutter + Provider, Firebase (Firestore/FCM/Functions), Python (firebase-admin) para scripts, `fake_cloud_firestore` para tests, `shared_preferences` (nueva dep) para descartar anuncios.

**Spec:** `docs/superpowers/specs/2026-12-04-mejoras-clase-sabado-notifs-anuncios-pantalla-design.md`

**Reglas de oro:** producción protegida — Tareas 1, 2 y 6 tocan/leen prod: doble confirmación con el usuario antes de cualquier escritura en prod. `flutter analyze` y `flutter test` antes de cada commit de código Dart.

---

## Task 1: Clase sábado 15:00 — Muay Thai, Dante, cupo 20

**Files:**
- Create: `scripts/add_saturday_class_1500.py`

- [ ] **Step 1: Escribir el script (dry-run por defecto, `--execute` para aplicar)**

```python
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Agrega la clase del sábado 15:00 (Muay Thai, Dante, cupo 20) a class_schedules.

Uso:
  python scripts/add_saturday_class_1500.py [ruta_service_account.json]            # dry-run
  python scripts/add_saturday_class_1500.py [ruta_service_account.json] --execute  # aplica
"""
import sys
import io
import os
import firebase_admin
from firebase_admin import credentials, firestore

if sys.platform == 'win32':
    sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')

NEW_SCHEDULE = {
    'time': '15:00',
    'instructor': 'Dante',
    'type': 'Muay Thai',
    'capacity': 20,
    'daysOfWeek': [6],
    'active': True,
    'displayOrder': 13,
    'updatedAt': None,
}

def main():
    args = [a for a in sys.argv[1:] if a != '--execute']
    execute = '--execute' in sys.argv

    service_account_path = (
        args[0] if args
        else os.environ.get('FIREBASE_SERVICE_ACCOUNT', 'scripts/firebase-service-account.json')
    )
    if not os.path.exists(service_account_path):
        print(f'ERROR: no existe {service_account_path}')
        sys.exit(1)

    cred = credentials.Certificate(service_account_path)
    firebase_admin.initialize_app(cred)
    db = firestore.client()
    project_id = firebase_admin.get_app().project_id
    print(f'Proyecto: {project_id}\n')

    # Evitar duplicados: ¿ya existe una clase sábado 15:00?
    existing = (
        db.collection('class_schedules')
        .where('time', '==', '15:00')
        .where('daysOfWeek', 'array_contains', 6)
        .get()
    )
    if existing:
        print('YA EXISTE una clase el sábado a las 15:00. No se hace nada:')
        for doc in existing:
            print(f'  - {doc.id}: {doc.to_dict()}')
        sys.exit(0)

    print('Se creará este horario en class_schedules:')
    for k, v in NEW_SCHEDULE.items():
        print(f'  {k}: {v}')

    if not execute:
        print('\nDRY-RUN: no se escribió nada. Ejecuta con --execute para aplicar.')
        return

    data = dict(NEW_SCHEDULE)
    data['createdAt'] = firestore.SERVER_TIMESTAMP
    ref = db.collection('class_schedules').add(data)
    print(f'\nOK Horario creado: {ref[1].id}')

if __name__ == '__main__':
    main()
```

- [ ] **Step 2: Dry-run contra producción (solo lectura)**

Run: `python scripts/add_saturday_class_1500.py`
Expected: muestra el documento a crear y termina con `DRY-RUN: no se escribió nada`, o avisa si ya existe.

- [ ] **Step 3: ⚠️ DOBLE CONFIRMACIÓN con el usuario y ejecutar**

Preguntar explícitamente: "¿Confirmas crear la clase sábado 15:00 (Dante, Muay Thai, cupo 20) en PRODUCCIÓN?" Solo con SÍ explícito:

Run: `python scripts/add_saturday_class_1500.py --execute`
Expected: `OK Horario creado: <id>`

- [ ] **Step 4: Verificar**

En la app (o Firebase Console → `class_schedules`): la clase aparece el sábado a las 15:00 en el calendario de agendar.

- [ ] **Step 5: Commit**

```bash
git add scripts/add_saturday_class_1500.py
git commit -m "feat(schedules): script para agregar clase sábado 15:00 con Dante"
```

---

## Task 2: Diagnóstico — push a admins no llegan

**Contexto para el ejecutor:** la app YA notifica a admins en registro (`lib/features/auth/presentation/viewmodels/auth_viewmodel.dart:243`), reserva (`lib/features/bookings/services/booking_service.dart:186`) y pago (`lib/features/payments/services/payment_service.dart:229`). El flujo es: app crea doc en `notifications` (`sent: false`) → Cloud Function `sendImmediateNotification` (trigger onCreate) lo envía por FCM. **Clave:** `sendNotificationToAdmins` y `sendNotificationToClassAdmins` (en `lib/core/services/notification_service.dart:263,302`) SALTAN a los admins cuyo doc en `users` no tiene `fcmToken` — no se crea nada y no queda rastro.

**Files:**
- Create: `scripts/check_admin_push.py`

- [ ] **Step 1: Escribir script de diagnóstico (solo lectura)**

```python
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Diagnóstico de push a admins (SOLO LECTURA).
Lista admins con/sin fcmToken y las últimas notificaciones con su estado.

Uso: python scripts/check_admin_push.py [ruta_service_account.json]
"""
import sys
import io
import os
import firebase_admin
from firebase_admin import credentials, firestore

if sys.platform == 'win32':
    sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')

def main():
    service_account_path = (
        sys.argv[1] if len(sys.argv) > 1
        else os.environ.get('FIREBASE_SERVICE_ACCOUNT', 'scripts/firebase-service-account.json')
    )
    cred = credentials.Certificate(service_account_path)
    firebase_admin.initialize_app(cred)
    db = firestore.client()
    print(f'Proyecto: {firebase_admin.get_app().project_id}\n')

    print('=== ADMINS Y SUS TOKENS FCM ===')
    admins = db.collection('users').where('role', '==', 'admin').get()
    for doc in admins:
        d = doc.to_dict()
        token = d.get('fcmToken')
        estado = f'OK token ...{token[-12:]}' if token else 'SIN TOKEN  <-- no recibirá push'
        print(f"  {d.get('email', doc.id)}: {estado}")

    print('\n=== ÚLTIMAS 20 NOTIFICACIONES (colección notifications) ===')
    notifs = (
        db.collection('notifications')
        .order_by('createdAt', direction=firestore.Query.DESCENDING)
        .limit(20)
        .get()
    )
    if not notifs:
        print('  (vacía) — la app no está creando docs, o la Function los borra tras enviar')
    for doc in notifs:
        d = doc.to_dict()
        print(f"  [{d.get('createdAt')}] sent={d.get('sent')} -> {d.get('title')} (user {d.get('userId')})")

if __name__ == '__main__':
    main()
```

- [ ] **Step 2: Ejecutar contra producción (lectura, no requiere confirmación)**

Run: `python scripts/check_admin_push.py`

- [ ] **Step 3: Interpretar el resultado y aplicar el fix que corresponda**

| Hallazgo | Causa | Fix |
|---|---|---|
| Admin SIN TOKEN | El admin nunca guardó token (login antiguo, permisos denegados, o el guardado de token no corre para admins) | Revisar dónde se guarda `fcmToken` en el login (`auth_viewmodel.dart`) y confirmar que corre también para admins; pedir al admin cerrar sesión y volver a entrar aceptando permisos; re-ejecutar el script para confirmar que aparece token |
| Docs con `sent=false` acumulados | La Cloud Function no corre o falla | `firebase functions:log --only sendImmediateNotification` y revisar errores (función no desplegada, token inválido `messaging/registration-token-not-registered`, payload) |
| No se crean docs al registrar/reservar | El flujo en la app falla silenciosamente (los `catch` solo hacen `debugPrint`) | Reproducir en QA con logs y corregir el punto de fallo |

- [ ] **Step 4: Prueba end-to-end en QA**

Con `APP_ENV=qa`: login como admin en un dispositivo real (aceptar permisos) → registrar un alumno de prueba → debe llegar push "nuevo registro" al admin. Repetir con una reserva.

- [ ] **Step 5: Prueba en producción y commit de lo que haya cambiado**

Verificar con el usuario que ahora SÍ recibe push en su teléfono. Commitear cualquier fix de código con mensaje `fix(notifications): ...` + el script:

```bash
git add scripts/check_admin_push.py
git commit -m "chore(scripts): diagnóstico de push a admins"
```

---

## Task 3: Pantalla completa (franja negra superior en iPhone)

**Contexto para el ejecutor:** en `img-mejora.jpeg` (iPhone) hay una franja negra entre la barra de estado y el contenido. OJO: `login_page.dart:217-233` ya pinta el degradado a pantalla completa ANTES del `SafeArea`, y `ios/Runner/Info.plist` ya tiene `UILaunchStoryboardName` — así que no es lo obvio. Es una investigación.

**Files:**
- Posibles: `lib/main.dart`, `ios/Runner/Info.plist`, `ios/Runner/Base.lproj/LaunchScreen.storyboard`, `android/app/src/main/res/values/styles.xml`

- [ ] **Step 1: Reproducir**

Correr en iPhone real o simulador con notch (`flutter run`) y confirmar la franja. Preguntar al usuario modelo de iPhone y si tiene "Zoom de pantalla" activado (Ajustes → Pantalla → Zoom) — el zoom del sistema produce exactamente ese letterboxing y NO es un bug de la app.

- [ ] **Step 2: Diagnosticar con evidencia**

En el `build` del login, log temporal: `debugPrint('padding: ${MediaQuery.of(context).padding}, size: ${MediaQuery.of(context).size}');`
- Si `size` es menor a la resolución lógica del dispositivo → la app corre letterboxed (problema de configuración iOS: revisar que `LaunchScreen.storyboard` esté bien referenciado en el target de Xcode y que no haya `UIRequiresFullScreen`/launch images legacy).
- Si `size` es correcto y `padding.top > 0` pero igual se ve franja → el fondo no se dibuja tras la barra de estado en ESA pantalla; revisar el widget padre real con Flutter Inspector.

- [ ] **Step 3: Aplicar el fix según diagnóstico**

Si es config iOS: corregir en Xcode/Info.plist. Si es transversal Flutter, en `lib/main.dart` antes de `runApp`:

```dart
import 'package:flutter/services.dart';

// dentro de main(), tras WidgetsFlutterBinding.ensureInitialized():
SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
SystemChrome.setSystemUIOverlayStyle(
  const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
  ),
);
```

Quitar el log temporal del Step 2.

- [ ] **Step 4: Verificar en ambas plataformas**

Captura en iPhone (sin franja, degradado hasta el borde) y en Android (sin franja en status bar ni nav bar; contenido no tapado). Verificar login + dashboard alumno + dashboard admin.

- [ ] **Step 5: `flutter analyze` + commit**

```bash
flutter analyze
git add -A lib ios android
git commit -m "fix(ui): fondo a pantalla completa tras la barra de estado"
```

---

## Task 4: Modelo `Announcement`

**Files:**
- Create: `lib/features/announcements/models/announcement.dart`
- Test: `test/features/announcements/models/announcement_test.dart`

- [ ] **Step 1: Escribir el test que falla**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ayutthaya_camp/features/announcements/models/announcement.dart';

void main() {
  group('Announcement', () {
    test('toMap/fromMap round-trip conserva los campos', () {
      final a = Announcement(
        title: 'Sin clases el sábado',
        message: 'Por pesajes no habrá clases este sábado.',
        type: 'suspension',
        active: true,
        createdBy: 'uid123',
        authorName: 'Exequiel',
      );

      final map = a.toMap();
      expect(map['title'], 'Sin clases el sábado');
      expect(map['type'], 'suspension');
      expect(map['active'], true);
      expect(map['createdAt'], isA<FieldValue>());

      final restored = Announcement.fromMap('doc1', {
        ...map,
        'createdAt': Timestamp.fromDate(DateTime(2026, 12, 4)),
      });
      expect(restored.id, 'doc1');
      expect(restored.title, a.title);
      expect(restored.message, a.message);
      expect(restored.type, a.type);
      expect(restored.active, true);
      expect(restored.createdAt, DateTime(2026, 12, 4));
      expect(restored.createdBy, 'uid123');
      expect(restored.authorName, 'Exequiel');
    });

    test('fromMap tolera campos faltantes', () {
      final a = Announcement.fromMap('x', {'title': 'Hola'});
      expect(a.title, 'Hola');
      expect(a.message, '');
      expect(a.type, 'general');
      expect(a.active, true);
      expect(a.createdAt, isNull);
    });
  });
}
```

- [ ] **Step 2: Verificar que falla**

Run: `flutter test test/features/announcements/models/announcement_test.dart`
Expected: FAIL (el archivo del modelo no existe).

- [ ] **Step 3: Implementar el modelo**

```dart
import 'package:cloud_firestore/cloud_firestore.dart';

/// Tipos válidos: 'general' (📢), 'suspension' (🚫), 'producto' (🛍️)
class Announcement {
  final String? id;
  final String title;
  final String message;
  final String type;
  final bool active;
  final DateTime? createdAt;
  final String createdBy;
  final String authorName;

  const Announcement({
    this.id,
    required this.title,
    required this.message,
    this.type = 'general',
    this.active = true,
    this.createdAt,
    required this.createdBy,
    required this.authorName,
  });

  Map<String, dynamic> toMap() => {
        'title': title,
        'message': message,
        'type': type,
        'active': active,
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': createdBy,
        'authorName': authorName,
      };

  factory Announcement.fromMap(String id, Map<String, dynamic> map) {
    return Announcement(
      id: id,
      title: map['title'] ?? '',
      message: map['message'] ?? '',
      type: map['type'] ?? 'general',
      active: map['active'] ?? true,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      createdBy: map['createdBy'] ?? '',
      authorName: map['authorName'] ?? '',
    );
  }
}
```

- [ ] **Step 4: Verificar que pasa**

Run: `flutter test test/features/announcements/models/announcement_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add lib/features/announcements test/features/announcements
git commit -m "feat(announcements): modelo Announcement"
```

---

## Task 5: `AnnouncementService` (publicar + fan-out push + streams + desactivar)

**Files:**
- Create: `lib/features/announcements/services/announcement_service.dart`
- Test: `test/features/announcements/services/announcement_service_test.dart`

**Decisión de diseño:** los streams ordenan por `createdAt` y filtran `active` EN EL CLIENTE para no requerir índice compuesto en Firestore (colección pequeña).

- [ ] **Step 1: Escribir los tests que fallan**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:ayutthaya_camp/features/announcements/models/announcement.dart';
import 'package:ayutthaya_camp/features/announcements/services/announcement_service.dart';

void main() {
  group('AnnouncementService', () {
    late FakeFirebaseFirestore fake;
    late AnnouncementService service;

    Announcement anuncio() => const Announcement(
          title: 'Venta de guantes',
          message: 'Guantes nuevos disponibles en recepción.',
          type: 'producto',
          createdBy: 'admin1',
          authorName: 'Exequiel',
        );

    setUp(() async {
      fake = FakeFirebaseFirestore();
      // 2 alumnos con token, 1 sin token, 1 admin (no debe recibir)
      await fake.collection('users').doc('s1').set(
          {'role': 'student', 'fcmToken': 'tok1', 'email': 's1@t.com'});
      await fake.collection('users').doc('s2').set(
          {'role': 'student', 'fcmToken': 'tok2', 'email': 's2@t.com'});
      await fake.collection('users').doc('s3').set(
          {'role': 'student', 'email': 's3@t.com'}); // sin token
      await fake.collection('users').doc('a1').set(
          {'role': 'admin', 'fcmToken': 'tokAdmin', 'email': 'a@t.com'});
      service = AnnouncementService(firestore: fake);
    });

    test('publish crea el anuncio y una notificación por alumno con token',
        () async {
      final id = await service.publish(anuncio());

      final saved = await fake.collection('announcements').doc(id).get();
      expect(saved.exists, true);
      expect(saved.data()!['title'], 'Venta de guantes');
      expect(saved.data()!['active'], true);

      final notifs = await fake.collection('notifications').get();
      expect(notifs.docs.length, 2); // s1 y s2; ni s3 (sin token) ni admin
      final userIds = notifs.docs.map((d) => d.data()['userId']).toSet();
      expect(userIds, {'s1', 's2'});
      expect(notifs.docs.first.data()['sent'], false);
    });

    test('deactivate apaga el anuncio y streamActive lo excluye', () async {
      final id = await service.publish(anuncio());
      await service.deactivate(id);

      final active = await service.streamActive().first;
      expect(active, isEmpty);

      final all = await service.streamAll().first;
      expect(all.length, 1);
      expect(all.first.active, false);
    });
  });
}
```

- [ ] **Step 2: Verificar que fallan**

Run: `flutter test test/features/announcements/services/announcement_service_test.dart`
Expected: FAIL (servicio no existe).

- [ ] **Step 3: Implementar el servicio**

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/announcement.dart';

/// Publica anuncios y genera las push a todos los alumnos reutilizando la
/// colección `notifications` (enviada por la Cloud Function existente).
class AnnouncementService {
  final FirebaseFirestore _firestore;

  AnnouncementService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  static const _typeEmoji = {
    'general': '📢',
    'suspension': '🚫',
    'producto': '🛍️',
  };

  /// Crea el anuncio y una notificación push por cada alumno con token.
  /// Devuelve el id del anuncio creado.
  Future<String> publish(Announcement announcement) async {
    final doc =
        await _firestore.collection('announcements').add(announcement.toMap());

    try {
      final students = await _firestore
          .collection('users')
          .where('role', isEqualTo: 'student')
          .get();

      final emoji = _typeEmoji[announcement.type] ?? '📢';
      for (final student in students.docs) {
        final fcmToken = student.data()['fcmToken'];
        if (fcmToken == null) continue;

        await _firestore.collection('notifications').add({
          'userId': student.id,
          'fcmToken': fcmToken,
          'title': '$emoji ${announcement.title}',
          'body': announcement.message,
          'data': {'type': 'announcement', 'announcementId': doc.id},
          'createdAt': FieldValue.serverTimestamp(),
          'sent': false,
        });
      }
    } catch (e) {
      // El anuncio ya quedó publicado en la app; solo falló el push.
      debugPrint('❌ Error generando push del anuncio: $e');
    }

    return doc.id;
  }

  /// Anuncios activos, más recientes primero (filtra en cliente para no
  /// requerir índice compuesto).
  Stream<List<Announcement>> streamActive({int limit = 20}) {
    return _firestore
        .collection('announcements')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => Announcement.fromMap(d.id, d.data()))
            .where((a) => a.active)
            .toList());
  }

  /// Historial completo (para el admin).
  Stream<List<Announcement>> streamAll({int limit = 50}) {
    return _firestore
        .collection('announcements')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => Announcement.fromMap(d.id, d.data()))
            .toList());
  }

  Future<void> deactivate(String id) {
    return _firestore
        .collection('announcements')
        .doc(id)
        .update({'active': false});
  }
}
```

- [ ] **Step 4: Verificar que pasan**

Run: `flutter test test/features/announcements/services/announcement_service_test.dart`
Expected: PASS (2 tests)

- [ ] **Step 5: Commit**

```bash
git add lib/features/announcements test/features/announcements
git commit -m "feat(announcements): AnnouncementService con fan-out de push a alumnos"
```

---

## Task 6: Reglas de Firestore para `announcements`

**Files:**
- Modify: `firestore.rules` (insertar antes del bloque final `match /{document=**}`, línea ~157)

- [ ] **Step 1: Agregar el bloque de reglas**

Insertar antes de `// Cualquier otra colección: denegar por defecto`:

```
    // ============================================
    // ANNOUNCEMENTS - Anuncios de admins a alumnos
    // Lectura autenticada; crear/desactivar solo admin.
    // ============================================
    match /announcements/{announcementId} {
      allow read: if request.auth != null;
      allow create, update: if request.auth != null &&
        get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role == 'admin';
      allow delete: if false;
    }
```

- [ ] **Step 2: Desplegar a QA primero**

Run: `firebase deploy --only firestore:rules --project ayutthaya-camp-qa`
Expected: `Deploy complete!`

- [ ] **Step 3: ⚠️ DOBLE CONFIRMACIÓN y desplegar a producción**

Preguntar: "¿Confirmas desplegar las reglas de Firestore a PRODUCCIÓN?" Solo con SÍ:

Run: `firebase deploy --only firestore:rules` (proyecto prod por defecto; verificar con `firebase use` antes)
Expected: `Deploy complete!`

- [ ] **Step 4: Commit**

```bash
git add firestore.rules
git commit -m "feat(announcements): reglas Firestore para colección announcements"
```

---

## Task 7: `AnnouncementViewModel` + registro en providers

**Files:**
- Create: `lib/features/announcements/presentation/viewmodels/announcement_viewmodel.dart`
- Modify: `lib/app/app.dart` (imports línea ~19, providers línea ~63-66)
- Test: `test/features/announcements/viewmodels/announcement_viewmodel_test.dart`

- [ ] **Step 1: Escribir el test que falla**

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:ayutthaya_camp/features/announcements/services/announcement_service.dart';
import 'package:ayutthaya_camp/features/announcements/presentation/viewmodels/announcement_viewmodel.dart';

void main() {
  group('AnnouncementViewModel', () {
    late FakeFirebaseFirestore fake;
    late AnnouncementViewModel vm;

    setUp(() {
      fake = FakeFirebaseFirestore();
      vm = AnnouncementViewModel(
        service: AnnouncementService(firestore: fake),
      );
    });

    test('publish válido crea el anuncio y limpia el estado', () async {
      final ok = await vm.publish(
        title: 'Aviso',
        message: 'Mensaje de prueba',
        type: 'general',
        createdBy: 'admin1',
        authorName: 'Exequiel',
      );
      expect(ok, true);
      expect(vm.isPublishing, false);
      expect(vm.error, isNull);
      final docs = await fake.collection('announcements').get();
      expect(docs.docs.length, 1);
    });

    test('publish con título vacío falla con error y no escribe', () async {
      final ok = await vm.publish(
        title: '   ',
        message: 'Mensaje',
        type: 'general',
        createdBy: 'admin1',
        authorName: 'Exequiel',
      );
      expect(ok, false);
      expect(vm.error, isNotNull);
      final docs = await fake.collection('announcements').get();
      expect(docs.docs, isEmpty);
    });
  });
}
```

- [ ] **Step 2: Verificar que falla**

Run: `flutter test test/features/announcements/viewmodels/announcement_viewmodel_test.dart`
Expected: FAIL

- [ ] **Step 3: Implementar el ViewModel**

```dart
import 'package:flutter/foundation.dart';

import '../../models/announcement.dart';
import '../../services/announcement_service.dart';

class AnnouncementViewModel extends ChangeNotifier {
  final AnnouncementService _service;

  AnnouncementViewModel({AnnouncementService? service})
      : _service = service ?? AnnouncementService();

  bool isPublishing = false;
  String? error;

  Stream<List<Announcement>> get activeAnnouncements =>
      _service.streamActive();

  Stream<List<Announcement>> get allAnnouncements => _service.streamAll();

  Future<bool> publish({
    required String title,
    required String message,
    required String type,
    required String createdBy,
    required String authorName,
  }) async {
    final t = title.trim();
    final m = message.trim();
    if (t.isEmpty || m.isEmpty) {
      error = 'El título y el mensaje son obligatorios';
      notifyListeners();
      return false;
    }

    isPublishing = true;
    error = null;
    notifyListeners();

    try {
      await _service.publish(Announcement(
        title: t,
        message: m,
        type: type,
        createdBy: createdBy,
        authorName: authorName,
      ));
      return true;
    } catch (e) {
      error = 'No se pudo publicar el anuncio: $e';
      return false;
    } finally {
      isPublishing = false;
      notifyListeners();
    }
  }

  Future<void> deactivate(String id) => _service.deactivate(id);
}
```

- [ ] **Step 4: Verificar que pasa**

Run: `flutter test test/features/announcements/viewmodels/announcement_viewmodel_test.dart`
Expected: PASS (2 tests)

- [ ] **Step 5: Registrar en `lib/app/app.dart`**

Import (junto a los demás, línea ~19):

```dart
import '../features/announcements/presentation/viewmodels/announcement_viewmodel.dart';
```

Provider (después del `BookingViewModel`, línea ~66):

```dart
        // Announcement ViewModel (Firebase directo)
        ChangeNotifierProvider<AnnouncementViewModel>(
          create: (_) => AnnouncementViewModel(),
        ),
```

- [ ] **Step 6: `flutter analyze` + commit**

```bash
flutter analyze
git add lib/features/announcements lib/app/app.dart test/features/announcements
git commit -m "feat(announcements): AnnouncementViewModel registrado en providers"
```

---

## Task 8: Página admin de anuncios + acceso desde el perfil admin

**Files:**
- Create: `lib/features/announcements/presentation/pages/admin_announcements_page.dart`
- Modify: `lib/features/admin/presentation/pages/admin_perfil_page.dart` (import línea ~5, botón tras "Crear administrador" línea ~100)

- [ ] **Step 1: Crear la página admin**

```dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:ayutthaya_camp/features/auth/presentation/viewmodels/auth_viewmodel.dart';
import '../../models/announcement.dart';
import '../viewmodels/announcement_viewmodel.dart';

class AdminAnnouncementsPage extends StatefulWidget {
  const AdminAnnouncementsPage({super.key});

  @override
  State<AdminAnnouncementsPage> createState() => _AdminAnnouncementsPageState();
}

class _AdminAnnouncementsPageState extends State<AdminAnnouncementsPage> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _message = TextEditingController();
  String _type = 'general';

  static const _types = [
    ('general', '📢 Aviso'),
    ('suspension', '🚫 Suspensión'),
    ('producto', '🛍️ Venta'),
  ];

  @override
  void dispose() {
    _title.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _publish() async {
    if (!_formKey.currentState!.validate()) return;
    final vm = context.read<AnnouncementViewModel>();
    final user = context.read<AuthViewModel>().currentUser;

    final ok = await vm.publish(
      title: _title.text,
      message: _message.text,
      type: _type,
      createdBy: user?.uid ?? '',
      authorName: user?.displayName ?? user?.email ?? 'Admin',
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(ok
            ? 'Anuncio publicado y enviado a los alumnos'
            : vm.error ?? 'Error al publicar'),
        backgroundColor:
            ok ? const Color(0xFF10B981) : const Color(0xFFEF4444),
      ),
    );
    if (ok) {
      _title.clear();
      _message.clear();
      setState(() => _type = 'general');
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AnnouncementViewModel>();

    return Scaffold(
      backgroundColor: const Color(0xFF0F0F0F),
      appBar: AppBar(
        title: const Text('Anuncios'),
        backgroundColor: const Color(0xFF1A1A1A),
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Nuevo anuncio',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final (value, label) in _types)
                          ChoiceChip(
                            label: Text(label),
                            selected: _type == value,
                            selectedColor:
                                const Color(0xFFFF6A00).withValues(alpha: 0.3),
                            labelStyle: const TextStyle(color: Colors.white),
                            backgroundColor: const Color(0xFF1A1A1A),
                            onSelected: (_) => setState(() => _type = value),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _title,
                      maxLength: 60,
                      style: const TextStyle(color: Colors.white),
                      decoration: _inputDecoration('Título'),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Ingresa un título'
                          : null,
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _message,
                      maxLines: 4,
                      maxLength: 300,
                      style: const TextStyle(color: Colors.white),
                      decoration: _inputDecoration('Mensaje'),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Ingresa el mensaje'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: vm.isPublishing ? null : _publish,
                      icon: vm.isPublishing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.campaign),
                      label: const Text('Publicar y notificar a los alumnos'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6A00),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Historial',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              StreamBuilder<List<Announcement>>(
                stream: vm.allAnnouncements,
                builder: (context, snap) {
                  if (!snap.hasData) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      ),
                    );
                  }
                  final items = snap.data!;
                  if (items.isEmpty) {
                    return const Text(
                      'Aún no hay anuncios.',
                      style: TextStyle(color: Colors.white54),
                    );
                  }
                  return Column(
                    children: [
                      for (final a in items)
                        Card(
                          color: const Color(0xFF1A1A1A),
                          child: ListTile(
                            title: Text(
                              a.title,
                              style: TextStyle(
                                color:
                                    a.active ? Colors.white : Colors.white38,
                              ),
                            ),
                            subtitle: Text(
                              '${a.message}\n${a.authorName}'
                              '${a.createdAt != null ? ' · ${a.createdAt!.day}/${a.createdAt!.month}/${a.createdAt!.year}' : ''}',
                              style: const TextStyle(color: Colors.white54),
                            ),
                            isThreeLine: true,
                            trailing: a.active
                                ? IconButton(
                                    tooltip: 'Desactivar',
                                    icon: const Icon(Icons.visibility_off,
                                        color: Color(0xFFFF6A00)),
                                    onPressed: () =>
                                        vm.deactivate(a.id!),
                                  )
                                : const Text(
                                    'Inactivo',
                                    style:
                                        TextStyle(color: Colors.white38),
                                  ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label) => InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: Colors.white70),
        counterStyle: const TextStyle(color: Colors.white38),
        filled: true,
        fillColor: const Color(0xFF1A1A1A),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );
}
```

- [ ] **Step 2: Agregar acceso en `admin_perfil_page.dart`**

Import (tras línea 5):

```dart
import 'package:ayutthaya_camp/features/announcements/presentation/pages/admin_announcements_page.dart';
```

Después del `SizedBox` del botón "Crear administrador" (línea ~101), agregar:

```dart
              const SizedBox(height: 12),

              // Gestión: anuncios a los alumnos
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const AdminAnnouncementsPage(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.campaign_outlined),
                  label: const Text('Anuncios a alumnos'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFFF6A00),
                    side: const BorderSide(color: Color(0xFFFF6A00)),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
```

- [ ] **Step 3: Verificación manual**

Run: `flutter run` (QA) → login admin → Perfil → "Anuncios a alumnos" → publicar un anuncio de prueba → aparece en el historial; desactivarlo funciona.

- [ ] **Step 4: `flutter analyze` + commit**

```bash
flutter analyze
git add lib/features/announcements lib/features/admin
git commit -m "feat(announcements): página admin de anuncios con historial"
```

---

## Task 9: Banner de anuncios en el inicio del alumno (descartable)

**Files:**
- Modify: `pubspec.yaml` (agregar `shared_preferences`)
- Create: `lib/features/announcements/presentation/widgets/announcements_banner.dart`
- Modify: `lib/features/dashboard/presentation/pages/dashboard_page.dart` (import + primer hijo del `Column` en línea ~243)

- [ ] **Step 1: Agregar dependencia**

Run: `flutter pub add shared_preferences`
Expected: se agrega a `pubspec.yaml` sin conflictos.

- [ ] **Step 2: Crear el widget del banner**

```dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/announcement.dart';
import '../viewmodels/announcement_viewmodel.dart';

/// Banner de anuncios activos en el inicio del alumno. Cada anuncio puede
/// descartarse; el descarte se guarda por dispositivo (SharedPreferences).
class AnnouncementsBanner extends StatefulWidget {
  const AnnouncementsBanner({super.key});

  @override
  State<AnnouncementsBanner> createState() => _AnnouncementsBannerState();
}

class _AnnouncementsBannerState extends State<AnnouncementsBanner> {
  static const _prefsKey = 'dismissed_announcement_ids';
  Set<String> _dismissed = {};
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadDismissed();
  }

  Future<void> _loadDismissed() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _dismissed = (prefs.getStringList(_prefsKey) ?? []).toSet();
      _loaded = true;
    });
  }

  Future<void> _dismiss(String id) async {
    setState(() => _dismissed.add(id));
    final prefs = await SharedPreferences.getInstance();
    // Mantener acotada la lista (los anuncios viejos dejan de mostrarse solos)
    await prefs.setStringList(_prefsKey, _dismissed.take(50).toList());
  }

  static const _typeStyle = {
    'general': (Icons.campaign, Color(0xFFFF6A00)),
    'suspension': (Icons.event_busy, Color(0xFFEF4444)),
    'producto': (Icons.local_offer, Color(0xFF10B981)),
  };

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const SizedBox.shrink();

    final vm = context.read<AnnouncementViewModel>();
    return StreamBuilder<List<Announcement>>(
      stream: vm.activeAnnouncements,
      builder: (context, snap) {
        final visibles = (snap.data ?? [])
            .where((a) => a.id != null && !_dismissed.contains(a.id))
            .toList();
        if (visibles.isEmpty) return const SizedBox.shrink();

        return Column(
          children: [
            for (final a in visibles) ...[
              _AnnouncementCard(
                announcement: a,
                style: _typeStyle[a.type] ?? _typeStyle['general']!,
                onDismiss: () => _dismiss(a.id!),
              ),
              const SizedBox(height: 12),
            ],
          ],
        );
      },
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  final Announcement announcement;
  final (IconData, Color) style;
  final VoidCallback onDismiss;

  const _AnnouncementCard({
    required this.announcement,
    required this.style,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final (icon, color) = style;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  announcement.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  announcement.message,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close, color: Colors.white54, size: 20),
            onPressed: onDismiss,
            tooltip: 'Descartar',
          ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 3: Insertar en el dashboard del alumno**

En `lib/features/dashboard/presentation/pages/dashboard_page.dart`, agregar import:

```dart
import 'package:ayutthaya_camp/features/announcements/presentation/widgets/announcements_banner.dart';
```

Y como PRIMER hijo del `Column` (justo después de `children: [` en la línea ~243, antes del comentario `// BANNER DE ACTIVACIÓN DE CUENTA`):

```dart
                        // ANUNCIOS DEL GIMNASIO
                        const AnnouncementsBanner(),
```

- [ ] **Step 4: Verificación manual**

`flutter run` (QA) con un alumno: el anuncio publicado en Task 8 aparece como banner → descartarlo lo oculta → publicar otro desde admin → el nuevo aparece (push incluida si Task 2 quedó resuelta).

- [ ] **Step 5: `flutter analyze` + commit**

```bash
flutter analyze
git add pubspec.yaml pubspec.lock lib/features/announcements lib/features/dashboard
git commit -m "feat(announcements): banner descartable de anuncios en inicio del alumno"
```

---

## Task 10: Verificación final

- [ ] **Step 1: Suite completa**

Run: `flutter analyze` → Expected: `No issues found!`
Run: `flutter test` → Expected: todos los tests PASS (incluidos los preexistentes).

- [ ] **Step 2: E2E en QA**

Admin publica anuncio tipo "suspensión" → alumno recibe push Y ve el banner rojo → admin lo desactiva → el banner desaparece del alumno (stream en vivo).

- [ ] **Step 3: Confirmar con el usuario**

Mostrar resultados (capturas si es posible) y confirmar que: la clase del sábado aparece, las push al admin llegan, la pantalla se ve completa y los anuncios funcionan.
