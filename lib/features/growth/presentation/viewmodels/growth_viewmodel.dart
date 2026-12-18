import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/services/ranking_service.dart';
import '../../domain/services/mission_service.dart';
import '../../domain/services/streak_service.dart';

/// Estado del tab Mi Camino. Todo se deriva client-side de los bookings
/// `attended` del usuario (enfoque A del spec): una query one-shot por
/// userId filtrando el status en memoria — igual que DashboardViewModel,
/// para no requerir un índice compuesto nuevo.
class GrowthViewModel extends ChangeNotifier {
  GrowthViewModel({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  bool loading = false;
  String? error;

  /// uid cuyo estado está cargado. Permite detectar cambio de cuenta
  /// (el ViewModel vive todo el ciclo de la app vía MultiProvider).
  String? uidCargado;

  int clasesTotales = 0;
  MuayThaiRank rango = RankingService.rangoPorIndice(0);
  MuayThaiRank? siguienteRango;
  int progresoEnDivision = 0;
  int clasesParaSiguiente = RankingService.clasesPorDivision;
  int rachaSemanas = 0;
  List<Mission> misiones = const [];
  int misionesHistoricas = 0;

  /// Rango nuevo aún no celebrado (rango.index > lastSeenRankIndex).
  /// La página muestra el overlay una vez y llama [confirmarRankUpVisto].
  MuayThaiRank? rankUpPendiente;

  Future<void> cargar(String uid) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final snapshot = await _firestore
          .collection('bookings')
          .where('userId', isEqualTo: uid)
          .get();

      final fechasAsistidas = <DateTime>[
        for (final doc in snapshot.docs)
          if (doc.data()['status'] == 'attended' &&
              doc.data()['classDate'] is Timestamp)
            (doc.data()['classDate'] as Timestamp).toDate(),
      ];

      clasesTotales = fechasAsistidas.length;
      rango = RankingService.rangoDesdeClases(clasesTotales);
      siguienteRango = RankingService.siguienteRango(clasesTotales);
      progresoEnDivision = RankingService.progresoEnDivision(clasesTotales);
      clasesParaSiguiente = RankingService.clasesParaSiguienteRango(
        clasesTotales,
      );
      rachaSemanas = StreakService.rachaSemanas(fechasAsistidas);
      misiones = MissionService.misionesDeLaSemana(fechasAsistidas);
      misionesHistoricas = MissionService.misionesHistoricas(fechasAsistidas);

      final userDoc = await _firestore.collection('users').doc(uid).get();
      final lastSeen = (userDoc.data()?['lastSeenRankIndex'] as num?)?.toInt();
      // Sin campo (debut de la feature): se celebra el rango actual una vez,
      // siempre que haya al menos una clase.
      final umbralVisto = lastSeen ?? -1;
      rankUpPendiente = (clasesTotales > 0 && rango.index > umbralVisto)
          ? rango
          : null;

      uidCargado = uid;
    } catch (e) {
      debugPrint('❌ GrowthViewModel.cargar: $e');
      error = 'No pudimos cargar tu camino. Revisa tu conexión.';
    }
    loading = false;
    notifyListeners();
  }

  /// Persiste que el usuario ya vio su rango actual. Si la escritura falla,
  /// el overlay podría repetirse en la próxima apertura: aceptable (spec).
  Future<void> confirmarRankUpVisto() async {
    final uid = uidCargado;
    rankUpPendiente = null;
    notifyListeners();
    if (uid == null) return;
    try {
      await _firestore.collection('users').doc(uid).set({
        'lastSeenRankIndex': rango.index,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('⚠️ No se pudo guardar lastSeenRankIndex: $e');
    }
  }
}
