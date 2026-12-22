import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'onboarding_tours.dart';

/// Recuerda quién ya vio cada recorrido, en `users/{uid}.onboarding.{tour}`.
/// El teléfono guarda una copia para no consultarlo cada vez que se abre.
class OnboardingService {
  final FirebaseFirestore _firestore;

  OnboardingService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  static String _clave(String uid, OnboardingTour tour) =>
      'recorrido_${tour.name}_$uid';

  Future<bool> yaVisto(String uid, OnboardingTour tour) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_clave(uid, tour)) ?? false) return true;

      // Del servidor: recién iniciada la sesión la caché puede tener el doc
      // incompleto.
      final doc = await _firestore
          .collection('users')
          .doc(uid)
          .get(const GetOptions(source: Source.server));
      final onboarding = doc.data()?['onboarding'];
      final visto = onboarding is Map && onboarding[tour.name] != null;
      if (visto) await prefs.setBool(_clave(uid, tour), true);
      return visto;
    } catch (e) {
      // Sin conexión no se sabe: mejor mostrarlo otro día que repetirlo.
      debugPrint('⚠️ No se pudo saber si ya vio el recorrido: $e');
      return true;
    }
  }

  Future<void> marcarVisto(
    String uid,
    OnboardingTour tour, {
    required bool saltado,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_clave(uid, tour), true);
      await _firestore.collection('users').doc(uid).update({
        'onboarding.${tour.name}': {
          'vistoEn': FieldValue.serverTimestamp(),
          'saltado': saltado,
        },
      });
    } catch (e) {
      debugPrint('⚠️ No se pudo guardar que vio el recorrido: $e');
    }
  }
}
