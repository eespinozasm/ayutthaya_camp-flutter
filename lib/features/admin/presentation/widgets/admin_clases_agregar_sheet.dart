import 'package:flutter/material.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';

import 'admin_alumnos_logic.dart';
import 'admin_alumnos_widgets.dart';

/// Hoja para agregar a la clase a un alumno registrado que fue sin reservar.
/// Devuelve el alumno elegido, o null si se cierra.
Future<AlumnoItem?> showAdminAgregarAlumnoSheet(
  BuildContext context, {
  required String hora,
  required Future<List<AlumnoItem>> alumnos,
}) => showDashSheet<AlumnoItem>(
  context,
  builder: (_) => AdminAgregarAlumnoBody(hora: hora, alumnos: alumnos),
);

class AdminAgregarAlumnoBody extends StatefulWidget {
  final String hora;
  final Future<List<AlumnoItem>> alumnos;

  const AdminAgregarAlumnoBody({
    super.key,
    required this.hora,
    required this.alumnos,
  });

  @override
  State<AdminAgregarAlumnoBody> createState() => _AdminAgregarAlumnoBodyState();
}

class _AdminAgregarAlumnoBodyState extends State<AdminAgregarAlumnoBody> {
  final _busqueda = TextEditingController();

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'AGREGAR ALUMNO',
          style: dashDisplay(size: 28, letterSpacing: 0.8),
        ),
        const SizedBox(height: 4),
        Text(
          'Quedará como asistido en la clase de las ${widget.hora}.',
          style: TextStyle(fontSize: 14, color: DashColors.muted),
        ),
        AdminAlumnosSearchField(
          controller: _busqueda,
          onChanged: (_) => setState(() {}),
          margin: const EdgeInsets.only(top: 16, bottom: 12),
        ),
        SizedBox(
          height: 320,
          child: FutureBuilder<List<AlumnoItem>>(
            future: widget.alumnos,
            builder: (context, snap) {
              if (snap.hasError) {
                debugPrint('❌ Error cargando alumnos: ${snap.error}');
                return const _Aviso('No pudimos cargar los alumnos.');
              }
              if (!snap.hasData) {
                return const Center(
                  child: CircularProgressIndicator(color: DashColors.orange),
                );
              }
              final visibles = filterAlumnos(snap.data!, query: _busqueda.text);
              if (visibles.isEmpty) {
                return const _Aviso('No hay alumnos con ese nombre o correo.');
              }
              return ListView.builder(
                padding: EdgeInsets.zero,
                itemCount: visibles.length,
                itemBuilder: (context, i) => _FilaAlumno(
                  alumno: visibles[i],
                  onTap: () => Navigator.of(context).pop(visibles[i]),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Aviso extends StatelessWidget {
  final String texto;

  const _Aviso(this.texto);

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      texto,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 14, color: DashColors.muted),
    ),
  );
}

class _FilaAlumno extends StatelessWidget {
  final AlumnoItem alumno;
  final VoidCallback onTap;

  const _FilaAlumno({required this.alumno, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DashCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    alumno.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    alumno.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: DashColors.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            const Icon(Icons.add_rounded, size: 22, color: DashColors.orange),
          ],
        ),
      ),
    );
  }
}
