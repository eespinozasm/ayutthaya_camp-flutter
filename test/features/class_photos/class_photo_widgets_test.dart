import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

import 'package:ayutthaya_camp/features/admin/presentation/widgets/admin_clases_foto.dart';
import 'package:ayutthaya_camp/features/class_photos/models/class_photo.dart';
import 'package:ayutthaya_camp/features/class_photos/presentation/class_photo_widgets.dart';

import '../dashboard/misclases/misclases_test_fonts.dart';

const _foto = ClassPhoto(
  id: 's1_2026-12-21',
  url: 'https://x/foto.jpg',
  uploadedByName: 'Felipe Román',
);

void main() {
  setUpAll(cargarFuentesReales);

  Future<void> montar(
    WidgetTester tester, {
    ClassPhoto? photo,
    Future<XFile?> Function(ImageSource)? elegir,
    Future<void> Function(Uint8List, String)? onSubir,
    Future<void> Function(ClassPhoto)? onQuitar,
  }) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdminClaseFoto(
            photo: photo,
            pie: 'Lunes 21 de diciembre · 20:00',
            onSubir: onSubir ?? (_, _) async {},
            onQuitar: onQuitar ?? (_) async {},
            elegir: elegir ?? (_) async => null,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  XFile imagen(String nombre) =>
      XFile.fromData(Uint8List.fromList([1, 2, 3]), name: nombre, path: nombre);

  testWidgets('sin foto la pide; cámara y galería la suben', (tester) async {
    final origenes = <ImageSource>[];
    final subidas = <(int, String)>[];
    await montar(
      tester,
      elegir: (o) async {
        origenes.add(o);
        return imagen(o == ImageSource.camera ? 'a.jpg' : 'b.PNG');
      },
      onSubir: (bytes, tipo) async => subidas.add((bytes.length, tipo)),
    );
    expect(find.text('SUBE LA FOTO DE LA CLASE'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('CÁMARA'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('GALERÍA'));
    await tester.pumpAndSettle();
    expect(origenes, [ImageSource.camera, ImageSource.gallery]);
    expect(subidas, [(3, 'image/jpeg'), (3, 'image/png')]);
  });

  testWidgets('mientras sube avisa y no permite otra', (tester) async {
    final fin = Completer<void>();
    var subidas = 0;
    await montar(
      tester,
      elegir: (_) async => imagen('a.jpg'),
      onSubir: (_, _) {
        subidas++;
        return fin.future;
      },
    );
    await tester.tap(find.text('CÁMARA'));
    await tester.pump();
    await tester.pump();
    expect(find.text('SUBIENDO LA FOTO…'), findsOneWidget);
    await tester.tap(find.text('GALERÍA'));
    await tester.pump();
    expect(subidas, 1);

    fin.complete();
    await tester.pumpAndSettle();
    expect(find.text('SUBE LA FOTO DE LA CLASE'), findsOneWidget);
  });

  testWidgets('cancelar la cámara no sube ni avisa nada', (tester) async {
    var subidas = 0;
    await montar(tester, onSubir: (_, _) async => subidas++);
    await tester.tap(find.text('CÁMARA'));
    await tester.pumpAndSettle();
    expect(subidas, 0);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('sin permiso de cámara y con error de red avisa', (tester) async {
    await montar(
      tester,
      elegir: (o) async => o == ImageSource.camera
          ? throw PlatformException(code: 'camera_access_denied')
          : imagen('a.jpg'),
      onSubir: (_, _) async => throw Exception('sin red'),
    );
    await tester.tap(find.text('CÁMARA'));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('No pudimos abrir la cámara'), findsOneWidget);

    ScaffoldMessenger.of(
      tester.element(find.byType(AdminClaseFoto)),
    ).clearSnackBars();
    await tester.pumpAndSettle();
    await tester.tap(find.text('GALERÍA'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No se pudo subir la foto'), findsOneWidget);
  });

  testWidgets('con foto: pie, autor y quitar con confirmación', (tester) async {
    final quitadas = <String>[];
    await montar(
      tester,
      photo: _foto,
      onQuitar: (f) async => quitadas.add(f.id),
    );
    expect(find.text('SUBE LA FOTO DE LA CLASE'), findsNothing);
    expect(find.text('Lunes 21 de diciembre · 20:00'), findsOneWidget);
    expect(find.text('Subida por Felipe'), findsOneWidget);
    expect(find.text('COMPARTIR FOTO'), findsOneWidget);
    expect(tester.takeException(), isNull);

    Future<void> elegirQuitar(String respuesta) async {
      await tester.tap(find.byTooltip('Cambiar o quitar la foto'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('QUITAR FOTO'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(respuesta));
      await tester.pumpAndSettle();
    }

    await elegirQuitar('NO');
    expect(quitadas, isEmpty);
    await elegirQuitar('SÍ, QUITAR');
    expect(quitadas, [_foto.id]);
  });

  testWidgets('con foto: el menú permite cambiarla', (tester) async {
    var subidas = 0;
    await montar(
      tester,
      photo: _foto,
      elegir: (_) async => imagen('a.jpg'),
      onSubir: (_, _) async => subidas++,
    );
    await tester.tap(find.byTooltip('Cambiar o quitar la foto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TOMAR OTRA'));
    await tester.pumpAndSettle();
    expect(subidas, 1);
  });

  testWidgets('tocar la foto la abre completa y se puede cerrar', (
    tester,
  ) async {
    await montar(tester, photo: _foto);
    await tester.tap(find.bySemanticsLabel('Ver la foto de la clase'));
    await tester.pumpAndSettle();
    expect(find.byType(ClassPhotoViewer), findsOneWidget);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.byType(ClassPhotoViewer), findsNothing);
  });

  testWidgets('compartir entrega la posición del botón y avisa si falla', (
    tester,
  ) async {
    final origenes = <Rect?>[];
    var falla = false;
    Future<void> compartir(ClassPhoto foto, {Rect? origen}) async {
      origenes.add(origen);
      if (falla) throw Exception('sin red');
    }

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ClassPhotoShareButton(photo: _foto, compartir: compartir),
          ),
        ),
      ),
    );
    await tester.tap(find.text('COMPARTIR FOTO'));
    await tester.pumpAndSettle();
    expect(origenes.single, tester.getRect(find.byType(ClassPhotoShareButton)));
    expect(find.byType(SnackBar), findsNothing);

    falla = true;
    await tester.tap(find.text('COMPARTIR FOTO'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No se pudo compartir'), findsOneWidget);
  });
}
