# Entrega 1: sexo del alumno y público de las clases — plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** La app sabe el sexo de cada alumno y el público de cada clase (todos / mujeres / niños), y solo deja agendar y hacer check-in donde corresponde.

**Architecture:** Una función pura `motivoBloqueo(perfil, publico)` en `lib/features/schedules/models/publico_clase.dart` decide quién agenda qué; la usan la lista de Agendar (tarjeta bloqueada con el motivo), `BookingService.createBooking` (rechaza) y el check-in por QR (filtra). El sexo se guarda en `users/{uid}.sex` ('female' | 'male'): obligatorio en el registro y, para cuentas existentes, en una pantalla bloqueante que aparece al entrar (misma mecánica que `ForcePasswordChangePage`). El público vive en `class_schedules/{id}.audience` ('all' | 'women' | 'kids'); se carga con un script porque la app no tiene editor de horarios.

**Tech Stack:** Flutter 3.41 / Dart 3, Provider, cloud_firestore, fake_cloud_firestore (tests), Python + firebase_admin (script).

**Spec:** `docs/superpowers/specs/2026-12-28-hijos-apoderado-y-publico-de-clases-design.md`

**Desvíos respecto a la spec, ya decididos:**
- La spec pone `puedeAgendar` en `lib/features/bookings/services/`; va en `lib/features/schedules/models/publico_clase.dart` porque el modelo `ClassSchedule` lo necesita y no debe importar desde bookings.
- La spec habla de un editor de Público en el panel admin. La app no tiene ningún editor de horarios (se cargan por script), así que el público también se carga por script (`scripts/set_schedule_audience.py`).

**Convenciones del repo que aplican:**
- Comentarios y textos en español. Los tests van en `test/<misma ruta>`, con `group` y nombres en español.
- `flutter test <archivo>` corre un archivo; `flutter analyze` debe quedar sin avisos antes de cada commit.
- Commits en español, formato `tipo(ámbito): resumen`, con la línea `Co-Authored-By: Claude Fable 5.1 <noreply@anthropic.com>` al final.
- Rama de trabajo: `feat/hijos-apoderado` (worktree en `~/.config/superpowers/worktrees/ayutthaya_camp/feat-hijos`).

---

### Task 1: Lógica pura del público (`publico_clase.dart`)

**Files:**
- Create: `lib/features/schedules/models/publico_clase.dart`
- Test: `test/features/schedules/models/publico_clase_test.dart`

- [ ] **Step 1: Escribir el test que falla**

```dart
// test/features/schedules/models/publico_clase_test.dart
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/schedules/models/publico_clase.dart';

void main() {
  group('PublicoClase.fromKey', () {
    test('lee las claves de Firestore y cae en todos si falta o es rara', () {
      expect(PublicoClase.fromKey('all'), PublicoClase.todos);
      expect(PublicoClase.fromKey('women'), PublicoClase.mujeres);
      expect(PublicoClase.fromKey('kids'), PublicoClase.ninos);
      expect(PublicoClase.fromKey(null), PublicoClase.todos);
      expect(PublicoClase.fromKey('otra'), PublicoClase.todos);
    });

    test('key es la inversa de fromKey', () {
      for (final p in PublicoClase.values) {
        expect(PublicoClase.fromKey(p.key), p);
      }
    });
  });

  group('SexoAlumno.fromKey', () {
    test('lee female/male y null para lo demás', () {
      expect(SexoAlumno.fromKey('female'), SexoAlumno.mujer);
      expect(SexoAlumno.fromKey('male'), SexoAlumno.hombre);
      expect(SexoAlumno.fromKey(null), isNull);
      expect(SexoAlumno.fromKey(''), isNull);
    });
  });

  group('motivoBloqueo', () {
    const hombre = PerfilAgendable(sexo: SexoAlumno.hombre);
    const mujer = PerfilAgendable(sexo: SexoAlumno.mujer);
    const sinSexo = PerfilAgendable();
    const nino = PerfilAgendable(sexo: SexoAlumno.hombre, esNino: true);

    test('tabla de la spec', () {
      // Adulto hombre
      expect(motivoBloqueo(hombre, PublicoClase.todos), isNull);
      expect(motivoBloqueo(hombre, PublicoClase.mujeres), 'Solo para mujeres');
      expect(motivoBloqueo(hombre, PublicoClase.ninos), 'Solo para niños');
      // Adulto mujer
      expect(motivoBloqueo(mujer, PublicoClase.todos), isNull);
      expect(motivoBloqueo(mujer, PublicoClase.mujeres), isNull);
      expect(motivoBloqueo(mujer, PublicoClase.ninos), 'Solo para niños');
      // Hijo
      expect(motivoBloqueo(nino, PublicoClase.todos), 'Solo adultos');
      expect(motivoBloqueo(nino, PublicoClase.mujeres), 'Solo adultos');
      expect(motivoBloqueo(nino, PublicoClase.ninos), isNull);
    });

    test('adulto sin sexo declarado: todos sí, mujeres no', () {
      expect(motivoBloqueo(sinSexo, PublicoClase.todos), isNull);
      expect(motivoBloqueo(sinSexo, PublicoClase.mujeres), 'Solo para mujeres');
    });

    test('puedeAgendar es motivoBloqueo == null', () {
      expect(puedeAgendar(mujer, PublicoClase.mujeres), isTrue);
      expect(puedeAgendar(hombre, PublicoClase.mujeres), isFalse);
    });
  });

  group('perfilDeUsuario', () {
    test('lee sex y accountType del documento', () {
      final p = perfilDeUsuario({'sex': 'female', 'accountType': 'dependent'});
      expect(p.sexo, SexoAlumno.mujer);
      expect(p.esNino, isTrue);
    });

    test('documento sin campos o nulo: adulto sin sexo', () {
      expect(perfilDeUsuario(null), const PerfilAgendable());
      expect(perfilDeUsuario({}), const PerfilAgendable());
    });
  });
}
```

- [ ] **Step 2: Correr el test y verificar que falla**

Run: `flutter test test/features/schedules/models/publico_clase_test.dart`
Expected: FAIL, "Target of URI doesn't exist: 'package:ayutthaya_camp/features/schedules/models/publico_clase.dart'".

- [ ] **Step 3: Implementar**

