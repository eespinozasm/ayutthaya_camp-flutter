import 'package:cloud_firestore/cloud_firestore.dart';

enum PaymentType {
  enrollment, // Matrícula
  monthly, // Mensualidad
}

enum PaymentStatus {
  pending, // Pendiente de aprobación
  approved, // Aprobado
  rejected, // Rechazado
  failed, // Fallido (error al procesar)
  voided, // Anulado por un dueño después de aprobado
}

/// Medio de pago. Efectivo, transferencia y tarjeta los confirma un dueño.
enum PaymentMethod {
  transfer('Transferencia'),
  cash('Efectivo'),
  pos('Tarjeta'),
  webpay('Webpay');

  final String etiqueta;

  const PaymentMethod(this.etiqueta);

  static PaymentMethod? desde(Object? nombre) {
    for (final metodo in values) {
      if (metodo.name == nombre) return metodo;
    }
    return null;
  }
}

class Payment {
  final String? id;
  final String userId;
  final String userName;
  final String userEmail;
  final PaymentType type;

  /// Null en los pagos anteriores a que existiera el medio de pago.
  final PaymentMethod? method;
  final double amount;
  final String plan;
  // Para pagos de matrícula: nombre del plan mensual elegido al momento de
  // pagar la matrícula, que parte junto con ella. Null para pagos mensuales
  // o matrículas viejas creadas antes de este campo.
  final String? enrollmentPlan;
  final DateTime paymentDate;

  /// Vacío si el medio no lleva comprobante (efectivo, tarjeta).
  final String receiptUrl;
  final PaymentStatus status;
  final String? rejectionReason;
  final String? reviewedBy;
  final String? reviewedByName;
  final DateTime? reviewedAt;

  /// Hasta cuándo dejó activo al alumno.
  final DateTime? periodEnd;
  final String? voidReason;
  final String? voidedByName;
  final DateTime? voidedAt;
  final DateTime createdAt;

  Payment({
    this.id,
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.type,
    this.method,
    required this.amount,
    required this.plan,
    this.enrollmentPlan,
    required this.paymentDate,
    required this.receiptUrl,
    this.status = PaymentStatus.pending,
    this.rejectionReason,
    this.reviewedBy,
    this.reviewedByName,
    this.reviewedAt,
    this.periodEnd,
    this.voidReason,
    this.voidedByName,
    this.voidedAt,
    required this.createdAt,
  });

  bool get tieneComprobante => receiptUrl.isNotEmpty;

  /// Los aprobados antes del sistema actual no guardaron cómo deshacerlos.
  bool get sePuedeAnular =>
      status == PaymentStatus.approved && periodEnd != null;

  // Convert to Map for Firestore
  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userName': userName,
      'userEmail': userEmail,
      'type': type.name,
      'method': method?.name,
      'amount': amount,
      'plan': plan,
      'enrollmentPlan': enrollmentPlan,
      'paymentDate': Timestamp.fromDate(paymentDate),
      'receiptUrl': receiptUrl,
      'status': status.name,
      'rejectionReason': rejectionReason,
      'reviewedBy': reviewedBy,
      'reviewedAt': reviewedAt != null ? Timestamp.fromDate(reviewedAt!) : null,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  // Create from Firestore document
  factory Payment.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    DateTime? fecha(String campo) => (data[campo] as Timestamp?)?.toDate();

    return Payment(
      id: doc.id,
      userId: data['userId'] ?? '',
      userName: data['userName'] ?? '',
      userEmail: data['userEmail'] ?? '',
      type: PaymentType.values.firstWhere(
        (e) => e.name == data['type'],
        orElse: () => PaymentType.monthly,
      ),
      method: PaymentMethod.desde(data['method']),
      amount: (data['amount'] ?? 0).toDouble(),
      plan: data['plan'] ?? 'Mensual',
      enrollmentPlan: data['enrollmentPlan'] as String?,
      paymentDate: (data['paymentDate'] as Timestamp).toDate(),
      receiptUrl: data['receiptUrl'] ?? '',
      status: PaymentStatus.values.firstWhere(
        (e) => e.name == data['status'],
        orElse: () => PaymentStatus.pending,
      ),
      rejectionReason: data['rejectionReason'],
      reviewedBy: data['reviewedBy'],
      reviewedByName: data['reviewedByName'],
      reviewedAt: fecha('reviewedAt'),
      periodEnd: fecha('periodEnd'),
      voidReason: data['voidReason'],
      voidedByName: data['voidedByName'],
      voidedAt: fecha('voidedAt'),
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
  }
}
