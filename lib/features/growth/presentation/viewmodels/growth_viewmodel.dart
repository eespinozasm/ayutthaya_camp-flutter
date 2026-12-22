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

  /// uid cuyo estado está cargado; es el destino de escritura de
  /// [confirmarRankUpVisto]. No detecta por sí solo el cambio de cuenta:
  /// eso lo resuelve el contador de generación de [cargar].
  String? uidCargado;

  /// Invalida respuestas en vuelo cuando llega una carga más nueva
  /// (cambio de cuenta o pull-to-refresh solapado).
  int _generacion = 0;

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
    final gen = ++_generacion;
    loading = true;
    error = null;
    notifyListeners();
    try {
      // Ambas lecturas primero: el estado solo se toca cuando las dos
      // llegaron bien, para no dejar stats nuevas con rank-up viejo si
      // la segunda falla.
      final snapshot = await _firestore
          .collection('bookings')
          .where('userId', isEqualTo: uid)
          .get();
      if (gen != _generacion) return;
      final userDoc = await _firestore.collection('users').doc(uid).get();
      if (gen != _generacion) return;

      final fechasAsistidas = <DateTime>[
        for (final doc in snapshot.docs)
          if (doc.data()['status'] == 'attended' &&
              doc.data()['classDate'] is Timestamp)
            (doc.data()['classDate'] as Timestamp).toDate(),
      ];

      final total = fechasAsistidas.length;
      final rangoNuevo = RankingService.rangoDesdeClases(total);
      final lastSeen = (userDoc.data()?['lastSeenRankIndex'] as num?)?.toInt();
      // Sin campo (debut de la feature): se celebra el rango actual una vez,
      // siempre que haya al menos una clase.
      final umbralVisto = lastSeen ?? -1;

      clasesTotales = total;
      rango = rangoNuevo;
      siguienteRango = RankingService.siguienteRango(total);
      progresoEnDivision = RankingService.progresoEnDivision(total);
      clasesParaSiguiente = RankingService.clasesParaSiguienteRango(total);
      rachaSemanas = StreakService.rachaSemanas(fechasAsistidas);
      misiones = MissionService.misionesDeLaSemana(fechasAsistidas);
      misionesHistoricas = MissionService.misionesHistoricas(fechasAsistidas);
      rankUpPendiente = (total > 0 && rangoNuevo.index > umbralVisto)
          ? rangoNuevo
          : null;
      uidCargado = uid;
    } catch (e) {
      if (gen != _generacion) return;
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