```dart
// lib/features/schedules/models/publico_clase.dart
/// Público de una clase y regla de quién puede agendarla.
///
/// Lógica pura (sin Flutter ni Firestore): la comparten la lista de Agendar,
/// el servicio de reservas y el check-in por QR.

/// A quién va dirigida una clase. En Firestore: `audience`.
enum PublicoClase {
  todos,
  mujeres,
  ninos;

  /// Clave guardada en `class_schedules.audience`.
  String get key => switch (this) {
    PublicoClase.todos => 'all',
    PublicoClase.mujeres => 'women',
    PublicoClase.ninos => 'kids',
  };

  /// Un valor ausente o desconocido cuenta como "todos" (horarios viejos).
  static PublicoClase fromKey(String? key) => switch (key) {
    'women' => PublicoClase.mujeres,
    'kids' => PublicoClase.ninos,
    _ => PublicoClase.todos,
  };
}

/// Sexo del alumno. En Firestore: `users.sex`.
enum SexoAlumno {
  mujer,
  hombre;

  String get key => this == SexoAlumno.mujer ? 'female' : 'male';

  String get etiqueta => this == SexoAlumno.mujer ? 'Mujer' : 'Hombre';

  static SexoAlumno? fromKey(String? key) => switch (key) {
    'female' => SexoAlumno.mujer,
    'male' => SexoAlumno.hombre,
    _ => null,
  };
}

/// Lo que hay que saber de un alumno para decidir si puede agendar.
class PerfilAgendable {
  final SexoAlumno? sexo;

  /// Perfil dependiente (hijo a cargo de un apoderado). En la entrega 1 nunca
  /// es true; la regla queda completa para la entrega 2.
  final bool esNino;

  const PerfilAgendable({this.sexo, this.esNino = false});

  @override
  bool operator ==(Object other) =>
      other is PerfilAgendable && other.sexo == sexo && other.esNino == esNino;

  @override
  int get hashCode => Object.hash(sexo, esNino);
}

/// Perfil a partir del documento `users/{id}` (o null si no existe).
PerfilAgendable perfilDeUsuario(Map<String, dynamic>? data) => PerfilAgendable(
  sexo: SexoAlumno.fromKey(data?['sex'] as String?),
  esNino: data?['accountType'] == 'dependent',
);

/// null si [perfil] puede agendar una clase de [publico]; si no, el motivo
/// tal como se muestra en la tarjeta ("Solo para mujeres").
String? motivoBloqueo(PerfilAgendable perfil, PublicoClase publico) {
  if (perfil.esNino) {
    return publico == PublicoClase.ninos ? null : 'Solo adultos';
  }
  return switch (publico) {
    PublicoClase.todos => null,
    PublicoClase.mujeres =>
      perfil.sexo == SexoAlumno.mujer ? null : 'Solo para mujeres',
    PublicoClase.ninos => 'Solo para niños',
  };
}

bool puedeAgendar(PerfilAgendable perfil, PublicoClase publico) =>
    motivoBloqueo(perfil, publico) == null;
```

- [ ] **Step 4: Correr el test y verificar que pasa**

Run: `flutter test test/features/schedules/models/publico_clase_test.dart`
Expected: `All tests passed!`

- [ ] **Step 5: Commit**

```bash
git add lib/features/schedules/models/publico_clase.dart test/features/schedules/models/publico_clase_test.dart
git commit -m "feat(horarios): regla pura de quién puede agendar según el público de la clase"
```

---

### Task 2: `audience` en el modelo `ClassSchedule`

**Files:**
- Modify: `lib/features/schedules/models/class_schedule.dart`
- Test: `test/features/schedules/models/class_schedule_test.dart`

- [ ] **Step 1: Escribir el test que falla**

```dart
// test/features/schedules/models/class_schedule_test.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/schedules/models/class_schedule.dart';
import 'package:ayutthaya_camp/features/schedules/models/publico_clase.dart';

void main() {
  Future<DocumentSnapshot> doc(Map<String, dynamic> data) async {
    final db = FakeFirebaseFirestore();
    await db.collection('class_schedules').doc('h1').set({
      'time': '15:00',
      'instructor': 'Dante',
      'type': 'Muay Ying',
      'capacity': 20,
      'daysOfWeek': [6],
      'active': true,
      'displayOrder': 13,
      'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
      ...data,
    });
    return db.collection('class_schedules').doc('h1').get();
  }

  group('ClassSchedule.publico', () {
    test('lee audience de Firestore', () async {
      final s = ClassSchedule.fromFirestore(await doc({'audience': 'women'}));
      expect(s.publico, PublicoClase.mujeres);
    });

    test('sin audience es para todos (horarios existentes)', () async {
      final s = ClassSchedule.fromFirestore(await doc({}));
      expect(s.publico, PublicoClase.todos);
    });

    test('toMap escribe audience con la clave de Firestore', () {
      final s = ClassSchedule(
        time: '09:00',
        instructor: 'Francisco Poveda',
        type: 'Muay Thai Kids · Intermedio',
        daysOfWeek: const [6],
        publico: PublicoClase.ninos,
        createdAt: DateTime(2026, 1, 1),
      );
      expect(s.toMap()['audience'], 'kids');
    });

    test('por defecto el constructor es para todos', () {
      final s = ClassSchedule(
        time: '07:00',
        instructor: 'Francisco Poveda',
        type: 'Muay Thai',
        daysOfWeek: const [1],
        createdAt: DateTime(2026, 1, 1),
      );
      expect(s.publico, PublicoClase.todos);
      expect(s.toMap()['audience'], 'all');
    });
  });
}
```

- [ ] **Step 2: Correr el test y verificar que falla**

Run: `flutter test test/features/schedules/models/class_schedule_test.dart`
Expected: FAIL, "The getter 'publico' isn't defined" / "No named parameter with the name 'publico'".

- [ ] **Step 3: Agregar el campo al modelo**

En `lib/features/schedules/models/class_schedule.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';

import 'publico_clase.dart';

class ClassSchedule {
  final String? id;
  final String time; // "07:00", "08:00", etc.
  final String instructor; // "Francisco Poveda"
  final String type; // "Muay Thai", "Boxing", etc.
  final int capacity; // Capacidad máxima (ej: 15)
  final List<int> daysOfWeek; // [1,2,3,4,5,6,7] = Lun-Dom, 1=Lunes, 7=Domingo
  final bool active; // Si la clase está activa
  final int displayOrder; // Orden de visualización

  /// A quién va dirigida (todos, mujeres, niños). Firestore: `audience`.
  final PublicoClase publico;
  final DateTime createdAt;
  final DateTime? updatedAt;

  ClassSchedule({
    this.id,
    required this.time,
    required this.instructor,
    required this.type,
    this.capacity = 30,
    required this.daysOfWeek,
    this.active = true,
    this.displayOrder = 0,
    this.publico = PublicoClase.todos,
    required this.createdAt,
    this.updatedAt,
  });
```

En `toMap()`, después de `'displayOrder': displayOrder,` agregar:

```dart
      'audience': publico.key,
```

En `fromFirestore`, después de `displayOrder: data['displayOrder'] ?? 0,` agregar:

```dart
      publico: PublicoClase.fromKey(data['audience'] as String?),
```

- [ ] **Step 4: Correr el test y verificar que pasa**

Run: `flutter test test/features/schedules/models/class_schedule_test.dart`
Expected: `All tests passed!`

- [ ] **Step 5: Commit**

```bash
git add lib/features/schedules/models/class_schedule.dart test/features/schedules/models/class_schedule_test.dart
git commit -m "feat(horarios): campo audience (público) en ClassSchedule"
```

---

### Task 3: Script para cargar `audience` en los horarios

**Files:**
- Create: `scripts/set_schedule_audience.py`

- [ ] **Step 1: Escribir el script (dry-run por defecto, igual que `add_saturday_class_1500.py`)**

