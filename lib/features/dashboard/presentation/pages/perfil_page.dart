import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io' show File;

import 'package:ayutthaya_camp/core/services/auth_email_service.dart';
import 'package:ayutthaya_camp/core/ui/dash_components.dart';
import 'package:ayutthaya_camp/core/ui/dash_style.dart';
import 'package:ayutthaya_camp/features/auth/presentation/viewmodels/auth_viewmodel.dart';
import 'package:ayutthaya_camp/features/auth/presentation/pages/login_page.dart';
import 'package:ayutthaya_camp/features/auth/presentation/widgets/session_home.dart';
import 'package:ayutthaya_camp/features/bookings/viewmodels/booking_viewmodel.dart';
import 'package:ayutthaya_camp/features/familia/models/hijo.dart';
import 'package:ayutthaya_camp/features/familia/presentation/widgets/hijo_sheet.dart';
import 'package:ayutthaya_camp/features/familia/presentation/widgets/mi_familia_section.dart';
import 'package:ayutthaya_camp/features/familia/services/familia_service.dart';
import 'package:ayutthaya_camp/features/growth/presentation/growth_tiers.dart';
import 'package:ayutthaya_camp/features/growth/presentation/viewmodels/growth_viewmodel.dart';
import 'package:ayutthaya_camp/features/growth/presentation/widgets/mi_camino_section.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/perfil_logic.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/perfil_sheets.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/perfil_snack.dart';
import 'package:ayutthaya_camp/features/dashboard/presentation/widgets/perfil_widgets.dart';

/// Se cierra con `true` si el alumno pide repetir el recorrido guiado, o con
/// [resultadoAgendar] si pidió agendar a un hijo (ya activado).
class PerfilPage extends StatefulWidget {
  static const resultadoAgendar = 'agendar';

  const PerfilPage({super.key});

  @override
  State<PerfilPage> createState() => _PerfilPageState();
}

class _PerfilPageState extends State<PerfilPage> {
  String _name = '';
  String _email = '';
  String _address = '';
  DateTime? _birthDate;
  String? _photoUrl;
  String? _emailError;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isUploadingPhoto = false;
  bool _isRefreshing = false;
  bool _isRequestingDeletion = false;

  final ImagePicker _picker = ImagePicker();
  late final FamiliaService _familia = FamiliaService();

  // ---------------------------------------------------------------------
  // Mi familia
  // ---------------------------------------------------------------------

  Future<void> _agregarHijo() async {
    final auth = context.read<AuthViewModel>();
    final uid = auth.currentUser?.uid;
    if (uid == null) return;
    final datos = await showDashSheet<DatosHijo>(
      context,
      builder: (_) => const HijoSheet(),
    );
    if (datos == null || !mounted) return;
    try {
      final id = await _familia.crearHijo(
        guardianUid: uid,
        schoolId: auth.schoolId,
        nombre: datos.nombre,
        apellido: datos.apellido,
        sexo: datos.sexo,
        birthDate: datos.nacimiento,
      );
      // Queda como perfil activo: lo siguiente que hace el apoderado suele
      // ser agendarle una clase.
      await auth.activarPerfil(id);
      if (mounted) {
        mostrarPerfilSnack(context, '${datos.nombre} ya está en tu familia');
      }
    } catch (e) {
      debugPrint('Error creando hijo: $e');
      if (mounted) {
        mostrarPerfilSnack(
          context,
          'No pudimos guardar. Intenta de nuevo.',
          kind: PerfilSnackKind.error,
        );
      }
    }
  }

  Future<void> _editarHijo(Hijo hijo) async {
    final datos = await showDashSheet<DatosHijo>(
      context,
      builder: (_) => HijoSheet(inicial: hijo),
    );
    if (datos == null || !mounted) return;
    try {
      await _familia.editarHijo(
        hijo.id,
        nombre: datos.nombre,
        apellido: datos.apellido,
        sexo: datos.sexo,
        birthDate: datos.nacimiento,
      );
      if (mounted) mostrarPerfilSnack(context, 'Datos actualizados');
    } catch (e) {
      debugPrint('Error editando hijo: $e');
      if (mounted) {
        mostrarPerfilSnack(
          context,
          'No pudimos guardar. Intenta de nuevo.',
          kind: PerfilSnackKind.error,
        );
      }
    }
  }

  /// Activa al hijo y cierra el perfil pidiendo ir a Agendar.
  Future<void> _agendarHijo(Hijo hijo) async {
    await context.read<AuthViewModel>().activarPerfil(hijo.id);
    if (mounted) Navigator.of(context).pop(PerfilPage.resultadoAgendar);
  }

