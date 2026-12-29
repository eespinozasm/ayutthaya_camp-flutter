import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/config/app_constants.dart';
import '../../../../core/error/error_handler.dart';
import '../../../../core/services/auth_email_service.dart';
import '../../../../core/services/notification_service.dart';
import '../../perfil_inicial.dart';
import '../../../familia/models/hijo.dart';
import '../../../familia/services/familia_service.dart';
import '../../../schedules/models/publico_clase.dart';
import '../widgets/auth_logic.dart';

class AuthViewModel extends ChangeNotifier {
  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final FamiliaService _familia;

  // Estado de carga/errores
  bool _loading = false;
  String? _error;
  bool get loading => _loading;
  String? get error => _error;

  // Estado de sesión
  bool _isCheckingSession = false;
  User? _user;
  String _userRole = 'student'; // 'student' o 'admin'
  // Alcance de clases para admins: 'all' ve todas (dueño/head coach),
  // 'own' solo las clases donde figura como instructor (instructorName).
  String _classVisibility = 'all';
  String? _instructorName;
  // Admin que también entrena: puede alternar entre el panel y la app de
  // alumno. La vista elegida se recuerda en el teléfono.
  bool _alsoStudent = false;
  bool _studentView = false;
  String _membershipStatus = 'none'; // none, pending, active, expired, frozen
  bool _mustChangePassword = false; // Cuenta creada con contraseña temporal
  DateTime? _expirationDate;
  String? _sex; // 'female' | 'male' | null (cuenta anterior a este campo)
  String? _name;
  String? _schoolId;

  // Hijos a cargo (perfiles dependientes) y perfil activo: el documento de
  // `users` sobre el que opera la app del alumno. null = el propio
  // apoderado. Se recuerda por cuenta en el teléfono.
  List<Hijo> _hijos = const [];
  StreamSubscription<List<Hijo>>? _hijosSub;
  String? _perfilActivoId;

  bool get isCheckingSession => _isCheckingSession;
  bool get isLoggedIn => _user != null;
  User? get currentUser => _user;
  String get userRole => _userRole;
  bool get isAdmin => _userRole == 'admin';
  String get classVisibility => _classVisibility;
  String? get instructorName => _instructorName;

  /// Admin restringido: solo ve las clases donde es instructor.
  bool get seesOnlyOwnClasses =>
      isAdmin && _classVisibility == 'own' && _instructorName != null;

  /// Tiene el panel admin y la app de alumno.
  bool get canSwitchView => isAdmin && _alsoStudent;

  /// ¿Qué abre la sesión: el panel admin o la app de alumno?
  bool get showsAdminPanel => isAdmin && !(_alsoStudent && _studentView);
  bool get mustChangePassword => _mustChangePassword;
  String get membershipStatus => _membershipStatus;
  DateTime? get expirationDate => _expirationDate;
  SexoAlumno? get sexo => SexoAlumno.fromKey(_sex);
  String? get schoolId => _schoolId;

  /// Alumno que aún no declaró su sexo: la app lo pide antes de entrar.
  bool get needsSexo => faltaSexo(role: _userRole, sex: _sex);

  // ---------------------------------------------------------------------
  // Perfil activo
  // ---------------------------------------------------------------------

  List<Hijo> get hijos => _hijos;
  bool get tieneHijos => _hijos.isNotEmpty;

  /// Hijo activo, o null si la app opera sobre el propio apoderado.
  Hijo? get hijoActivo {
    final id = _perfilActivoId;
    if (id == null) return null;
    for (final h in _hijos) {
      if (h.id == id) return h;
    }
    return null;
  }

  bool get perfilActivoEsHijo => hijoActivo != null;

  /// Id del documento de `users` sobre el que opera la app del alumno
  /// (reservas, asistencia, Mi Camino, QR, pagos). Null sin sesión.
  String? get perfilActivoId => hijoActivo?.id ?? _user?.uid;

  /// Nombre a mostrar del perfil activo.
  String get perfilActivoNombre {
    final hijo = hijoActivo;
    if (hijo != null) return hijo.nombreCompleto;
    final propio = _name?.trim() ?? '';
    if (propio.isNotEmpty) return propio;
    return _user?.displayName ?? _user?.email ?? 'Usuario';
  }

  /// Correo de contacto: siempre el del apoderado (los hijos no tienen).
  String get perfilActivoEmail => _user?.email ?? '';

  String get perfilActivoMembresia =>
      hijoActivo?.membershipStatus ?? _membershipStatus;

  DateTime? get perfilActivoVence =>
      hijoActivo?.expirationDate ?? _expirationDate;

  /// Sexo del perfil activo: el del hijo seleccionado o el propio. Decide
  /// si Mi camino muestra a la peleadora.
  SexoAlumno? get perfilActivoSexo =>
      perfilActivoEsHijo ? hijoActivo?.sexo : sexo;

