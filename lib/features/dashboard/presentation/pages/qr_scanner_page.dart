import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/ui/dash_components.dart';
import '../widgets/qr_logic.dart';
import '../widgets/qr_widgets.dart';

class QRScannerPage extends StatefulWidget {
  const QRScannerPage({super.key});

  @override
  State<QRScannerPage> createState() => _QRScannerPageState();
}

class _QRScannerPageState extends State<QRScannerPage>
    with SingleTickerProviderStateMixin {
  MobileScannerController cameraController = MobileScannerController();
  bool _isProcessing = false;
  bool _torchEnabled = false;
  late AnimationController _scanLineController;

  @override
  void initState() {
    super.initState();
    _scanLineController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _scanLineController.dispose();
    cameraController.dispose();
    super.dispose();
  }

  void _toggleTorch() async {
    setState(() {
      _torchEnabled = !_torchEnabled;
    });
    await cameraController.toggleTorch();
  }

  void _switchCamera() async {
    await cameraController.switchCamera();
  }

  void _handleBarcode(BarcodeCapture barcodeCapture) {
    if (_isProcessing) return;

    final List<Barcode> barcodes = barcodeCapture.barcodes;
    if (barcodes.isEmpty) return;

    final barcode = barcodes.first;
    if (barcode.rawValue == null) return;

    setState(() {
      _isProcessing = true;
    });

    // Intentar parsear el QR como JSON y validar que sea del sistema
    switch (parseGymQr(barcode.rawValue!)) {
      case QrAccepted(:final data):
        // Devolver los datos del QR
        Navigator.pop(context, data);
      case QrRejected(:final message):
        unawaited(_showInvalidQRSheet(message));
    }
  }

  Future<void> _showInvalidQRSheet(String message) async {
    final reintentar = await showDashSheet<bool>(
      context,
      builder: (ctx) => QrInvalidSheetBody(
        message: message,
        onRetry: () => Navigator.pop(ctx, true),
        onCancel: () => Navigator.pop(ctx, false),
      ),
    );
    if (!mounted) return;

    if (reintentar == false) {
      Navigator.pop(context); // Cerrar escáner
    } else {
      // "Intentar de nuevo" (o la hoja se cerró deslizándola): reactiva.
      setState(() {
        _isProcessing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Escáner de QR
            MobileScanner(
              controller: cameraController,
              onDetect: _handleBarcode,
            ),

            // Velo para que los botones y la indicación se lean sobre la cámara
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.65),
                      Colors.transparent,
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.75),
                    ],
                    stops: const [0.0, 0.22, 0.7, 1.0],
                  ),
                ),
              ),
            ),

            // Marco de escaneo: solo las esquinas y la línea
            Center(
              child: QrScannerFrame(
                scanLine: _scanLineController,
                showLine: !_isProcessing,
              ),
            ),

            // Botones superiores
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, padding.top + 8, 16, 0),
                child: Row(
                  children: [
                    QrGlassButton(
                      icon: Icons.close_rounded,
                      tooltip: 'Cerrar',
                      onTap: () => Navigator.maybePop(context),
                    ),
                    const Spacer(),
                    QrGlassButton(
                      icon: _torchEnabled
                          ? Icons.flash_on_rounded
                          : Icons.flash_off_rounded,
                      tooltip: _torchEnabled
                          ? 'Apagar flash'
                          : 'Encender flash',
                      active: _torchEnabled,
                      onTap: _toggleTorch,
                    ),
                    const SizedBox(width: 10),
                    QrGlassButton(
                      icon: Icons.cameraswitch_rounded,
                      tooltip: 'Cambiar cámara',
                      onTap: _switchCamera,
                    ),
                  ],
                ),
              ),
            ),

            // Indicación inferior
            Positioned(
              left: 24,
              right: 24,
              bottom: padding.bottom + 72,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: QrHintPill(processing: _isProcessing),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
