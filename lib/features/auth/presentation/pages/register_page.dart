// lib/features/auth/presentation/pages/register_page.dart
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ayutthaya_camp/core/config/app_constants.dart';
import 'package:ayutthaya_camp/core/services/auth_email_service.dart';
import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/utils/validators.dart';
import '../widgets/auth_form_utils.dart';
import '../widgets/auth_logic.dart';
import '../widgets/auth_password_requirements.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/auth_school_selector.dart';
import '../widgets/auth_widgets.dart';
import '../widgets/sexo_selector.dart';
import '../../../schedules/models/publico_clase.dart';

// El modelo School vive junto al selector de escuela; se reexporta para no
// cambiar quién lo importaba desde aquí.
export '../widgets/auth_school_selector.dart' show School;

class RegisterPage extends StatefulWidget {
  /// Firestore a usar (por defecto la instancia real). Solo se inyecta en
  /// tests.
  @visibleForTesting
  final FirebaseFirestore? firestore;

  const RegisterPage({super.key, this.firestore});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();

  FirebaseFirestore get _db => widget.firestore ?? FirebaseFirestore.instance;

  final _nombreCtrl = TextEditingController();
  final _apellidoCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _repeatEmailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _repeatPassCtrl = TextEditingController();
  SexoAlumno? _sexo;

  // Keys por campo, en orden de aparición: permiten hacer scroll
  // al primer campo inválido al presionar CREAR CUENTA. Cada key envuelve a
  // su DashTextField y [findFormFieldState] llega al FormField interno.
  final _nombreKey = GlobalKey();
  final _apellidoKey = GlobalKey();
  final _emailKey = GlobalKey();
  final _repeatEmailKey = GlobalKey();
  final _sexoKey = GlobalKey();
  final _passKey = GlobalKey();
  final _repeatPassKey = GlobalKey();

  late final List<GlobalKey> _orderedFieldKeys = [
    _nombreKey,
    _apellidoKey,
    _emailKey,
    _repeatEmailKey,
    _sexoKey,
    _passKey,
    _repeatPassKey,
  ];

  bool _loading = false;
  bool _loadingSchools = true;
  bool _obscurePassword = true;
  bool _obscureRepeatPassword = true;
  List<School> _schools = [];
  School? _selectedSchool;
  String? _errorSchools;

  @override
  void initState() {
    super.initState();
    _setupAuthPersistence();
    _cargarSchools();
  }