  /// Lo que necesita Agendar para decidir qué clases habilita.
  PerfilAgendable get perfilAgendable =>
      hijoActivo?.perfilAgendable ?? PerfilAgendable(sexo: sexo);

  /// Cambia el perfil activo ([id] = uid del apoderado o id de un hijo) y
  /// lo recuerda para la próxima apertura.
  Future<void> activarPerfil(String? id) async {
    final uid = _user?.uid;
    if (uid == null) return;
    _perfilActivoId = (id == null || id == uid) ? null : id;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (_perfilActivoId == null) {
      await prefs.remove(_perfilActivoKey(uid));
    } else {
      await prefs.setString(_perfilActivoKey(uid), _perfilActivoId!);
    }
  }

  static String _perfilActivoKey(String uid) => 'perfil_activo_$uid';

  Future<void> _escucharHijos(String uid) async {
    await _hijosSub?.cancel();
    final prefs = await SharedPreferences.getInstance();
    _perfilActivoId = prefs.getString(_perfilActivoKey(uid));
    _hijosSub = _familia
        .watchHijos(uid)
        .listen(
          (hijos) {
            _hijos = hijos;
            if (_perfilActivoId != null && hijoActivo == null) {
              // El hijo recordado ya no existe: vuelve al apoderado.
              _perfilActivoId = null;
              prefs.remove(_perfilActivoKey(uid));
            }
            notifyListeners();
          },
          onError: (Object e) {
            debugPrint('⚠️ No se pudieron leer los hijos: $e');
          },
        );
  }

  void _olvidarHijos() {
    _hijosSub?.cancel();
    _hijosSub = null;
    _hijos = const [];
    _perfilActivoId = null;
  }

  /// Verificar si el usuario tiene membresía activa
  bool get hasActiveMembership => _membershipStatus == 'active';

  /// Verificar si el usuario necesita pagar matrícula
  bool get needsEnrollment =>
      _membershipStatus == 'none' || _membershipStatus == 'pending';

  /// Verificar si la membresía expiró
  bool get isMembershipExpired => _membershipStatus == 'expired';

  AuthViewModel({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance,
      _familia = FamiliaService(
        firestore: firestore ?? FirebaseFirestore.instance,
      ) {
    // Escuchar cambios de autenticación
    _auth.authStateChanges().listen((User? user) async {
      _user = user;
      if (user != null) {
        // Esperar a que se cargue el rol antes de notificar
        await _loadUserRole(user.uid);
      } else {
        _userRole = 'student';
        _classVisibility = 'all';
        _instructorName = null;
        _alsoStudent = false;
        _studentView = false;
        _membershipStatus = 'none';
        _expirationDate = null;
        _name = null;
        _schoolId = null;
        _olvidarHijos();
      }
      // Solo notificar si no estamos en checkSession
      if (!_isCheckingSession) {
        notifyListeners();
      }
    });
  }

  /// Cargar rol y estado de membresía del usuario desde Firestore
  Future<void> _loadUserRole(String userId) async {
    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      final data =
          doc.data() ??
          await crearPerfilSiFalta(
            _firestore,
            uid: userId,
            email: _user?.email ?? '',
            nombre: _user?.displayName ?? '',
          );
      _userRole = data['role'] ?? 'student';
      _classVisibility = data['classVisibility'] ?? 'all';
      _instructorName = data['instructorName'];
      _alsoStudent = data['alsoStudent'] == true;
      _studentView = canSwitchView && await _loadStudentView(userId);
      _membershipStatus = data['membershipStatus'] ?? 'none';
      _mustChangePassword = data['mustChangePassword'] == true;
      _sex = data['sex'] as String?;
      _name = (data['nombre'] ?? data['name']) as String?;
      _schoolId = data['schoolId'] as String?;

      // Cargar fecha de expiración si existe
      if (data['expirationDate'] != null) {
        _expirationDate = (data['expirationDate'] as Timestamp).toDate();
      } else {
        _expirationDate = null;
      }

      await _escucharHijos(userId);
      notifyListeners();
    } catch (e) {
      debugPrint('❌ Error loading/creating user data: $e');
      // Valores por defecto en caso de error
      _userRole = 'student';
      _membershipStatus = 'none';
      _sex = null;
    }
  }

  static String _studentViewKey(String uid) => 'vista_alumno_$uid';

  Future<bool> _loadStudentView(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_studentViewKey(uid)) ?? false;
  }

