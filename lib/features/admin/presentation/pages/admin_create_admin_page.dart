import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/utils/validators.dart';

import '../widgets/admin_create_logic.dart';
import '../widgets/admin_create_widgets.dart';
import '../widgets/admin_perfil_common.dart';

/// Llama a la Cloud Function `createAdminUser` y devuelve la contraseña
/// temporal generada. Se puede reemplazar en tests.
typedef AdminCreateCall =
    Future<String> Function({
      required String nombre,
      required String apellido,
      required String email,
      required String schoolId,
    });

Future<String> _crearAdminEnBackend({
  required String nombre,
  required String apellido,
  required String email,
  required String schoolId,
}) async {
  final callable = FirebaseFunctions.instance.httpsCallable('createAdminUser');
  final result = await callable.call<Map<String, dynamic>>({
    'nombre': nombre,
    'apellido': apellido,
    'email': email,
    'schoolId': schoolId,
  });
  return result.data['tempPassword'] as String;
}

/// Formulario para crear cuentas de administrador.
///
/// La cuenta se crea vía Cloud Function (Admin SDK) para no cerrar la
/// sesión del admin actual. El backend genera una contraseña temporal que
/// se muestra UNA sola vez; el nuevo admin debe cambiarla en su primer login.
class AdminCreateAdminPage extends StatefulWidget {
  /// Solo para tests; por defecto usa `FirebaseFirestore.instance`.
  final FirebaseFirestore? firestore;

  /// Solo para tests; por defecto llama a la Cloud Function.
  final AdminCreateCall? crearAdmin;

  const AdminCreateAdminPage({super.key, this.firestore, this.crearAdmin});

  @override
  State<AdminCreateAdminPage> createState() => _AdminCreateAdminPageState();
}

class _AdminCreateAdminPageState extends State<AdminCreateAdminPage> {
  final _formKey = GlobalKey<FormState>();
  final _nombreCtrl = TextEditingController();
  final _apellidoCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();

  bool _creating = false;
  bool _loadingSchools = true;
  List<AdminSchool> _schools = [];
  String? _selectedSchoolId;

  @override
  void initState() {
    super.initState();
    _loadSchools();
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _apellidoCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  void _mostrarError(String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje), backgroundColor: DashColors.red),
    );
  }

  Future<void> _loadSchools() async {
    try {
      final firestore = widget.firestore ?? FirebaseFirestore.instance;
      final snapshot = await firestore.collection('schools').get();
      if (!mounted) return;
      setState(() {
        _schools = adminCreateSchoolsFrom(
          snapshot.docs.map((doc) => MapEntry(doc.id, doc.data())),
        );
        _selectedSchoolId = _schools.isNotEmpty ? _schools.first.id : null;
        _loadingSchools = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loadingSchools = false);
        _mostrarError('No se pudieron cargar las escuelas');
      }
    }
  }

  Future<void> _onCreate() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    if (_selectedSchoolId == null) {
      _mostrarError('Selecciona una escuela');
      return;
    }

    setState(() => _creating = true);
    try {
      final email = Validators.normalizeEmail(_emailCtrl.text);
      final crear = widget.crearAdmin ?? _crearAdminEnBackend;
      final tempPassword = await crear(
        nombre: _nombreCtrl.text.trim(),
        apellido: _apellidoCtrl.text.trim(),
        email: email,
        schoolId: _selectedSchoolId!,
      );

      if (!mounted) return;
      // La cuenta ya está creada: el botón deja de mostrar "Creando…" detrás
      // de la hoja con la contraseña.
      setState(() => _creating = false);
      await showAdminCreatePasswordSheet(
        context,
        email: Validators.normalizeEmail(_emailCtrl.text),
        tempPassword: tempPassword,
      );

      if (mounted) {
        _formKey.currentState!.reset();
        _nombreCtrl.clear();
        _apellidoCtrl.clear();
        _emailCtrl.clear();
      }
    } on FirebaseFunctionsException catch (e) {
      if (mounted) _mostrarError(adminCreateErrorMessage(e));
    } catch (e) {
      if (mounted) _mostrarError(adminCreateGenericError);
    } finally {
      if (mounted) setState(() => _creating = false);
    }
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
                  title: 'Crear admin',
                  subtitle: 'Nueva cuenta de administrador',
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
                    child: Form(
                      key: _formKey,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const AdminCreateInfoBanner(),
                          const SizedBox(height: 18),
                          DashTextField(
                            controller: _nombreCtrl,
                            label: 'Nombre',
                            icon: Icons.person_outline,
                            validator: Validators.validateName,
                            textInputAction: TextInputAction.next,
                          ),
                          const SizedBox(height: 12),
                          DashTextField(
                            controller: _apellidoCtrl,
                            label: 'Apellido',
                            icon: Icons.badge_outlined,
                            validator: Validators.validateName,
                            textInputAction: TextInputAction.next,
                          ),
                          const SizedBox(height: 12),
                          DashTextField(
                            controller: _emailCtrl,
                            label: 'Correo',
                            hint: 'correo@ejemplo.com',
                            icon: Icons.email_outlined,
                            keyboardType: TextInputType.emailAddress,
                            validator: Validators.validateEmail,
                            textInputAction: TextInputAction.done,
                          ),
                          const SizedBox(height: 12),
                          if (_loadingSchools)
                            const Center(
                              child: Padding(
                                padding: EdgeInsets.all(12),
                                child: CircularProgressIndicator(
                                  color: DashColors.orange,
                                ),
                              ),
                            )
                          else
                            AdminCreateSchoolField(
                              schools: _schools,
                              value: _selectedSchoolId,
                              enabled: !_creating,
                              onChanged: (v) =>
                                  setState(() => _selectedSchoolId = v),
                            ),
                          const SizedBox(height: 22),
                          AdminFitButton(
                            label: _creating
                                ? 'Creando…'
                                : 'Crear administrador',
                            icon: Icons.person_add_alt_1,
                            height: 54,
                            fontSize: 19,
                            loading: _creating,
                            onPressed: _loadingSchools ? null : _onCreate,
                          ),
                        ],
                      ),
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
}