  Future<void> _setupAuthPersistence() async {
    // En Web puedes ajustar la persistencia para evitar sesiones pegadas post-registro
    if (kIsWeb) {
      try {
        await FirebaseAuth.instance.setPersistence(Persistence.SESSION);
      } catch (_) {
        // Ignorar si no está soportado
      }
    }
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _apellidoCtrl.dispose();
    _emailCtrl.dispose();
    _repeatEmailCtrl.dispose();
    _passCtrl.dispose();
    _repeatPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarSchools() async {
    setState(() {
      _loadingSchools = true;
      _errorSchools = null;
    });
    try {
      debugPrint('📚 Cargando escuelas desde Firestore...');
      final snapshot = await _db.collection('schools').get();
      debugPrint('✅ Snapshot recibido: ${snapshot.docs.length} documentos');

      final items = snapshot.docs.map((doc) {
        debugPrint('  - School ID: ${doc.id}, data: ${doc.data()}');
        return School.fromFirestore(doc);
      }).toList();

      debugPrint('📊 Total escuelas cargadas: ${items.length}');

      setState(() {
        _schools = items;
        _selectedSchool = items.isNotEmpty ? items.first : null;
      });
    } catch (e, stackTrace) {
      debugPrint('❌ Error cargando escuelas: $e');
      debugPrint('Stack trace: $stackTrace');
      setState(() => _errorSchools = 'No se pudieron cargar las escuelas: $e');
    } finally {
      if (mounted) setState(() => _loadingSchools = false);
    }
  }

  Future<void> _createDemoSchools() async {
    setState(() => _loadingSchools = true);
    try {
      debugPrint('🏫 Creando escuelas de ejemplo...');

      final schools = [
        {'name': 'Ayutthaya Camp Centro', 'active': true},
        {'name': 'Ayutthaya Camp Norte', 'active': true},
        {'name': 'Ayutthaya Camp Sur', 'active': true},
      ];

      for (var school in schools) {
        await _db.collection('schools').add({
          ...school,
          'createdAt': FieldValue.serverTimestamp(),
        });
        debugPrint('  ✅ Creada: ${school['name']}');
      }

      debugPrint('🎉 Escuelas creadas exitosamente');

      // Recargar escuelas
      await _cargarSchools();

      if (mounted) {
        showAuthSnack(
          context,
          'Escuelas creadas exitosamente',
          kind: AuthSnackKind.success,
        );
      }
    } catch (e) {
      debugPrint('❌ Error creando escuelas: $e');
      if (mounted) {
        showAuthSnack(context, 'Error creando escuelas: $e');
      }
    } finally {
      if (mounted) setState(() => _loadingSchools = false);
    }
  }

  void _scrollToFirstInvalidField() {
    for (final key in _orderedFieldKeys) {
      if (findFormFieldState(key.currentContext)?.hasError ?? false) {
        final ctx = key.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeInOut,
            alignment: 0.15,
          );
        }
        return;
      }
    }
  }

  Future<void> _onRegister() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) {
      _scrollToFirstInvalidField();
      return;
    }
    if (_selectedSchool == null) {
      showAuthSnack(context, 'Selecciona una escuela');
      return;
    }

    setState(() => _loading = true);
    try {
      final nombre = _nombreCtrl.text.trim();
      final apellido = _apellidoCtrl.text.trim();
      final email = Validators.normalizeEmail(_emailCtrl.text);
      final pass = _passCtrl.text.trim();
      final schoolId = _selectedSchool!.id;

      // 1) Crear en Firebase Auth
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: pass,
      );
      final user = cred.user!;
      await user.updateDisplayName('$nombre $apellido');

      // 2) Crear documento del usuario en Firestore PRIMERO
      debugPrint('📝 Creando documento de usuario en Firestore...');
      debugPrint('   UID: ${user.uid}');
      debugPrint('   Email: $email');
      debugPrint('   Nombre: $nombre $apellido');
      debugPrint('   School: $schoolId');

      try {
        await _db.collection('users').doc(user.uid).set({
          'email': email,
          'searchKey': email.toLowerCase(),
          'name': '$nombre $apellido',
          'role': 'student',
          'sex': _sexo!.key,
          // Fase de acceso libre: los alumnos nacen activos (sin pagos).
          // En Fase 2 vuelven a 'none' hasta matricularse.
          'membershipStatus': AppFlags.freeAccessPhase ? 'active' : 'none',
          'schoolId': schoolId,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        debugPrint('✅ Documento de usuario creado exitosamente');

        // Verificar que el documento se creó correctamente
        final verifyDoc = await _db.collection('users').doc(user.uid).get();

        if (!verifyDoc.exists) {
          throw Exception(
            'El documento del usuario no se pudo crear en Firestore',
          );
        }

        debugPrint('✅ Documento verificado en Firestore');
      } catch (firestoreError) {
        debugPrint(
          '❌ Error crítico al crear documento en Firestore: $firestoreError',
        );
        try {
          await user.delete();
          debugPrint(
            '🗑️ Usuario eliminado de Auth debido a error en Firestore',
          );
        } catch (deleteError) {
          debugPrint('⚠️ No se pudo eliminar usuario de Auth: $deleteError');
        }
        throw Exception('Error al crear perfil de usuario: $firestoreError');
      }

      // 3) Enviar verificación profesional con Cloud Function + Resend
      //    (en try-catch para que no rompa el registro si falla)
      bool emailSent = false;
      try {
        final emailService = AuthEmailService();
        await emailService.sendVerificationEmail();
        emailSent = true;
      } catch (emailError) {
        debugPrint('⚠️ Error enviando email de verificación: $emailError');
        // Continuamos aunque falle el email
      }

      // 4) Cerrar sesión SIEMPRE
      await FirebaseAuth.instance.signOut();
      await Future.delayed(const Duration(milliseconds: 150));

      if (!mounted) return;

      // 5) Notificar y enviar al login
      showAuthSnack(
        context,
        emailSent
            ? 'Te enviamos un correo de verificación. Valídalo y luego inicia sesión.'
            : 'Cuenta creada. Te enviamos el correo de verificación a tu email.',
        kind: emailSent ? AuthSnackKind.success : AuthSnackKind.warning,
      );

      Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
    } on FirebaseAuthException catch (e) {
      debugPrint(
        '❌ FirebaseAuthException en registro: ${e.code} - ${e.message}',
      );
      if (mounted) showAuthSnack(context, registerErrorMessage(e.code));
    } catch (e) {
      debugPrint('❌ Error inesperado en registro: $e');
      if (mounted) {
        showAuthSnack(context, 'No se pudo crear la cuenta. Intenta de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Campo del formulario envuelto en su [key]: permite ubicarlo para hacer
  /// scroll al primer error y revalidar un campo en particular.
  Widget _field(
    GlobalKey key, {
    required TextEditingController controller,
    required String label,
    String? hint,
    IconData? icon,
    Widget? suffix,
    bool obscureText = false,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    TextInputAction? textInputAction,
    ValueChanged<String>? onChanged,
  }) {
    return KeyedSubtree(
      key: key,
      child: DashTextField(
        controller: controller,
        label: label,
        hint: hint,
        icon: icon,
        suffix: suffix,
        obscureText: obscureText,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        onChanged: onChanged,
        validator: validator,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isFormBusy = _loading || _loadingSchools;

    return AuthScaffold(
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(),
            const SizedBox(height: 16),
            _buildRegisterCard(isFormBusy),
            const SizedBox(height: 10),
            AuthSwitchLink(
              prefix: '¿Ya tienes cuenta?',
              action: 'Inicia sesión',
              onTap: isFormBusy
                  ? null
                  : () => Navigator.of(
                      context,
                    ).pushNamedAndRemoveUntil('/login', (r) => false),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AuthLogo(size: 84),
        const SizedBox(height: 12),
        const AuthTitle('Únete a Ayutthaya', size: 34),
        const SizedBox(height: 4),
        Text(
          'Crea tu cuenta de atleta',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13.5, color: DashColors.muted),
        ),
      ],
    );
  }

  Widget _buildRegisterCard(bool isFormBusy) {
    const gap = SizedBox(height: 12);
    return AuthCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Nombre y Apellido en fila
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _field(
                  _nombreKey,
                  controller: _nombreCtrl,
                  label: 'Nombre',
                  hint: 'Juan',
                  validator: Validators.validateName,
                  textInputAction: TextInputAction.next,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _field(
                  _apellidoKey,
                  controller: _apellidoCtrl,
                  label: 'Apellido',
                  hint: 'Pérez',
                  validator: Validators.validateName,
                  textInputAction: TextInputAction.next,
                ),
              ),
            ],
          ),
          gap,

          // Email
          _field(
            _emailKey,
            controller: _emailCtrl,
            label: 'Email',
            hint: 'tu@email.com',
            keyboardType: TextInputType.emailAddress,
            validator: Validators.validateEmail,
            onChanged: (_) {
              // Revalidar "Confirmar Email" si el usuario vuelve a editar este campo.
              if (_repeatEmailCtrl.text.isNotEmpty) {
                findFormFieldState(_repeatEmailKey.currentContext)?.validate();
              }
            },
            textInputAction: TextInputAction.next,
          ),
          gap,

          // Confirmar Email
          _field(
            _repeatEmailKey,
            controller: _repeatEmailCtrl,
            label: 'Confirmar email',
            hint: 'tu@email.com',
            keyboardType: TextInputType.emailAddress,
            validator: (v) => Validators.validateEmailMatch(v, _emailCtrl.text),
            textInputAction: TextInputAction.next,
          ),
          gap,

          // Sexo (obligatorio): define qué clases puede agendar
          KeyedSubtree(
            key: _sexoKey,
            child: SexoSelector(
              value: _sexo,
              enabled: !isFormBusy,
              ayuda:
                  'Define qué clases puedes agendar. '
                  'Las clases de Muay Ying son solo para mujeres.',
              onChanged: (v) => setState(() => _sexo = v),
            ),
          ),
          gap,

          // Contraseña
          _field(
            _passKey,
            controller: _passCtrl,
            label: 'Contraseña',
            hint: '••••••••••',
            obscureText: _obscurePassword,
            suffix: AuthVisibilityToggle(
              obscured: _obscurePassword,
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
            ),
            validator: Validators.validatePassword,
            onChanged: (_) {
              // Revalidar "Confirmar Contraseña" si el usuario vuelve a editarla.
              if (_repeatPassCtrl.text.isNotEmpty) {
                findFormFieldState(_repeatPassKey.currentContext)?.validate();
              }
            },
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 8),

          // Requisitos en vivo: chips que se vuelven verdes al cumplirse
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: AuthPasswordRequirements(controller: _passCtrl),
          ),
          const SizedBox(height: 12),

          // Confirmar Contraseña
          _field(
            _repeatPassKey,
            controller: _repeatPassCtrl,
            label: 'Confirmar contraseña',
            hint: '••••••••••',
            obscureText: _obscureRepeatPassword,
            suffix: AuthVisibilityToggle(
              obscured: _obscureRepeatPassword,
              onPressed: () => setState(
                () => _obscureRepeatPassword = !_obscureRepeatPassword,
              ),
            ),
            validator: (v) =>
                Validators.validatePasswordMatch(v, _passCtrl.text),
          ),
          gap,

          // Selector de Escuela
          AuthSchoolSelector(
            loading: _loadingSchools,
            error: _errorSchools,
            schools: _schools,
            selected: _selectedSchool,
            busy: isFormBusy,
            onChanged: (v) => setState(() => _selectedSchool = v),
            onRetry: _cargarSchools,
            onCreateDemo: _createDemoSchools,
          ),
          const SizedBox(height: 16),

          // Botón Crear Cuenta
          DashButton(
            label: 'Crear cuenta',
            height: 52,
            fontSize: 19,
            loading: isFormBusy,
            onPressed: _onRegister,
          ),
        ],
      ),
    );
  }
}