```python
#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Carga el público (audience) de cada horario en class_schedules:
  - 'kids'  si el nombre empieza con "Muay Thai Kids"
  - 'women' si el nombre es "Muay Ying"
  - 'all'   para el resto (solo si aún no tiene audience)

Uso:
  python scripts/set_schedule_audience.py [ruta_service_account.json]            # dry-run
  python scripts/set_schedule_audience.py [ruta_service_account.json] --execute  # aplica
"""
import io
import os
import sys

import firebase_admin
from firebase_admin import credentials, firestore

if sys.platform == 'win32':
    sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding='utf-8')


def audience_para(tipo: str) -> str:
    t = (tipo or '').strip().lower()
    if t.startswith('muay thai kids'):
        return 'kids'
    if t == 'muay ying':
        return 'women'
    return 'all'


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

    firebase_admin.initialize_app(credentials.Certificate(service_account_path))
    print(f'Proyecto: {firebase_admin.get_app().project_id}\n')
    db = firestore.client()

    cambios = []
    for doc in db.collection('class_schedules').stream():
        data = doc.to_dict()
        actual = data.get('audience')
        nuevo = audience_para(data.get('type', ''))
        if actual == nuevo:
            continue
        # No pisar un valor ya cargado a mano con 'all'.
        if actual is not None and nuevo == 'all':
            continue
        cambios.append((doc.reference, data.get('time'), data.get('type'), actual, nuevo))

    if not cambios:
        print('Nada que cambiar.')
        return
    for _, hora, tipo, actual, nuevo in cambios:
        print(f'  {hora} {tipo}: {actual} -> {nuevo}')
    if not execute:
        print('\nDRY-RUN: no se escribió nada. Ejecuta con --execute para aplicar.')
        return
    for ref, *_ in cambios:
        ref.update({'audience': nuevo_de(ref, cambios), 'updatedAt': firestore.SERVER_TIMESTAMP})
    print(f'\nOK {len(cambios)} horarios actualizados.')


def nuevo_de(ref, cambios):
    for r, _, _, _, nuevo in cambios:
        if r.path == ref.path:
            return nuevo
    raise KeyError(ref.path)


if __name__ == '__main__':
    main()
```

- [ ] **Step 2: Dry-run contra producción**

Run: `python scripts/set_schedule_audience.py`
Expected: lista con las 3 clases "Muay Thai Kids" → kids, "Muay Ying" → women y las 13 restantes → all, terminando en `DRY-RUN: no se escribió nada.`

- [ ] **Step 3: Aplicar en producción**

Run: `python scripts/set_schedule_audience.py --execute`
Expected: `OK 17 horarios actualizados.` (las apps publicadas ignoran el campo; no rompe nada).

- [ ] **Step 4: Commit**

```bash
git add scripts/set_schedule_audience.py
git commit -m "chore(scripts): cargar el público (audience) de los horarios"
```

---

### Task 4: Sexo en `AuthViewModel` y regla `faltaSexo`

**Files:**
- Modify: `lib/features/auth/presentation/widgets/auth_logic.dart`
- Modify: `lib/features/auth/presentation/viewmodels/auth_viewmodel.dart`
- Test: `test/features/auth/auth_logic_test.dart`

- [ ] **Step 1: Escribir el test que falla (agregar al final de `main()` en `auth_logic_test.dart`)**

```dart
  group('faltaSexo', () {
    test('alumno sin sexo: falta', () {
      expect(faltaSexo(role: 'student', sex: null), isTrue);
      expect(faltaSexo(role: 'student', sex: ''), isTrue);
      expect(faltaSexo(role: 'student', sex: 'otro'), isTrue);
    });

    test('alumno con sexo válido: no falta', () {
      expect(faltaSexo(role: 'student', sex: 'female'), isFalse);
      expect(faltaSexo(role: 'student', sex: 'male'), isFalse);
    });

    test('admin nunca lo necesita (no agenda)', () {
      expect(faltaSexo(role: 'admin', sex: null), isFalse);
    });
  });
```

- [ ] **Step 2: Correr y verificar que falla**

Run: `flutter test test/features/auth/auth_logic_test.dart`
Expected: FAIL, "The function 'faltaSexo' isn't defined".

- [ ] **Step 3: Implementar `faltaSexo` en `auth_logic.dart`**

Agregar al final del archivo (y el import arriba, junto a los demás):

```dart
import '../../../schedules/models/publico_clase.dart';
```

```dart
/// ¿Hay que pedirle el sexo al entrar? Solo a los alumnos: los admins no
/// agendan y no lo necesitan.
bool faltaSexo({required String role, required String? sex}) =>
    role == 'student' && SexoAlumno.fromKey(sex) == null;
```

- [ ] **Step 4: Correr y verificar que pasa**

Run: `flutter test test/features/auth/auth_logic_test.dart`
Expected: `All tests passed!`

- [ ] **Step 5: Cablear el viewmodel**

En `lib/features/auth/presentation/viewmodels/auth_viewmodel.dart`:

Imports (junto a los existentes):

```dart
import '../../../schedules/models/publico_clase.dart';
import '../widgets/auth_logic.dart';
```

Estado, debajo de `DateTime? _expirationDate;`:

```dart
  String? _sex; // 'female' | 'male' | null (cuenta anterior a este campo)
```

Getters, debajo de `DateTime? get expirationDate => _expirationDate;`:

```dart
  SexoAlumno? get sexo => SexoAlumno.fromKey(_sex);

  /// Alumno que aún no declaró su sexo: la app lo pide antes de entrar.
  bool get needsSexo => faltaSexo(role: _userRole, sex: _sex);

  /// Lo que necesita Agendar para decidir qué clases habilita.
  PerfilAgendable get perfilAgendable => PerfilAgendable(sexo: sexo);
```

En `_loadUserRole`, después de `_mustChangePassword = data['mustChangePassword'] == true;`:

```dart
      _sex = data['sex'] as String?;
```

Y en el `catch` de `_loadUserRole`, junto a `_membershipStatus = 'none';`:

```dart
      _sex = null;
```

Método nuevo, debajo de `refreshMembershipStatus`:

```dart
  /// Guarda el sexo declarado por el alumno (registro tardío de cuentas que
  /// nacieron antes de este campo).
  Future<void> guardarSexo(SexoAlumno sexo) async {
    final uid = _user?.uid;
    if (uid == null) throw Exception('No hay usuario autenticado');
    await _firestore.collection('users').doc(uid).update({
      'sex': sexo.key,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    _sex = sexo.key;
    notifyListeners();
  }
```

En `logout()`, donde se reinician los demás campos de estado (junto a `_membershipStatus = 'none';`; si no hay reinicio ahí, justo antes del `notifyListeners()` final):

```dart
    _sex = null;
```

- [ ] **Step 6: Analizar y commit**

Run: `flutter analyze lib/features/auth`
Expected: `No issues found!`

```bash
git add lib/features/auth/presentation/widgets/auth_logic.dart lib/features/auth/presentation/viewmodels/auth_viewmodel.dart test/features/auth/auth_logic_test.dart
git commit -m "feat(auth): el viewmodel conoce el sexo del alumno y sabe si falta"
```

---

### Task 5: Widget `SexoSelector`

**Files:**
- Create: `lib/features/auth/presentation/widgets/sexo_selector.dart`
- Test: `test/features/auth/sexo_selector_test.dart`

- [ ] **Step 1: Escribir el test que falla**

