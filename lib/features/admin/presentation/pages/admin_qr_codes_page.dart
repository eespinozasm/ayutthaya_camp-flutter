import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/schedules/models/class_schedule.dart';

import '../widgets/admin_perfil_common.dart';
import '../widgets/admin_qr_logic.dart';
import '../widgets/admin_qr_widgets.dart';

/// Código QR permanente del gimnasio para el check-in de los alumnos.
class AdminQRCodesPage extends StatefulWidget {
  /// Solo para tests; por defecto usa `FirebaseFirestore.instance`.
  final FirebaseFirestore? firestore;

  const AdminQRCodesPage({super.key, this.firestore});

  @override
  State<AdminQRCodesPage> createState() => _AdminQRCodesPageState();
}

class _AdminQRCodesPageState extends State<AdminQRCodesPage> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _horariosStream;

  @override
  void initState() {
    super.initState();
    final firestore = widget.firestore ?? FirebaseFirestore.instance;
    _horariosStream = firestore
        .collection('class_schedules')
        .where('active', isEqualTo: true)
        .orderBy('displayOrder')
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DashColors.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AdminPushedHeader(
                  title: 'Código QR',
                  subtitle: 'Check-in del gimnasio',
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AdminQrCard(
                          onFullScreen: () => showAdminQrFullScreen(context),
                          onPrint: () => showAdminQrPrintSheet(context),
                        ),
                        _clasesDeHoy(),
                        const SizedBox(height: 14),
                        const AdminQrRuleNote(),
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

  /// "Clases de hoy": misma consulta y misma regla de feriados que antes.
  Widget _clasesDeHoy() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _horariosStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.only(top: 24),
            child: Center(
              child: CircularProgressIndicator(color: DashColors.orange),
            ),
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const SizedBox.shrink();
        }

        final hoy = DateTime.now();
        final clases = adminQrClasesDeHoy(
          snapshot.data!.docs.map((doc) => ClassSchedule.fromFirestore(doc)),
          hoy,
        );
        if (clases.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DashSectionHeader(
              'Clases de hoy',
              padding: const EdgeInsets.fromLTRB(2, 20, 2, 10),
              trailing: Text(
                adminQrFechaCorta(hoy),
                style: TextStyle(fontSize: 13, color: DashColors.muted),
              ),
            ),
            AdminQrClassChips(clases: clases),
          ],
        );
      },
    );
  }
}
