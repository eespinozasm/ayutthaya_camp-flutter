import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/plan.dart';

class PlanService {
  final FirebaseFirestore _firestore;

  PlanService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  // Nombre de la colección de escuelas
  static const String schoolsCollection = 'schools';
  // ID de tu escuela
  static const String schoolId = 'ayutthaya-camp';

  /// Los mismos planes que usa el servidor para cobrar.
  CollectionReference<Map<String, dynamic>> get _planes =>
      _firestore.collection('plans');

  /// Obtener todos los planes activos
  Stream<List<Plan>> getActivePlans() => _planes.snapshots().map(
    (snapshot) =>
        snapshot.docs.map(Plan.fromFirestore).where((p) => p.active).toList()
          ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder)),
  );

  /// Obtener todos los planes (admin)
  Stream<List<Plan>> getAllPlans() => _planes
      .orderBy('displayOrder')
      .snapshots()
      .map((snapshot) => snapshot.docs.map(Plan.fromFirestore).toList());

  /// Obtener un plan por ID
  Future<Plan?> getPlanById(String planId) async {
    try {
      final doc = await _planes.doc(planId).get();
      return doc.exists ? Plan.fromFirestore(doc) : null;
    } catch (e) {
      throw Exception('Error al obtener plan: $e');
    }
  }

  /// Crear un plan (admin)
  Future<String> createPlan(Plan plan) async {
    try {
      return (await _planes.add(plan.toMap())).id;
    } catch (e) {
      throw Exception('Error al crear plan: $e');
    }
  }

  /// Actualizar un plan (admin)
  Future<void> updatePlan(String planId, Map<String, dynamic> data) async {
    try {
      await _planes.doc(planId).update({
        ...data,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Error al actualizar plan: $e');
    }
  }

  /// Eliminar un plan (admin) - soft delete
  Future<void> deletePlan(String planId) async {
    try {
      await _planes.doc(planId).update({
        'active': false,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Error al eliminar plan: $e');
    }
  }

  /// Obtener el precio de matrícula de la escuela
  Future<double> getRegistrationPrice() async {
    try {
      debugPrint(
        'PlanService.getRegistrationPrice - collection: $schoolsCollection, schoolId: $schoolId',
      );

      final doc = await _firestore
          .collection(schoolsCollection)
          .doc(schoolId)
          .get();

      if (!doc.exists) {
        debugPrint('ERROR: Documento de escuela no existe');
        throw Exception('Escuela no encontrada');
      }

      final data = doc.data();
      debugPrint('Datos de escuela: $data');

      if (data == null || !data.containsKey('registrationPrice')) {
        debugPrint('ERROR: Campo registrationPrice no existe');
        throw Exception('Precio de matrícula no configurado');
      }

      final price = (data['registrationPrice'] as num).toDouble();
      debugPrint('Precio de matrícula: \$$price');

      return price;
    } catch (e) {
      debugPrint('ERROR en getRegistrationPrice: $e');
      throw Exception('Error al obtener precio de matrícula: $e');
    }
  }
}