```dart
// test/features/auth/sexo_selector_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ayutthaya_camp/features/auth/presentation/widgets/sexo_selector.dart';
import 'package:ayutthaya_camp/features/schedules/models/publico_clase.dart';

Widget _app(Widget child) => MaterialApp(
  theme: ThemeData(brightness: Brightness.dark),
  home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child)),
);

void main() {
  group('SexoSelector', () {
    testWidgets('muestra etiqueta, dos opciones y la ayuda', (tester) async {
      await tester.pumpWidget(
        _app(
          SexoSelector(
            value: null,
            ayuda: 'Define qué clases puedes agendar.',
            onChanged: (_) {},
          ),
        ),
      );
      expect(find.text('SEXO'), findsOneWidget);
      expect(find.text('MUJER'), findsOneWidget);
      expect(find.text('HOMBRE'), findsOneWidget);
      expect(find.text('Define qué clases puedes agendar.'), findsOneWidget);
    });

    testWidgets('tocar una opción avisa con el valor', (tester) async {
      SexoAlumno? elegido;
      await tester.pumpWidget(
        _app(SexoSelector(value: null, onChanged: (v) => elegido = v)),
      );
      await tester.tap(find.text('HOMBRE'));
      await tester.pump();
      expect(elegido, SexoAlumno.hombre);
    });

    testWidgets('dentro de un Form, validar sin valor muestra el error', (
      tester,
    ) async {
      final formKey = GlobalKey<FormState>();
      await tester.pumpWidget(
        _app(
          Form(
            key: formKey,
            child: SexoSelector(value: null, onChanged: (_) {}),
          ),
        ),
      );
      expect(formKey.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('Elige una opción'), findsOneWidget);
    });

    testWidgets('con valor, validar pasa y no hay error', (tester) async {
      final formKey = GlobalKey<FormState>();
      await tester.pumpWidget(
        _app(
          Form(
            key: formKey,
            child: SexoSelector(value: SexoAlumno.mujer, onChanged: (_) {}),
          ),
        ),
      );
      expect(formKey.currentState!.validate(), isTrue);
      await tester.pump();
      expect(find.text('Elige una opción'), findsNothing);
    });
  });
}
```

- [ ] **Step 2: Correr y verificar que falla**

Run: `flutter test test/features/auth/sexo_selector_test.dart`
Expected: FAIL, "Target of URI doesn't exist".

- [ ] **Step 3: Implementar**

```dart
// lib/features/auth/presentation/widgets/sexo_selector.dart
import 'package:flutter/material.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import '../../../schedules/models/publico_clase.dart';

/// Selector Mujer / Hombre con etiqueta "SEXO", texto de ayuda y validación
/// de formulario (obligatorio). Mismo aspecto que un DashTextField.
class SexoSelector extends StatelessWidget {
  final SexoAlumno? value;
  final ValueChanged<SexoAlumno> onChanged;
  final String? ayuda;
  final bool enabled;

  const SexoSelector({
    super.key,
    required this.value,
    required this.onChanged,
    this.ayuda,
    this.enabled = true,
  });

  static const _opciones = [SexoAlumno.mujer, SexoAlumno.hombre];

  @override
  Widget build(BuildContext context) {
    return FormField<SexoAlumno>(
      initialValue: value,
      validator: (_) => value == null ? 'Elige una opción' : null,
      builder: (state) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 6),
            child: Text(
              'SEXO',
              style: dashDisplay(
                size: 14,
                weight: FontWeight.w700,
                color: Colors.white.withValues(alpha: 0.55),
                letterSpacing: 2,
              ),
            ),
          ),
          DashSegmented(
            labels: [for (final o in _opciones) o.etiqueta],
            index: value == null ? -1 : _opciones.indexOf(value!),
            margin: EdgeInsets.zero,
            onChanged: (i) {
              if (!enabled) return;
              state.didChange(_opciones[i]);
              onChanged(_opciones[i]);
            },
          ),
          if (ayuda != null)
            Padding(
              padding: const EdgeInsets.only(left: 2, top: 6),
              child: Text(
                ayuda!,
                style: TextStyle(fontSize: 12.5, color: DashColors.muted),
              ),
            ),
          if (state.hasError)
            Padding(
              padding: const EdgeInsets.only(left: 2, top: 6),
              child: Text(
                state.errorText!,
                style: const TextStyle(
                  color: Color(0xFFF87171),
                  fontSize: 12.5,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
```

- [ ] **Step 4: Correr y verificar que pasa**

Run: `flutter test test/features/auth/sexo_selector_test.dart`
Expected: `All tests passed!`

- [ ] **Step 5: Commit**

```bash
git add lib/features/auth/presentation/widgets/sexo_selector.dart test/features/auth/sexo_selector_test.dart
git commit -m "feat(auth): selector de sexo reutilizable para formularios"
```

---

### Task 6: Sexo obligatorio en el registro

**Files:**
- Modify: `lib/features/auth/presentation/pages/register_page.dart`
- Test: `test/features/auth/auth_pages_test.dart` (grupo `RegisterPage`)

- [ ] **Step 1: Escribir los tests que fallan (dentro del `group('RegisterPage', ...)`, después del test "estructura compacta")**

```dart
    testWidgets('pide el sexo entre el email y la contraseña', (tester) async {
      await abrir(tester, await _conEscuelas());

      expect(find.text('SEXO'), findsOneWidget);
      expect(find.text('MUJER'), findsOneWidget);
      expect(find.text('HOMBRE'), findsOneWidget);
      expect(
        find.text(
          'Define qué clases puedes agendar. '
          'Las clases de Muay Ying son solo para mujeres.',
        ),
        findsOneWidget,
      );
      final ySexo = tester.getTopLeft(find.text('SEXO')).dy;
      expect(ySexo, greaterThan(tester.getTopLeft(_campo('Confirmar email')).dy));
      expect(ySexo, lessThan(tester.getTopLeft(_campo('Contraseña')).dy));
    });

    testWidgets('sin sexo no deja crear la cuenta', (tester) async {
      await abrir(tester, await _conEscuelas(), alto: 1400);

      await tester.tap(find.text('CREAR CUENTA'));
      await tester.pumpAndSettle();

      expect(find.text('Elige una opción'), findsOneWidget);

      await tester.tap(find.text('MUJER'));
      await tester.pumpAndSettle();
      expect(find.text('Elige una opción'), findsNothing);
    });
```

- [ ] **Step 2: Correr y verificar que fallan**

Run: `flutter test test/features/auth/auth_pages_test.dart --name "RegisterPage"`
Expected: FAIL en los dos tests nuevos ("Expected: exactly one matching candidate, Actual: zero" para 'SEXO').

- [ ] **Step 3: Agregar el selector al formulario**

En `register_page.dart`:

Import (junto a los de widgets):

```dart
import '../widgets/sexo_selector.dart';
import '../../../schedules/models/publico_clase.dart';
```

Estado, debajo de `final _repeatPassCtrl = TextEditingController();`:

```dart
  SexoAlumno? _sexo;
```

Key, debajo de `final _repeatEmailKey = GlobalKey();`:

```dart
  final _sexoKey = GlobalKey();
```

En `_orderedFieldKeys`, insertar `_sexoKey` justo después de `_repeatEmailKey`:

```dart
  late final List<GlobalKey> _orderedFieldKeys = [
    _nombreKey,
    _apellidoKey,
    _emailKey,
    _repeatEmailKey,
    _sexoKey,
    _passKey,
    _repeatPassKey,
  ];
```

En `_buildRegisterCard`, después del bloque `// Confirmar Email` y su `gap,`, insertar:

