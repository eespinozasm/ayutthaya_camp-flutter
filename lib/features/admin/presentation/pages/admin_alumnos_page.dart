import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import '../widgets/admin_alumnos_logic.dart';
import '../widgets/admin_alumnos_widgets.dart';
import 'admin_alumno_historial_page.dart';

class AdminAlumnosPage extends StatefulWidget {
  final VoidCallback onNavigateToPagos;

  /// Solo para tests; por defecto usa `FirebaseFirestore.instance`.
  final FirebaseFirestore? firestore;

  const AdminAlumnosPage({
    super.key,
    required this.onNavigateToPagos,
    this.firestore,
  });

  @override
  State<AdminAlumnosPage> createState() => _AdminAlumnosPageState();
}

class _AdminAlumnosPageState extends State<AdminAlumnosPage> {
  late final FirebaseFirestore _firestore;

  // Un único stream: recrearlo en cada build (p. ej. al teclear en el
  // buscador) re-suscribe y hace parpadear el estado de carga.
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _usersStream;

  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  AlumnosFilter _filter = AlumnosFilter.todos;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _firestore = widget.firestore ?? FirebaseFirestore.instance;
    _usersStream = _firestore.collection('users').snapshots();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Función para actualizar la lista
  Future<void> _refreshData() async {
    setState(() => _isRefreshing = true);

    // Esperar un momento para dar feedback visual
    await Future.delayed(const Duration(milliseconds: 500));

    if (!mounted) return;
    setState(() => _isRefreshing = false);

    // Mostrar mensaje de actualización
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.white, size: 20),
            SizedBox(width: 12),
            Text('Lista actualizada'),
          ],
        ),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 1),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DashColors.bg,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _usersStream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _stateScaffold(
                  child: AdminAlumnosEmptyState(
                    icon: Icons.error_outline_rounded,
                    title: 'No se pudo cargar',
                    message: 'Error: ${snapshot.error}',
                  ),
                );
              }

              if (!snapshot.hasData) {
                return _stateScaffold(
                  child: const Center(
                    child: CircularProgressIndicator(color: DashColors.orange),
                  ),
                );
              }

              // Solo estudiantes (sin admins), más recientes primero.
              final alumnos = buildAlumnos(
                snapshot.data!.docs.map((d) => MapEntry(d.id, d.data())),
              );
              final counts = countAlumnos(alumnos);
              final visibles = filterAlumnos(
                alumnos,
                filter: _filter,
                query: _query,
              );

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(subtitle: '${counts.total} en total'),
                  if (alumnos.isNotEmpty) ...[
                    AdminAlumnosSearchField(
                      controller: _searchController,
                      onChanged: (value) => setState(() => _query = value),
                    ),
                    AdminAlumnosFilterBar(
                      counts: counts,
                      selected: _filter,
                      onSelected: (f) => setState(() => _filter = f),
                    ),
                  ],
                  Expanded(child: _buildList(alumnos, visibles)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  /// Encabezado + contenido de carga/error.
  Widget _stateScaffold({required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _header(),
        Expanded(child: child),
      ],
    );
  }

  Widget _header({String? subtitle}) {
    return DashPageHeader(
      title: 'Alumnos',
      subtitle: subtitle,
      actions: [
        if (_isRefreshing)
          const SizedBox(
            key: ValueKey('admin-alumnos-refreshing'),
            width: 48,
            height: 48,
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: DashColors.orange,
                ),
              ),
            ),
          )
        else
          DashRoundButton(
            key: const ValueKey('admin-alumnos-refresh'),
            icon: Icons.refresh_rounded,
            tooltip: 'Actualizar',
            onTap: _refreshData,
          ),
      ],
    );
  }

  Widget _buildList(List<AlumnoItem> alumnos, List<AlumnoItem> visibles) {
    return RefreshIndicator(
      onRefresh: _refreshData,
      color: DashColors.orange,
      backgroundColor: DashColors.surface,
      child: visibles.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                alumnos.isEmpty
                    ? const AdminAlumnosEmptyState(
                        icon: Icons.people_outline_rounded,
                        title: 'No hay alumnos',
                        message: 'Cuando alguien se registre aparecerá aquí.',
                      )
                    : const AdminAlumnosEmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'Sin resultados',
                        message: 'Prueba con otro nombre o cambia el filtro.',
                      ),
              ],
            )
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                18,
                14,
                18,
                dashNavClearance(context, extra: 24),
              ),
              itemCount: visibles.length,
              itemBuilder: (context, i) {
                final item = visibles[i];
                return AdminAlumnoRow(
                  key: ValueKey('admin-alumno-row-${item.id}'),
                  item: item,
                  onTap: () => _openHistorial(item),
                  onVerPago: item.status == AlumnoStatus.pending
                      ? () => _goToPagosToActivate(item)
                      : null,
                );
              },
            ),
    );
  }

  /// Tocar una fila abre el historial de clases del alumno.
  void _openHistorial(AlumnoItem item) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AdminAlumnoHistorialPage(
          userId: item.id,
          userName: item.name,
          userEmail: item.subtitulo,
        ),
      ),
    );
  }

  void _goToPagosToActivate(AlumnoItem item) {
    final userName = item.dialogName;
    final email = item.email;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: DashColors.surface,
        title: const Row(
          children: [
            Icon(Icons.info_outline, color: DashColors.orange),
            SizedBox(width: 12),
            Flexible(
              child: Text(
                'Ir a Pagos',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'El usuario $userName ya ha enviado un pago.',
              style: const TextStyle(color: Colors.white, fontSize: 15),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: DashColors.orange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: DashColors.orange.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Para activar al usuario:',
                    style: TextStyle(
                      color: DashColors.orange,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '1. Ve a la pestaña "Pagos"\n2. Encuentra el pago de $userName\n3. Revisa el comprobante\n4. Aprueba o rechaza el pago',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              email,
              style: const TextStyle(
                color: Colors.white60,
                fontSize: 13,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: Colors.white70),
            ),
          ),
          ElevatedButton.icon(
            key: const ValueKey('admin-alumnos-dialog-ir-pagos'),
            onPressed: () {
              Navigator.pop(context);
              widget.onNavigateToPagos();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: DashColors.orange,
              foregroundColor: Colors.black,
            ),
            icon: const Icon(Icons.payment, size: 18),
            label: const Text('Ir a Pagos'),
          ),
        ],
      ),
    );
  }
}
