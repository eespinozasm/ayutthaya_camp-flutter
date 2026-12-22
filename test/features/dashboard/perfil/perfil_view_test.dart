import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/perfil_widgets.dart';
import 'package:ayutthaya_camp/features/growth/presentation/viewmodels/growth_viewmodel.dart';
import 'package:ayutthaya_camp/features/growth/presentation/widgets/mi_camino_section.dart';

import 'perfil_test_fonts.dart';

void _telefono(WidgetTester tester, {double ancho = 375, double alto = 812}) {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Contadores de las acciones de la pantalla.
class _Acciones {
  int atras = 0;
  int foto = 0;
  int nacimiento = 0;
  int direccion = 0;
  int password = 0;
  int guardar = 0;
  int salir = 0;
  int eliminar = 0;
  int refrescos = 0;
  int panel = 0;
  int recorrido = 0;
}

void main() {
  late FakeFirebaseFirestore fake;
  late GrowthViewModel growth;
  late _Acciones acciones;

  setUpAll(cargarFuentesReales);

  setUp(() async {
    fake = FakeFirebaseFirestore();
    growth = GrowthViewModel(firestore: fake);
    acciones = _Acciones();
    // lastSeenRankIndex al día para que Mi Camino no abra el overlay.
    await fake.collection('users').doc('u1').set({'lastSeenRankIndex': 0});
    await growth.cargar('u1');
  });

  Widget vista({
    bool loading = false,
    bool refreshing = false,
    bool uploadingPhoto = false,
    bool saving = false,
    bool loggingOut = false,
    bool requestingDeletion = false,
    String name = 'Exequiel Espinoza',
    String email = 'exequiel@correo.cl',
    String? photoUrl,
    DateTime? birthDate,
    String address = '',
    String? emailError,
    String? rankLabel = 'Nak Rian IV',
    bool tambienAdmin = false,
  }) {
    return ChangeNotifierProvider.value(
      value: growth,
      child: MaterialApp(
        home: PerfilView(
          loading: loading,
          refreshing: refreshing,
          uploadingPhoto: uploadingPhoto,
          saving: saving,
          loggingOut: loggingOut,
          requestingDeletion: requestingDeletion,
          name: name,
          email: email,
          photoUrl: photoUrl,
          birthDate: birthDate,
          address: address,
          emailError: emailError,
          rankLabel: rankLabel,
          rankColor: const Color(0xFF6DA8FF),
          miCamino: const MiCaminoSection(uidOverride: 'u1'),
          onRefresh: () async => acciones.refrescos++,
          onBack: () => acciones.atras++,
          onChangePhoto: () => acciones.foto++,
          onEditBirth: () => acciones.nacimiento++,
          onEditAddress: () => acciones.direccion++,
          onChangePassword: () => acciones.password++,
          onSave: () => acciones.guardar++,
          onRepetirRecorrido: () => acciones.recorrido++,
          onVolverAdmin: tambienAdmin ? () => acciones.panel++ : null,
          onLogout: () => acciones.salir++,
          onDeleteAccount: () => acciones.eliminar++,
        ),
      ),
    );
  }

  testWidgets('Ajustes permite repetir el recorrido', (tester) async {
    _telefono(tester);
    await tester.pumpWidget(vista());
    await tester.pump();

    expect(find.text('AJUSTES'), findsOneWidget);
    await tester.ensureVisible(find.text('Repetir recorrido'));
    await tester.pump();
    await tester.tap(find.text('Repetir recorrido'));
    expect(acciones.recorrido, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('"Volver al panel admin" solo en cuentas con ambas vistas', (
    tester,
  ) async {
    _telefono(tester);
    await tester.pumpWidget(vista());
    expect(find.text('Volver al panel admin'), findsNothing);

    await tester.pumpWidget(vista(tambienAdmin: true));
    await tester.tap(find.text('Volver al panel admin'));
    expect(acciones.panel, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cargando: encabezado y spinner, sin contenido', (tester) async {
    _telefono(tester);
    await tester.pumpWidget(vista(loading: true));

    expect(find.text('MI PERFIL'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('DATOS PERSONALES'), findsNothing);
    expect(find.byType(MiCaminoSection), findsNothing);
  });

  testWidgets('contenido: identidad, Mi Camino, datos, contraseña y acciones', (
    tester,
  ) async {
    _telefono(tester);
    await tester.pumpWidget(
      vista(
        birthDate: DateTime(1992, 3, 14),
        address: 'Av. Providencia 1234, Santiago',
      ),
    );
    await tester.pump();

    expect(find.text('MI PERFIL'), findsOneWidget);
    expect(find.text('EXEQUIEL ESPINOZA'), findsOneWidget);
    expect(find.text('NAK RIAN IV'), findsWidgets); // chip + MiCaminoSection
    expect(find.byType(PerfilRankChip), findsOneWidget);
    expect(find.byType(MiCaminoSection), findsOneWidget);
    expect(find.text('DATOS PERSONALES'), findsOneWidget);
    expect(find.text('14/03/1992'), findsOneWidget);
    expect(find.text('Cambiar contraseña'), findsOneWidget);
    expect(find.text('GUARDAR CAMBIOS'), findsOneWidget);
    expect(find.text('Cerrar sesión'), findsOneWidget);
    expect(find.text('Eliminar cuenta'), findsOneWidget);
    // Los campos de contraseña ya no están siempre visibles.
    expect(find.byType(TextFormField), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Mi Camino queda justo debajo de la identidad y antes de los '
      'datos personales', (tester) async {
    _telefono(tester);
    await tester.pumpWidget(vista());
    await tester.pump();

    final identidad = tester.getTopLeft(find.byType(PerfilIdentityCard)).dy;
    final camino = tester.getTopLeft(find.byType(MiCaminoSection)).dy;
    final datos = tester.getTopLeft(find.text('DATOS PERSONALES')).dy;
    final tarjeta = tester.getTopLeft(find.byType(PerfilDataCard)).dy;
    final contrasena = tester.getTopLeft(find.text('Cambiar contraseña')).dy;
    final guardar = tester.getTopLeft(find.text('GUARDAR CAMBIOS')).dy;
    final ajustes = tester.getTopLeft(find.text('AJUSTES')).dy;
    final pie = tester.getTopLeft(find.byType(PerfilFooterActions)).dy;

    expect(identidad, lessThan(camino));
    expect(camino, lessThan(datos));
    expect(datos, lessThan(tarjeta));
    expect(tarjeta, lessThan(contrasena));
    expect(contrasena, lessThan(guardar));
    expect(guardar, lessThan(ajustes));
    expect(ajustes, lessThan(pie));
  });

  testWidgets('sin 375 pt de desbordes con datos largos y todos los estados '
      'activos', (tester) async {
    _telefono(tester);
    await tester.pumpWidget(
      vista(
        refreshing: true,
        uploadingPhoto: true,
        saving: true,
        loggingOut: true,
        requestingDeletion: true,
        name: 'Maximiliano Alejandro Fernández de la Vega Rodríguez',
        email: 'maximiliano.fernandez.de.la.vega.rodriguez@correolargo.com',
        birthDate: DateTime(1992, 3, 14),
        address:
            'Avenida Libertador Bernardo O\'Higgins 12345, departamento 1802, '
            'torre B, comuna de Estación Central',
        emailError: 'El correo es requerido',
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('también cabe en un teléfono aún más angosto (320 pt)', (
    tester,
  ) async {
    _telefono(tester, ancho: 320, alto: 640);
    await tester.pumpWidget(
      vista(
        birthDate: DateTime(1992, 3, 14),
        address: 'Av. Providencia 1234, Santiago',
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('cada control dispara su acción', (tester) async {
    _telefono(tester);
    await tester.pumpWidget(vista());
    await tester.pump();

    Future<void> tocar(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pump();
      await tester.tap(f);
    }

    await tocar(find.byIcon(Icons.chevron_left_rounded));
    await tocar(find.byIcon(Icons.photo_camera_rounded));
    await tocar(find.text('Seleccionar fecha de nacimiento'));
    await tocar(find.text('Agregar dirección'));
    await tocar(find.text('Cambiar contraseña'));
    await tocar(find.text('GUARDAR CAMBIOS'));
    await tocar(find.text('Cerrar sesión'));
    await tocar(find.text('Eliminar cuenta'));

    expect(acciones.atras, 1);
    expect(acciones.foto, 1);
    expect(acciones.nacimiento, 1);
    expect(acciones.direccion, 1);
    expect(acciones.password, 1);
    expect(acciones.guardar, 1);
    expect(acciones.salir, 1);
    expect(acciones.eliminar, 1);
  });

  testWidgets('guardando: el botón principal no dispara onSave', (
    tester,
  ) async {
    _telefono(tester);
    await tester.pumpWidget(vista(saving: true));
    await tester.pump();

    await tester.ensureVisible(find.byType(CircularProgressIndicator).last);
    await tester.tap(find.byType(CircularProgressIndicator).last);

    expect(acciones.guardar, 0);
  });

  testWidgets('deslizar hacia abajo refresca', (tester) async {
    _telefono(tester);
    await tester.pumpWidget(vista());
    await tester.pump();

    await tester.fling(
      find.byType(SingleChildScrollView),
      const Offset(0, 400),
      1000,
    );
    // Mi Camino anima en bucle: no se puede esperar a que "se asiente".
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(acciones.refrescos, 1);
  });
}