```dart
          // Sexo (obligatorio): define qué clases puede agendar
          KeyedSubtree(
            key: _sexoKey,
            child: SexoSelector(
              value: _sexo,
              enabled: !isFormBusy,
              ayuda:
                  'Define qué clases puedes agendar. '
                  'Las clases de Muay Ying son solo para mujeres.',
              onChanged: (v) => setState(() => _sexo = v),
            ),
          ),
          gap,
```

En `_onRegister`, en el `set` del documento, después de `'role': 'student',`:

```dart
          'sex': _sexo!.key,
```

(`_sexo` no es null aquí: el validador del `SexoSelector` corre con `_formKey.currentState!.validate()`.)

- [ ] **Step 4: Correr y verificar que pasan todos los del grupo**

Run: `flutter test test/features/auth/auth_pages_test.dart --name "RegisterPage"`
Expected: `All tests passed!`

- [ ] **Step 5: Commit**

```bash
git add lib/features/auth/presentation/pages/register_page.dart test/features/auth/auth_pages_test.dart
git commit -m "feat(registro): el sexo es obligatorio al crear la cuenta"
```

---

### Task 7: Pantalla `CompletarSexoPage` y destino tras el login

**Files:**
- Create: `lib/features/auth/presentation/pages/completar_sexo_page.dart`
- Create: `lib/features/auth/presentation/widgets/destino_tras_login.dart`
- Modify: `lib/app/app.dart:144-147`
- Modify: `lib/features/auth/presentation/pages/login_page.dart:84-88`
- Modify: `lib/features/auth/presentation/pages/force_password_change_page.dart:67-70`
- Test: `test/features/auth/auth_pages_test.dart`

- [ ] **Step 1: Escribir los tests que fallan**

En `auth_pages_test.dart`, en `_FakeAuthVM` agregar campos y overrides:

```dart
  bool pideSexo = false;
  final List<SexoAlumno> sexosGuardados = [];

  @override
  bool get needsSexo => pideSexo;

  @override
  Future<void> guardarSexo(SexoAlumno sexo) async {
    sexosGuardados.add(sexo);
    pideSexo = false;
  }
```

Imports nuevos arriba del archivo:

```dart
import 'package:ayutthaya_camp/features/auth/presentation/pages/completar_sexo_page.dart';
import 'package:ayutthaya_camp/features/schedules/models/publico_clase.dart';
```

Grupo nuevo al final de `main()`:

```dart
  group('CompletarSexoPage', () {
    testWidgets('explica, ofrece las dos opciones y no deja volver atrás', (
      tester,
    ) async {
      _telefono(tester);
      final vm = _FakeAuthVM()..pideSexo = true;
      await tester.pumpWidget(_app(const CompletarSexoPage(), vm: vm));
      await tester.pumpAndSettle();

      expect(find.text('UN DATO MÁS'), findsOneWidget);
      expect(find.text('SEXO'), findsOneWidget);
      expect(find.text('MUJER'), findsOneWidget);
      expect(find.text('HOMBRE'), findsOneWidget);
      expect(find.text('GUARDAR Y CONTINUAR'), findsOneWidget);
      expect(find.text('Cerrar sesión'), findsOneWidget);
      expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isFalse);
    });

    testWidgets('sin elegir no guarda; al elegir guarda y entra', (
      tester,
    ) async {
      _telefono(tester);
      final vm = _FakeAuthVM()..pideSexo = true;
      await tester.pumpWidget(_app(const CompletarSexoPage(), vm: vm));
      await tester.pumpAndSettle();

      await tester.tap(find.text('GUARDAR Y CONTINUAR'));
      await tester.pumpAndSettle();
      expect(find.text('Elige una opción'), findsOneWidget);
      expect(vm.sexosGuardados, isEmpty);

      await tester.tap(find.text('MUJER'));
      await tester.pump();
      await tester.tap(find.text('GUARDAR Y CONTINUAR'));
      await tester.pump();
      expect(vm.sexosGuardados, [SexoAlumno.mujer]);
    });
  });
```

- [ ] **Step 2: Correr y verificar que falla**

Run: `flutter test test/features/auth/auth_pages_test.dart --name "CompletarSexoPage"`
Expected: FAIL, "Target of URI doesn't exist: ...completar_sexo_page.dart".

- [ ] **Step 3: Crear `destino_tras_login.dart`**

```dart
// lib/features/auth/presentation/widgets/destino_tras_login.dart
import 'package:flutter/material.dart';

import '../pages/completar_sexo_page.dart';
import '../pages/force_password_change_page.dart';
import '../viewmodels/auth_viewmodel.dart';
import 'session_home.dart';

/// Primera pantalla de una sesión abierta, en orden de bloqueo:
/// contraseña temporal pendiente, sexo sin declarar, y si nada aplica la app
/// (panel admin o alumno).
Widget destinoTrasLogin(AuthViewModel auth) {
  if (auth.mustChangePassword) return const ForcePasswordChangePage();
  if (auth.needsSexo) return const CompletarSexoPage();
  return sessionHome(auth);
}
```

- [ ] **Step 4: Crear `completar_sexo_page.dart`**

```dart
// lib/features/auth/presentation/pages/completar_sexo_page.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import '../../../schedules/models/publico_clase.dart';
import '../viewmodels/auth_viewmodel.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/auth_sheets.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/destino_tras_login.dart';
import '../widgets/sexo_selector.dart';
import 'login_page.dart';

/// Pide el sexo a las cuentas creadas antes de que fuera obligatorio.
///
/// Bloquea la entrada hasta responder (una sola vez); la única otra salida
/// es cerrar sesión. Misma mecánica que [ForcePasswordChangePage].
class CompletarSexoPage extends StatefulWidget {
  const CompletarSexoPage({super.key});

  @override
  State<CompletarSexoPage> createState() => _CompletarSexoPageState();
}

class _CompletarSexoPageState extends State<CompletarSexoPage> {
  final _formKey = GlobalKey<FormState>();
  SexoAlumno? _sexo;
  bool _saving = false;

  Future<void> _onSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    final authVM = context.read<AuthViewModel>();
    try {
      await authVM.guardarSexo(_sexo!);
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => destinoTrasLogin(authVM)),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      showAuthSnack(context, 'No se pudo guardar. Intenta de nuevo.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _onLogout() async {
    await context.read<AuthViewModel>().logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false, // Hay que responder antes de entrar
      child: AuthScaffold(
        maxWidth: 480,
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 14),
              const AuthHeroIcon(icon: Icons.person_outline_rounded),
              const SizedBox(height: 22),
              const AuthTitle('Un dato más'),
              const SizedBox(height: 8),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: AuthSubtitle(
                  'Algunas clases son solo para mujeres (Muay Ying). '
                  'Dinos tu sexo para mostrarte las clases que puedes '
                  'agendar. Se pide una sola vez.',
                ),
              ),
              const SizedBox(height: 26),
              AuthCard(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SexoSelector(
                      value: _sexo,
                      enabled: !_saving,
                      onChanged: (v) => setState(() => _sexo = v),
                    ),
                    const SizedBox(height: 16),
                    DashButton(
                      label: 'Guardar y continuar',
                      height: 54,
                      fontSize: 19,
                      loading: _saving,
                      onPressed: _onSubmit,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: AuthLink(label: 'Cerrar sesión', onTap: _onLogout),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
```