  /// Elige qué ve una cuenta con ambas vistas. No notifica: quien la cambia
  /// navega enseguida a la nueva pantalla inicial.
  Future<void> setStudentView(bool value) async {
    final uid = _user?.uid;
    if (uid == null || !canSwitchView) return;
    _studentView = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_studentViewKey(uid), value);
  }

  /// Guarda el sexo declarado por el alumno (registro tardío de cuentas que
  /// nacieron antes de este campo).
  Future<void> guardarSexo(SexoAlumno sexo) async {
    final uid = _user?.uid;
    if (uid == null) throw Exception('No hay usuario autenticado');
    await _firestore.collection('users').doc(uid).update({
      'sex': sexo.key,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    _sex = sexo.key;
    notifyListeners();
  }

  /// Actualizar estado de membresía localmente (para refrescar después de un pago)
  Future<void> refreshMembershipStatus() async {
    if (_user != null) {
      await _loadUserRole(_user!.uid);
    }
  }

  /// Cambiar la contraseña temporal por una definitiva (primer login de
  /// cuentas creadas por un admin) y limpiar el flag mustChangePassword.
  Future<void> changeTemporaryPassword(String newPassword) async {
    if (_user == null) {
      throw Exception('No hay usuario autenticado');
    }

    await _user!.updatePassword(newPassword);
    await _firestore.collection('users').doc(_user!.uid).update({
      'mustChangePassword': false,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    _mustChangePassword = false;
    notifyListeners();
  }

  /// Chequear sesión al iniciar la app
  Future<void> checkSession() async {
    try {
      _isCheckingSession = true;
      notifyListeners();

      _user = _auth.currentUser;
      if (_user != null) {
        await _user?.reload();
        _user = _auth.currentUser;
        // Esperar a que se cargue completamente el rol antes de continuar
        await _loadUserRole(_user!.uid);
      } else {
        _userRole = 'student';
        _membershipStatus = 'none';
        _expirationDate = null;
        _mustChangePassword = false;
      }
    } catch (e) {
      _error = e.toString();
      debugPrint('Error en checkSession: $e');
    } finally {
      _isCheckingSession = false;
      // Notificar después de que todo esté cargado
      notifyListeners();
    }
  }

  /// Registro con Firebase Auth + crear documento en Firestore
  Future<bool> register({
    required String email,
    required String password,
    String? displayName,
  }) async {
    try {
      _loading = true;
      _error = null;
      notifyListeners();

      // 1. Crear usuario en Firebase Auth
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // 2. Actualizar displayName si se proporcionó
      if (displayName != null && displayName.isNotEmpty) {
        await cred.user?.updateDisplayName(displayName);
      }

      // 3. Enviar email de verificación (plantilla profesional via
      //    Cloud Function + Resend; en try-catch para no romper el registro)
      try {
        await AuthEmailService().sendVerificationEmail();
      } catch (e) {
        debugPrint('⚠️ No se pudo enviar el email de verificación: $e');
      }

      // 4. Crear documento del usuario en Firestore
      await _firestore.collection('users').doc(cred.user!.uid).set({
        'email': email,
        'searchKey': email
            .toLowerCase(), // Para búsquedas fáciles en Firebase Console
        'name': displayName ?? '',
        'role': 'student',
        // none, pending, active, expired, frozen.
        // Fase de acceso libre: los alumnos nacen activos (sin pagos).
        'membershipStatus': AppFlags.freeAccessPhase ? 'active' : 'none',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      _user = cred.user;
      _userRole = 'student';

      // 5. La notificación a los admins la genera la Cloud Function
      //    notifyAdminsOnUserCreated (el cliente no puede leer `users`).

      return true;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'email-already-in-use':
          _error = 'El email ya está registrado';
          break;
        case 'weak-password':
          _error = 'La contraseña es muy débil';
          break;
        case 'invalid-email':
          _error = 'Email inválido';
          break;
        default:
          _error = e.message ?? 'Error al registrar';
      }
      return false;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Login con Firebase Auth (detecta rol automáticamente)
  Future<bool> login({required String email, required String password}) async {
    try {
      _loading = true;
      _error = null;
      notifyListeners();

      // Login con Firebase
      final cred = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      _user = cred.user;

      // Cargar rol desde Firestore y esperar a que termine
      await _loadUserRole(cred.user!.uid);

      // Guardar FCM token del usuario
      try {
        await NotificationService().saveUserToken(cred.user!.uid);
      } catch (e) {
        debugPrint('⚠️ Error guardando FCM token: $e');
      }

      // Pequeña pausa para asegurar que todo está sincronizado
      await Future.delayed(const Duration(milliseconds: 100));

      return true;
    } catch (e) {
      // ErrorHandler traduce todos los códigos de Firebase Auth (incluido
      // invalid-credential, que el switch anterior no cubría) a español.
      _error = ErrorHandler.getUserMessage(e);
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Cerrar sesión
  Future<void> logout() async {
    try {
      _loading = true;
      notifyListeners();
      await _auth.signOut();
      _user = null;
      _userRole = 'student';
      _mustChangePassword = false;
      _sex = null;
      _name = null;
      _schoolId = null;
      _olvidarHijos();
    } catch (e) {
      _error = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Reenviar email de verificación
  Future<bool> resendVerificationEmail() async {
    try {
      _loading = true;
      notifyListeners();

      if (_user == null) {
        _error = 'No hay usuario autenticado';
        return false;
      }

      // Plantilla profesional via Cloud Function + Resend
      await AuthEmailService().sendVerificationEmail();
      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _hijosSub?.cancel();
    super.dispose();
  }
}