  /// Función para actualizar el perfil
  Future<void> _refreshData() async {
    setState(() => _isRefreshing = true);

    final uid = context.read<AuthViewModel>().currentUser?.uid;
    final growth = context.read<GrowthViewModel>();
    await Future.wait([_loadUserData(), if (uid != null) growth.cargar(uid)]);

    if (!mounted) return;
    setState(() => _isRefreshing = false);

    // Mostrar mensaje de actualización
    mostrarPerfilSnack(
      context,
      'Perfil actualizado',
      duration: const Duration(seconds: 1),
    );
  }

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final auth = context.read<AuthViewModel>();
    final userId = auth.currentUser?.uid;

    if (userId == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get();

      if (!mounted) return;
      if (doc.exists) {
        final data = doc.data()!;
        setState(() {
          _name = perfilNombreCompleto(data);
          _email = data['email'] ?? '';
          _address = data['address'] ?? '';
          _photoUrl = data['photoUrl'];

          if (data['birthDate'] != null) {
            _birthDate = (data['birthDate'] as Timestamp).toDate();
          }

          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint('Error cargando datos del usuario: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _saveChanges() async {
    // El correo es de solo lectura, pero sin correo no se guarda nada.
    final emailError = validarCorreoPerfil(_email);
    setState(() => _emailError = emailError);
    if (emailError != null) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final auth = context.read<AuthViewModel>();
      final userId = auth.currentUser?.uid;

      if (userId == null) return;

      // Actualizar datos en Firestore (solo dirección y fecha de nacimiento)
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .update(
            perfilActualizacion(address: _address, birthDate: _birthDate),
          );

      if (mounted) {
        mostrarPerfilSnack(context, 'Perfil actualizado exitosamente');
      }
    } catch (e) {
      debugPrint('Error guardando perfil: $e');
      if (mounted) {
        mostrarPerfilSnack(
          context,
          perfilMsgErrorGuardar,
          kind: PerfilSnackKind.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Future<void> _selectBirthDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(2000),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      locale: const Locale('es', 'ES'),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: DashColors.orange,
              onPrimary: Colors.white,
              surface: Color(0xFF2A2A2A),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && mounted) {
      setState(() {
        _birthDate = picked;
      });
    }
  }

  Future<void> _editAddress() async {
    final nueva = await showDashSheet<String>(
      context,
      builder: (_) => PerfilAddressSheet(initial: _address),
    );
    if (nueva != null && mounted) {
      setState(() => _address = nueva);
    }
  }

  /// Hoja "Cambiar contraseña": valida y aplica `updatePassword` desde la
  /// propia hoja; si falla, la hoja queda abierta con el mensaje.
  Future<void> _changePassword() async {
    final auth = context.read<AuthViewModel>();
    await showDashSheet<bool>(
      context,
      builder: (_) => PerfilPasswordSheet(
        onSubmit: (nueva) => _updatePassword(auth, nueva),
      ),
    );
  }

  Future<String?> _updatePassword(AuthViewModel auth, String nueva) async {
    final user = auth.currentUser;
    if (user == null) return perfilMsgSesionPassword;

    try {
      await user.updatePassword(nueva);
    } on FirebaseAuthException catch (e) {
      debugPrint('Error cambiando contraseña: ${e.code} - ${e.message}');
      return mensajeErrorCambioPassword(e.code);
    } catch (e) {
      debugPrint('Error inesperado cambiando contraseña: $e');
      return mensajeErrorCambioPassword();
    }

    if (mounted) {
      mostrarPerfilSnack(context, 'Contraseña actualizada exitosamente');
    }
    return null;
  }

  Future<void> _logout() async {
    await context.read<AuthViewModel>().logout();

    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginPage()),
        (route) => false,
      );
    }
  }

  /// Flujo de eliminación de cuenta: confirmación en la app y luego
  /// confirmación definitiva por correo (el backend elimina la cuenta
  /// solo cuando el usuario abre el enlace enviado a su email).
  Future<void> _requestAccountDeletion() async {
    final confirmed = await showDashSheet<bool>(
      context,
      builder: (_) => const PerfilDeleteSheet(),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isRequestingDeletion = true);
    try {
      await AuthEmailService().requestAccountDeletion();
      if (mounted) {
        mostrarPerfilSnack(
          context,
          'Te enviamos un correo para confirmar la eliminación. '
          'Revisa tu bandeja de entrada (y spam). El enlace dura 24 horas.',
          kind: PerfilSnackKind.info,
          duration: const Duration(seconds: 6),
        );
      }
    } catch (e) {
      debugPrint('Error solicitando eliminación de cuenta: $e');
      if (mounted) {
        mostrarPerfilSnack(
          context,
          mensajeErrorEliminacion(e),
          kind: PerfilSnackKind.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isRequestingDeletion = false);
      }
    }
  }

  Future<void> _uploadProfilePhoto() async {
    // Capturar auth y userId antes de cualquier operación asíncrona
    final auth = context.read<AuthViewModel>();
    final userId = auth.currentUser?.uid;

    // Las reglas de Storage exigen un usuario autenticado cuyo uid coincida
    // con el nombre del archivo: sin sesión no tiene sentido intentar subir.
    if (userId == null) {
      mostrarPerfilSnack(
        context,
        perfilMsgSesionFoto,
        kind: PerfilSnackKind.error,
      );
      return;
    }

    try {
      // En web, solo galería (la cámara requiere permisos especiales)
      final ImageSource source;
      if (kIsWeb) {
        source = ImageSource.gallery;
      } else {
        // Mostrar opciones: Cámara o Galería en móvil
        final selected = await showDashSheet<ImageSource>(
          context,
          builder: (_) => const PerfilPhotoSourceSheet(),
        );
        if (selected == null) return;
        source = selected;
      }

      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 75,
      );

      if (image == null || !mounted) return;

      setState(() {
        _isUploadingPhoto = true;
      });

      // Subir a Firebase Storage
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('profile_photos')
          .child('$userId.jpg');

      // Para web, usar bytes en lugar de File. En ambos casos se declara el
      // contentType: las reglas de Storage solo aceptan imágenes.
      if (kIsWeb) {
        final bytes = await image.readAsBytes();
        await storageRef.putData(
          bytes,
          SettableMetadata(contentType: 'image/jpeg'),
        );
      } else {
        await storageRef.putFile(
          File(image.path),
          SettableMetadata(contentType: 'image/jpeg'),
        );
      }

      // Obtener URL de descarga
      final downloadUrl = await storageRef.getDownloadURL();

      // Actualizar Firestore
      await FirebaseFirestore.instance.collection('users').doc(userId).update({
        'photoUrl': downloadUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        setState(() {
          _photoUrl = downloadUrl;
          _isUploadingPhoto = false;
        });

        mostrarPerfilSnack(context, 'Foto de perfil actualizada');
      }
    } on FirebaseException catch (e) {
      debugPrint('❌ FirebaseException subiendo foto: ${e.code} - ${e.message}');
      if (mounted) {
        setState(() {
          _isUploadingPhoto = false;
        });

        mostrarPerfilSnack(
          context,
          mensajeErrorSubidaFoto(e.code),
          kind: PerfilSnackKind.error,
        );
      }
    } catch (e) {
      debugPrint('❌ Error inesperado subiendo foto: $e');
      if (mounted) {
        setState(() {
          _isUploadingPhoto = false;
        });

        mostrarPerfilSnack(
          context,
          perfilMsgErrorFoto,
          kind: PerfilSnackKind.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final growth = context.watch<GrowthViewModel>();

    return PerfilView(
      loading: _isLoading,
      refreshing: _isRefreshing,
      uploadingPhoto: _isUploadingPhoto,
      saving: _isSaving,
      loggingOut: auth.loading,
      requestingDeletion: _isRequestingDeletion,
      name: _name,
      email: _email,
      photoUrl: _photoUrl,
      birthDate: _birthDate,
      address: _address,
      emailError: _emailError,
      rankLabel: growth.uidCargado == null ? null : growth.rango.nombre,
      rankColor: tierParaRango(growth.rango.index).color,
      // Mi Camino: avatar, rango, racha y misiones
      miCamino: MiCaminoSection(sexo: auth.sexo),
      // Mi familia: hijos a cargo del apoderado
      miFamilia: MiFamiliaSection(
        hijos: auth.hijos,
        reservasDe: context.read<BookingViewModel>().getUserBookings,
        onAgendar: _agendarHijo,
        onEditar: _editarHijo,
        onAgregar: _agregarHijo,
      ),
      onRefresh: _refreshData,
      onBack: () => Navigator.of(context).pop(),
      onChangePhoto: _uploadProfilePhoto,
      onEditBirth: _selectBirthDate,
      onEditAddress: _editAddress,
      onChangePassword: _changePassword,
      onSave: _saveChanges,
      onRepetirRecorrido: () => Navigator.of(context).pop(true),
      onVolverAdmin: auth.canSwitchView
          ? () => cambiarVista(context, comoAlumno: false)
          : null,
      onLogout: _logout,
      onDeleteAccount: _requestAccountDeletion,
    );
  }
}