Si `AuthLink` tiene otra firma (ver cómo lo usa `force_password_change_page.dart` en su `Center(child: AuthLink(...))`, líneas 175-185), copiar exactamente esa forma de llamarlo.

- [ ] **Step 5: Usar `destinoTrasLogin` en los tres puntos de entrada**

`lib/app/app.dart`: reemplazar

```dart
        // Contraseña temporal pendiente de cambio: bloquear hasta definirla
        if (vm.mustChangePassword) {
          return const ForcePasswordChangePage();
        }

        return sessionHome(vm);
```

por

```dart
        // Contraseña temporal pendiente, sexo sin declarar, o la app.
        return destinoTrasLogin(vm);
```

y cambiar los imports: quitar los de `force_password_change_page.dart` y `session_home.dart` si quedan sin uso, agregar
`import '../features/auth/presentation/widgets/destino_tras_login.dart';`.

`lib/features/auth/presentation/pages/login_page.dart`: reemplazar

```dart
      final Widget destination = authVM.mustChangePassword
          ? const ForcePasswordChangePage()
          : sessionHome(authVM);
```

por

```dart
      final Widget destination = destinoTrasLogin(authVM);
```

con `import '../widgets/destino_tras_login.dart';` (y quitar los imports que queden sin uso).

`lib/features/auth/presentation/pages/force_password_change_page.dart`: en `_onSubmit`, reemplazar
`MaterialPageRoute(builder: (_) => sessionHome(authVM)),` por
`MaterialPageRoute(builder: (_) => destinoTrasLogin(authVM)),`, con el import `../widgets/destino_tras_login.dart` (y quitar `session_home.dart` si queda sin uso).

- [ ] **Step 6: Correr todos los tests de auth y analizar**

Run: `flutter test test/features/auth && flutter analyze lib/app lib/features/auth`
Expected: `All tests passed!` y `No issues found!`. Si algún test de `LoginPage` o `ForcePasswordChangePage` falla con "needsSexo" sin implementar en un Fake, agregar `@override bool get needsSexo => false;` a ese Fake.

- [ ] **Step 7: Commit**

```bash
git add lib/app/app.dart lib/features/auth test/features/auth
git commit -m "feat(auth): pedir el sexo una vez a las cuentas existentes al entrar"
```

---

### Task 8: Agendar muestra las clases bloqueadas con el motivo

**Files:**
- Modify: `lib/features/dashboard/presentation/widgets/agendar_logic.dart` (enum `AgendarAccion`, `accionDeClase`)
- Modify: `lib/features/dashboard/presentation/widgets/agendar_class_tile.dart`
- Modify: `lib/features/dashboard/presentation/pages/agendar_page.dart` (`ClassScheduleCard` y su uso)
- Test: `test/features/dashboard/agendar/agendar_logic_test.dart`, `test/features/dashboard/agendar/agendar_widgets_test.dart`, `test/features/dashboard/agendar/agendar_page_test.dart`

- [ ] **Step 1: Tests de lógica (agregar en `agendar_logic_test.dart`, dentro del grupo que prueba `accionDeClase`; si no existe, grupo nuevo)**

```dart
  group('accionDeClase con bloqueo por público', () {
    AgendarAccion accion({
      bool cargando = false,
      bool suspendida = false,
      bool pasada = false,
      bool llena = false,
      bool agendada = false,
      bool bloqueada = false,
    }) => accionDeClase(
      cargando: cargando,
      suspendida: suspendida,
      pasada: pasada,
      llena: llena,
      agendada: agendada,
      bloqueada: bloqueada,
    );

    test('bloqueada reemplaza a reservar', () {
      expect(accion(bloqueada: true), AgendarAccion.bloqueada);
      expect(accion(), AgendarAccion.reservar);
    });

    test('suspendida, finalizada, llena y agendada mandan sobre bloqueada', () {
      expect(accion(bloqueada: true, suspendida: true), AgendarAccion.suspendida);
      expect(accion(bloqueada: true, pasada: true), AgendarAccion.finalizada);
      expect(accion(bloqueada: true, llena: true), AgendarAccion.llena);
      expect(accion(bloqueada: true, agendada: true), AgendarAccion.agendada);
    });

    test('bloqueada no se puede tocar y tiene etiqueta', () {
      expect(AgendarAccion.bloqueada.habilitada, isFalse);
      expect(AgendarAccion.bloqueada.etiqueta, 'NO DISPONIBLE');
    });
  });
```

- [ ] **Step 2: Correr y verificar que falla**

Run: `flutter test test/features/dashboard/agendar/agendar_logic_test.dart`
Expected: FAIL, "No named parameter with the name 'bloqueada'".

- [ ] **Step 3: Implementar en `agendar_logic.dart`**

Enum:

```dart
enum AgendarAccion {
  cargando,
  reservar,
  agendada,
  llena,
  finalizada,
  suspendida,
  bloqueada;

  /// Solo se puede tocar para reservar.
  bool get habilitada => this == AgendarAccion.reservar;

  String get etiqueta => switch (this) {
    AgendarAccion.cargando => '',
    AgendarAccion.reservar => 'RESERVAR',
    AgendarAccion.agendada => 'AGENDADA',
    AgendarAccion.llena => 'LLENA',
    AgendarAccion.finalizada => 'FINALIZADA',
    AgendarAccion.suspendida => 'SUSPENDIDA',
    AgendarAccion.bloqueada => 'NO DISPONIBLE',
  };
}
```

`accionDeClase`:

```dart
/// Mismo orden de prioridad que el botón anterior: suspendida, finalizada,
/// llena, ya agendada, bloqueada por público y, si nada aplica, reservar.
/// [pasada] ya debe incluir el caso suspendida, igual que `hasPassed` en la
/// tarjeta. [bloqueada]: la clase no es para este alumno (ver
/// `motivoBloqueo`); una reserva ya hecha por el Kru sigue viéndose agendada.
AgendarAccion accionDeClase({
  required bool cargando,
  required bool suspendida,
  required bool pasada,
  required bool llena,
  required bool agendada,
  bool bloqueada = false,
}) {
  if (cargando) return AgendarAccion.cargando;
  if (suspendida) return AgendarAccion.suspendida;
  if (pasada) return AgendarAccion.finalizada;
  if (llena) return AgendarAccion.llena;
  if (agendada) return AgendarAccion.agendada;
  if (bloqueada) return AgendarAccion.bloqueada;
  return AgendarAccion.reservar;
}
```

- [ ] **Step 4: Correr y verificar que pasa**

Run: `flutter test test/features/dashboard/agendar/agendar_logic_test.dart`
Expected: `All tests passed!`

- [ ] **Step 5: Test de la tarjeta (agregar en `agendar_widgets_test.dart`, grupo `AgendarClassTile`)**

```dart
    testWidgets('bloqueada: atenuada, botón NO DISPONIBLE y el motivo', (
      tester,
    ) async {
      _telefono(tester);
      await tester.pumpWidget(
        _app(
          AgendarClassTile(
            hora: '15:00',
            duracion: '90 MIN',
            nombre: 'Muay Ying',
            instructor: 'Dante',
            cupos: cuposInfo(capacidad: 20, inscritos: 3),
            accion: AgendarAccion.bloqueada,
            motivoBloqueo: 'Solo para mujeres',
            onBook: () {},
          ),
        ),
      );

      expect(find.text('NO DISPONIBLE'), findsOneWidget);
      expect(find.text('Solo para mujeres'), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
      expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, 0.5);
      expect(tester.takeException(), isNull);
    });
```

