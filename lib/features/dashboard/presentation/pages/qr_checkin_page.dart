import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import '../../../auth/presentation/viewmodels/auth_viewmodel.dart';
import '../../../bookings/services/booking_service.dart';
import '../widgets/qr_logic.dart';
import '../widgets/qr_widgets.dart';
import 'qr_scanner_page.dart';

class QRCheckInPage extends StatefulWidget {
  /// [scan] y [registrarCheckIn] existen solo para tests: reemplazan la
  /// cámara y el registro en Firestore. En la app se dejan en null.
  final Future<Map<String, dynamic>?> Function(BuildContext context)? scan;
  final Future<Map<String, dynamic>> Function()? registrarCheckIn;

  const QRCheckInPage({super.key, this.scan, this.registrarCheckIn});

  @override
  State<QRCheckInPage> createState() => _QRCheckInPageState();
}

class _QRCheckInPageState extends State<QRCheckInPage> {
  // Se crean al usarlos (no al abrir la pantalla) para no exigir Firebase
  // inicializado solo por dibujarla.
  BookingService? _bookingServiceInstance;
  BookingService get _bookingService =>
      _bookingServiceInstance ??= BookingService();
  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  bool _processing = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DashColors.bg,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Column(
              children: [
                QrCheckInHeader(onBack: () => Navigator.maybePop(context)),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      18,
                      22,
                      18,
                      MediaQuery.paddingOf(context).bottom + 24,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const QrCheckInHero(),
                        const SizedBox(height: 16),
                        const QrRules(),
                        const SizedBox(height: 6),
                        // Botón de escaneo
                        DashButton(
                          label: 'Escanear código QR',
                          icon: Icons.qr_code_scanner_rounded,
                          height: 54,
                          fontSize: 19,
                          loading: _processing,
                          onPressed: _processing ? null : _scanQR,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _scanQR() async {
    // Navegar a la página del escáner
    final scan = widget.scan;
    final Map<String, dynamic>? result;
    if (scan != null) {
      result = await scan(context);
    } else {
      result = await Navigator.of(context).push<Map<String, dynamic>>(
        MaterialPageRoute(builder: (context) => const QRScannerPage()),
      );
    }

    // Si no hay resultado, el usuario canceló
    if (result == null || !mounted) return;

    // Verificar que sea del tipo correcto (acepta tanto el nuevo como el antiguo)
    if (!esQrDeCheckIn(result)) {
      _showErrorSheet(mensajeQrNoValidoParaCheckIn);
      return;
    }

    // Procesar el check-in
    await _processCheckIn();
  }

  /// Registra la asistencia del perfil activo (el alumno o el hijo que el
  /// apoderado eligió) con el servicio. Lee el ViewModel recién aquí para
  /// que la pantalla no exija Provider al abrirse (tests).
  Future<Map<String, dynamic>> _registrarCheckIn() async {
    final auth = context.read<AuthViewModel>();
    final perfilId = auth.perfilActivoId;
    if (perfilId == null) {
      throw Exception('Usuario no autenticado');
    }

    // Obtener datos del perfil desde Firestore
    final userDoc = await _firestore.collection('users').doc(perfilId).get();
    if (!userDoc.exists) {
      throw Exception('Usuario no encontrado');
    }

    final userData = userDoc.data()!;
    final userName = userData['name'] ?? auth.perfilActivoNombre;
    // Contacto: el correo del apoderado si el perfil es un hijo.
    final userEmail = userData['email'] ?? auth.perfilActivoEmail;

    // Procesar el check-in (nueva firma simplificada)
    return _bookingService.processQRCheckIn(
      userId: perfilId,
      userName: userName,
      userEmail: userEmail,
    );
  }

  Future<void> _processCheckIn() async {
    setState(() {
      _processing = true;
    });

    try {
      final result = await (widget.registrarCheckIn ?? _registrarCheckIn)();

      if (!mounted) return;
      setState(() {
        _processing = false;
      });

      // Mostrar resultado
      if (result['success'] == true) {
        _showSuccessSheet(result);
      } else {
        _showErrorSheet(result['message'] ?? 'Error desconocido');
      }
    } catch (e) {
      debugPrint('❌ Error al procesar check-in: $e');
      if (!mounted) return;
      setState(() {
        _processing = false;
      });
      _showErrorSheet('Error al procesar check-in: $e');
    }
  }

  void _showSuccessSheet(Map<String, dynamic> result) {
    final navigator = Navigator.of(context);
    showDashSheet<void>(
      context,
      isDismissible: false,
      builder: (ctx) => QrResultSheetBody(
        result: result,
        onClose: () {
          navigator.pop(); // Cerrar hoja
          navigator.pop(); // Volver al dashboard
        },
      ),
    );
  }

  void _showErrorSheet(String message) {
    showDashSheet<void>(
      context,
      builder: (ctx) =>
          QrErrorSheetBody(message: message, onClose: () => Navigator.pop(ctx)),
    );
  }
}
