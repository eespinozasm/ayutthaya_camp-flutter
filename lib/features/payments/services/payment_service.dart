import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import '../models/payment.dart';

/// Llama a una Cloud Function de pagos y devuelve su respuesta.
typedef LlamarFuncion =
    Future<Map<String, dynamic>> Function(
      String nombre,
      Map<String, dynamic> datos,
    );

/// Pagos. La app solo lee: crear, aprobar, rechazar, registrar y anular lo
/// hace el servidor (functions/src/functions/payments.ts).
class PaymentService {
  final FirebaseFirestore? _firestoreInyectado;
  final LlamarFuncion _llamar;

  PaymentService({FirebaseFirestore? firestore, LlamarFuncion? llamar})
    : _firestoreInyectado = firestore,
      _llamar = llamar ?? _llamarReal;

  FirebaseFirestore get _firestore =>
      _firestoreInyectado ?? FirebaseFirestore.instance;

  // Formatos de archivo permitidos para comprobantes
  static const List<String> allowedExtensions = ['jpg', 'jpeg', 'png', 'pdf'];

  static Future<Map<String, dynamic>> _llamarReal(
    String nombre,
    Map<String, dynamic> datos,
  ) async {
    try {
      final respuesta = await FirebaseFunctions.instance
          .httpsCallable(nombre)
          .call<Object?>(datos);
      return Map<String, dynamic>.from(respuesta.data as Map);
    } on FirebaseFunctionsException catch (e) {
      debugPrint('❌ $nombre: ${e.code} ${e.message}');
      const sinConexion = {'unavailable', 'deadline-exceeded'};
      throw Exception(
        sinConexion.contains(e.code)
            ? 'No hay conexión. Inténtalo de nuevo.'
            : e.message ?? 'No se pudo guardar el pago. Inténtalo de nuevo.',
      );
    }
  }

  /// Informa un pago del alumno, que queda pendiente de revisión.
  Future<void> createPayment({
    required String userId,
    required PaymentType type,
    required PaymentMethod method,
    required String planId,
    required DateTime paymentDate,
    File? receiptFile,
    Uint8List? receiptBytes,
    String? receiptFileName,
  }) async {
    final url = method == PaymentMethod.transfer
        ? await _uploadReceiptToStorage(
            userId: userId,
            receiptFile: receiptFile,
            receiptBytes: receiptBytes,
            receiptFileName: receiptFileName,
          )
        : '';
    await _llamar('requestPayment', {
      'planId': planId,
      'method': method.name,
      'enrollment': type == PaymentType.enrollment,
      'paymentDateMs': paymentDate.millisecondsSinceEpoch,
      'receiptUrl': url,
    });
  }

  /// Id para [registerPayment]: con el mismo id, reintentar no cobra dos
  /// veces.
  String nuevoId() => _firestore.collection('payments').doc().id;

  /// Registra un pago que un dueño ya recibió y activa al alumno.
  Future<void> registerPayment({
    required String requestId,
    required String userId,
    required String planId,
    required PaymentMethod method,
    required bool conMatricula,
  }) => _llamar('registerPayment', {
    'requestId': requestId,
    'userId': userId,
    'planId': planId,
    'method': method.name,
    'enrollment': conMatricula,
  });

  Future<void> approvePayment(String paymentId) =>
      _llamar('reviewPayment', {'paymentId': paymentId, 'approve': true});

  Future<void> rejectPayment(String paymentId, String reason) => _llamar(
    'reviewPayment',
    {'paymentId': paymentId, 'approve': false, 'reason': reason},
  );

  /// Anula un pago aprobado y deja la membresía como estaba antes.
  Future<void> voidPayment(String paymentId, String reason) =>
      _llamar('voidPayment', {'paymentId': paymentId, 'reason': reason});

  /// Obtener pagos del usuario
  Stream<List<Payment>> getUserPayments(String userId) => _pagos(
    _firestore.collection('payments').where('userId', isEqualTo: userId),
  );

  /// Pagos en cualquiera de esos estados (admin)
  Stream<List<Payment>> getPaymentsByStatus(List<PaymentStatus> estados) =>
      _pagos(
        _firestore
            .collection('payments')
            .where('status', whereIn: [for (final e in estados) e.name]),
      );

  Stream<List<Payment>> _pagos(Query<Map<String, dynamic>> consulta) => consulta
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(Payment.fromFirestore).toList());

  /// Subir comprobante a Firebase Storage
  Future<String> _uploadReceiptToStorage({
    required String userId,
    File? receiptFile,
    Uint8List? receiptBytes,
    String? receiptFileName,
  }) async {
    final nombre = receiptFile != null
        ? path.basename(receiptFile.path)
        : receiptFileName;
    if (nombre == null || (receiptFile == null && receiptBytes == null)) {
      throw Exception('Adjunta el comprobante de la transferencia.');
    }
    final extension = path.extension(nombre).toLowerCase().replaceAll('.', '');
    if (!allowedExtensions.contains(extension)) {
      throw Exception(
        'Formato de archivo no permitido. Solo se aceptan: '
        '${allowedExtensions.join(", ").toUpperCase()}',
      );
    }

    try {
      final marca = DateTime.now().millisecondsSinceEpoch;
      final referencia = FirebaseStorage.instance.ref().child(
        'receipts/$userId/${marca}_$nombre',
      );
      // Las reglas de Storage exigen el tipo de contenido.
      final metadata = SettableMetadata(contentType: _contentType(extension));
      final subida = receiptFile != null
          ? await referencia.putFile(receiptFile, metadata)
          : await referencia.putData(receiptBytes!, metadata);
      return await subida.ref.getDownloadURL();
    } catch (e, stackTrace) {
      debugPrint('❌ ERROR subiendo comprobante a Storage: $e');
      debugPrint('StackTrace: $stackTrace');
      throw Exception('No se pudo subir el comprobante. Inténtalo de nuevo.');
    }
  }

  String _contentType(String extension) => switch (extension) {
    'png' => 'image/png',
    'pdf' => 'application/pdf',
    _ => 'image/jpeg',
  };
}