Y en el bucle `for (final accion in AgendarAccion.values)` del test "sin overflow en todos los estados", nada que cambiar: el nuevo valor entra solo.

- [ ] **Step 6: Correr y verificar que falla**

Run: `flutter test test/features/dashboard/agendar/agendar_widgets_test.dart`
Expected: FAIL, "No named parameter with the name 'motivoBloqueo'".

- [ ] **Step 7: Implementar en `agendar_class_tile.dart`**

En `AgendarClassTile`, agregar el campo y el parámetro:

```dart
  /// Por qué el alumno no puede agendar esta clase ("Solo para mujeres").
  /// Solo se muestra con [AgendarAccion.bloqueada].
  final String? motivoBloqueo;
```

```dart
  const AgendarClassTile({
    super.key,
    required this.hora,
    required this.duracion,
    required this.nombre,
    required this.instructor,
    required this.cupos,
    required this.accion,
    this.motivoBloqueo,
    this.onBook,
  });
```

En `build`, cambiar `apagada`:

```dart
        final apagada =
            accion == AgendarAccion.finalizada ||
            accion == AgendarAccion.suspendida ||
            accion == AgendarAccion.bloqueada;
```

Pasar el motivo a `_Tarjeta` (`motivoBloqueo: motivoBloqueo,`) y en `_Tarjeta` agregar `final String? motivoBloqueo;` al constructor (`required this.motivoBloqueo`). En la `Column` de `_Tarjeta`, después de `_CuposFila(cupos: cupos, compact: compact),`:

```dart
                if (accion == AgendarAccion.bloqueada && motivoBloqueo != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Row(
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 14,
                          color: Colors.white.withValues(alpha: 0.55),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            motivoBloqueo!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Colors.white.withValues(alpha: 0.55),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
```

- [ ] **Step 8: Correr y verificar que pasa**

Run: `flutter test test/features/dashboard/agendar/agendar_widgets_test.dart`
Expected: `All tests passed!`

- [ ] **Step 9: Test de página (agregar en `agendar_page_test.dart`)**

En `_FakeAuthViewModel` agregar:

```dart
  PerfilAgendable perfil = const PerfilAgendable(sexo: SexoAlumno.hombre);

  @override
  PerfilAgendable get perfilAgendable => perfil;
```

con `import 'package:ayutthaya_camp/features/schedules/models/publico_clase.dart';`.

Test nuevo, en el grupo de la lista de clases (usar los mismos ayudantes con que los tests existentes arman la página y le pasan horarios; copiar la forma de uno que muestre "RESERVAR"):

```dart
    testWidgets('un hombre ve Muay Ying bloqueada con el motivo', (tester) async {
      final sabado = DateTime(2026, 1, 10); // sábado
      final horarios = [
        ClassSchedule(
          id: 'ying',
          time: '15:00',
          instructor: 'Dante',
          type: 'Muay Ying',
          daysOfWeek: const [6],
          publico: PublicoClase.mujeres,
          createdAt: DateTime(2026, 1, 1),
        ),
        ClassSchedule(
          id: 's11',
          time: '11:00',
          instructor: 'Francisco Poveda',
          type: 'Muay Thai',
          daysOfWeek: const [6],
          createdAt: DateTime(2026, 1, 1),
        ),
      ];
      // Armar la página como en los tests existentes de este archivo,
      // con `hoy: sabado` y `horarios`, y el _FakeAuthViewModel por defecto
      // (hombre).
      await abrirAgendar(tester, horarios: horarios, hoy: sabado);

      expect(find.text('Solo para mujeres'), findsOneWidget);
      expect(find.text('NO DISPONIBLE'), findsOneWidget);
      expect(find.text('RESERVAR'), findsOneWidget); // la de las 11:00
    });
```

`abrirAgendar` es el nombre del ayudante que ya exista en el archivo para montar `AgendarPage` con fakes; si se llama distinto, usar ese.

- [ ] **Step 10: Correr y verificar que falla**

Run: `flutter test test/features/dashboard/agendar/agendar_page_test.dart`
Expected: FAIL, "The getter 'perfilAgendable' isn't defined" o `find.text('Solo para mujeres')` sin resultados.

- [ ] **Step 11: Cablear la página**

En `agendar_page.dart`, import:

```dart
import '../../../schedules/models/publico_clase.dart';
```

En `ClassScheduleCard`:

```dart
  /// Motivo por el que este alumno no puede agendarla, o null si puede.
  final String? motivoBloqueo;
```

```dart
  const ClassScheduleCard({
    super.key,
    required this.schedule,
    required this.selectedDay,
    required this.onBook,
    required this.hasClassPassed,
    this.isSuspended = false,
    this.duracionMin = 90,
    this.refreshToken = 0,
    this.motivoBloqueo,
  });
```

En `_ClassScheduleCardState.build`:

```dart
    final accion = accionDeClase(
      cargando: _isLoading,
      suspendida: widget.isSuspended,
      pasada: hasPassed,
      llena: cupos.llena,
      agendada: alreadyBooked,
      bloqueada: widget.motivoBloqueo != null,
    );

    return AgendarClassTile(
      hora: horaCorta(widget.schedule.time),
      duracion: textoDuracion(widget.duracionMin),
      nombre: widget.schedule.type,
      instructor: widget.schedule.instructor,
      cupos: _isLoading ? null : cupos,
      accion: accion,
      motivoBloqueo: widget.motivoBloqueo,
      onBook: widget.onBook,
    );
```

En el `itemBuilder` de la lista (línea ~575), antes del `return ClassScheduleCard(`:

```dart
                final perfil = context.read<AuthViewModel>().perfilAgendable;
```

y en el constructor:

```dart
                  motivoBloqueo: motivoBloqueo(perfil, schedule.publico),
```

- [ ] **Step 12: Correr los tests de agendar y analizar**

Run: `flutter test test/features/dashboard/agendar && flutter analyze lib/features/dashboard`
Expected: `All tests passed!` y `No issues found!`.

- [ ] **Step 13: Commit**

```bash
git add lib/features/dashboard test/features/dashboard/agendar
git commit -m "feat(agendar): las clases que no son para el alumno se ven bloqueadas con el motivo"
```

---

### Task 9: El servicio de reservas y el QR respetan el público

**Files:**
- Modify: `lib/features/bookings/services/qr_checkin_rules.dart` (`ClaseDeHoy`)
- Modify: `lib/features/bookings/services/booking_service.dart` (`createBooking`, `processQRCheckIn`, `_claseDeHoy`)
- Test: `test/features/bookings/services/booking_service_test.dart`

- [ ] **Step 1: Test que falla (grupo nuevo al final de `main()` en `booking_service_test.dart`)**

```dart
  group('BookingService - público de la clase', () {
    late FakeFirebaseFirestore db;
    late BookingService service;
    final fecha = DateTime(2025, 1, 18); // sábado, en el pasado: no aplica "ya comenzó"

    Booking reserva(String userId, String scheduleId) => Booking(
      userId: userId,
      userName: 'Alguien',
      userEmail: '$userId@test.cl',
      scheduleId: scheduleId,
      scheduleTime: '15:00',
      scheduleType: 'Muay Ying',
      instructor: 'Dante',
      classDate: fecha,
      createdAt: DateTime.now(),
    );

    setUp(() async {
      db = FakeFirebaseFirestore();
      await db.collection('class_schedules').doc('ying').set({
        'time': '15:00',
        'type': 'Muay Ying',
        'instructor': 'Dante',
        'capacity': 20,
        'daysOfWeek': [6],
        'active': true,
        'displayOrder': 13,
        'audience': 'women',
        'createdAt': FieldValue.serverTimestamp(),
      });
      await db
          .collection('class_schedules')
          .doc('ying')
          .collection('capacity_tracking')
          .doc('2025-01-18')
          .set({
            'currentBookings': 0,
            'maxCapacity': 20,
            'scheduleId': 'ying',
            'classDate': Timestamp.fromDate(fecha),
            'lastUpdated': FieldValue.serverTimestamp(),
          });
      for (final (id, sex) in [('ana', 'female'), ('juan', 'male')]) {
        await db.collection('users').doc(id).set({
          'email': '$id@test.cl',
          'name': id,
          'role': 'student',
          'membershipStatus': 'active',
          'sex': sex,
        });
      }
      service = BookingService(firestore: db);
    });

    test('una mujer puede reservar Muay Ying', () async {
      await service.createBooking(reserva('ana', 'ying'));
      final reservas = await db
          .collection('bookings')
          .where('userId', isEqualTo: 'ana')
          .get();
      expect(reservas.docs.length, 1);
    });

    test('un hombre no puede reservar Muay Ying', () async {
      await expectLater(
        service.createBooking(reserva('juan', 'ying')),
        throwsA(
          predicate((e) => e.toString().contains('solo para mujeres')),
        ),
      );
      final reservas = await db
          .collection('bookings')
          .where('userId', isEqualTo: 'juan')
          .get();
      expect(reservas.docs, isEmpty);
    });
  });
```

- [ ] **Step 2: Correr y verificar que falla**

Run: `flutter test test/features/bookings/services/booking_service_test.dart --name "público"`
Expected: el test "un hombre no puede reservar" FALLA (la reserva se crea igual).

- [ ] **Step 3: `ClaseDeHoy` conoce su público**

En `qr_checkin_rules.dart`, import `'../../schedules/models/publico_clase.dart';` y en `ClaseDeHoy`:

```dart
  final PublicoClase publico;

  const ClaseDeHoy({
    required this.id,
    required this.time,
    required this.type,
    required this.instructor,
    required this.inicio,
    this.esPrimeraDelDia = false,
    this.publico = PublicoClase.todos,
  });
```

- [ ] **Step 4: `BookingService` rechaza y filtra**

En `booking_service.dart`, import:

```dart
import '../../schedules/models/publico_clase.dart';
```

En `createBooking`, justo después de `await _checkClassLimit(booking.userId, booking.classDate);`:

```dart
      // Verificar que la clase sea para este alumno (mujeres / niños)
      await _checkPublico(booking);
```

Método nuevo, debajo de `_checkClassLimit`:

```dart
  /// Lanza si el público de la clase excluye al alumno (p. ej. Muay Ying y
  /// un hombre). La lista de Agendar ya la muestra bloqueada; esto cubre a
  /// las versiones viejas de la app y cualquier otro camino.
  Future<void> _checkPublico(Booking booking) async {
    final horario = await _firestore
        .collection('class_schedules')
        .doc(booking.scheduleId)
        .get();
    final publico = PublicoClase.fromKey(horario.data()?['audience'] as String?);
    if (publico == PublicoClase.todos) return;

    final usuario = await _firestore
        .collection('users')
        .doc(booking.userId)
        .get();
    final motivo = motivoBloqueo(perfilDeUsuario(usuario.data()), publico);
    if (motivo != null) {
      throw Exception(
        'No puedes agendar esta clase: ${motivo.toLowerCase()}',
      );
    }
  }
```

En `processQRCheckIn`, reemplazar

```dart
      final clases = await _clasesDeHoy(now, today);
```

por

```dart
      // Solo las clases que este alumno puede tomar (mujeres / niños).
      final perfilDoc = await _firestore.collection('users').doc(userId).get();
      final perfil = perfilDeUsuario(perfilDoc.data());
      final clases = [
        for (final c in await _clasesDeHoy(now, today))
          if (puedeAgendar(perfil, c.publico)) c,
      ];
```

En `_claseDeHoy`, agregar al constructor de `ClaseDeHoy`:

```dart
      publico: PublicoClase.fromKey(data['audience'] as String?),
```

- [ ] **Step 5: Correr todos los tests de bookings y analizar**

Run: `flutter test test/features/bookings && flutter analyze lib/features/bookings`
Expected: `All tests passed!` y `No issues found!`.

- [ ] **Step 6: Commit**

```bash
git add lib/features/bookings test/features/bookings
git commit -m "feat(reservas): rechazar reservas y check-in en clases que no son para el alumno"
```

---

### Task 10: Verificación completa, versión y TestFlight

**Files:**
- Modify: `pubspec.yaml` (solo si corresponde, ver paso 3)

- [ ] **Step 1: Suite completa y análisis**

Run: `flutter analyze && flutter test`
Expected: `No issues found!` y `All tests passed!`. Si algo falla, arreglarlo en el commit de la tarea que corresponda; no seguir con rojo.

- [ ] **Step 2: Prueba manual rápida en QA con la app web (opcional si no hay tiempo)**

`scripts/deploy_web_qa.sh` publica la web en QA. Entrar con un alumno QA sin `sex`: debe aparecer "Un dato más"; responder; en Agendar, un sábado, Muay Ying bloqueada para un hombre.

- [ ] **Step 3: Rama al día y versión**

```bash
git fetch origin main && git merge --no-edit origin/main
```

Si main ya incluye `fix/ios-badge-limpiar` (versión 1.2.2), dejar `pubspec.yaml` en 1.2.2: TestFlight sube el siguiente build de esa versión. Si no, no tocar la versión.

- [ ] **Step 4: Push y release iOS a TestFlight**

```bash
GH_TOKEN=$(gh auth token --user eespinozasm) git -c credential.helper= -c "http.extraheader=Authorization: Basic $(printf 'x-access-token:%s' "$GH_TOKEN" | base64 -w0)" push -u origin feat/hijos-apoderado
GH_TOKEN=$(gh auth token --user eespinozasm) gh api -X POST repos/eespinozasm/ayutthaya_camp-flutter/actions/workflows/release.yml/dispatches -f ref=feat/hijos-apoderado -f 'inputs[platform]=ios' -f 'inputs[app_env]=prod'
```

Expected: el run "Release" aparece en Actions; dura ~35 min más la cola de runners macOS.

- [ ] **Step 5: Avisar al usuario**

Qué probar en TestFlight: (1) cuenta existente sin sexo → pantalla "Un dato más" una sola vez; (2) registro nuevo pide sexo; (3) Agendar un sábado como hombre: Muay Ying "NO DISPONIBLE · Solo para mujeres", Muay Thai Kids "Solo para niños"; como mujer: Muay Ying reservable; (4) escanear QR en horario de una clase bloqueada no la toma.
