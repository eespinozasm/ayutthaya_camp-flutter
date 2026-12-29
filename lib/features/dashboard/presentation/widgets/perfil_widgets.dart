import 'package:flutter/material.dart';

import '../../../../core/ui/dash_components.dart';
import '../../../../core/ui/dash_style.dart';
import 'perfil_logic.dart';

const _azul = Color(0xFF60A5FA);
const _rojoSuave = Color(0xFFF87171);

/// Encabezado de la pantalla: botón atrás circular, título y, mientras se
/// refrescan los datos, un spinner a la derecha.
class PerfilHeader extends StatelessWidget {
  final String title;
  final VoidCallback onBack;
  final bool refreshing;

  const PerfilHeader({
    super.key,
    required this.title,
    required this.onBack,
    this.refreshing = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 20, 0),
      child: Row(
        children: [
          DashRoundButton(
            icon: Icons.chevron_left_rounded,
            tooltip: 'Volver',
            onTap: onBack,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: dashDisplay(size: 30, letterSpacing: 0.6),
            ),
          ),
          if (refreshing) ...[
            const SizedBox(width: 12),
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: DashColors.orange,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Avatar con aro naranja: foto de perfil o, si no hay, la inicial del
/// nombre. La insignia de cámara sube una foto nueva (y muestra un spinner
/// mientras sube).
class PerfilAvatar extends StatelessWidget {
  final String inicial;
  final String? photoUrl;
  final bool uploading;
  final VoidCallback? onChangePhoto;
  final double size;

  const PerfilAvatar({
    super.key,
    required this.inicial,
    this.photoUrl,
    this.uploading = false,
    this.onChangePhoto,
    this.size = 84,
  });

  Widget _inicial() {
    if (inicial.isEmpty) {
      return Icon(
        Icons.person_rounded,
        size: size * 0.5,
        color: Colors.white.withValues(alpha: 0.85),
      );
    }
    return Text(inicial, style: dashDisplay(size: size * 0.4));
  }

  @override
  Widget build(BuildContext context) {
    final url = photoUrl;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF3A3A3A), Color(0xFF232323)],
              ),
              boxShadow: [
                BoxShadow(
                  color: DashColors.orange.withValues(alpha: 0.8),
                  spreadRadius: 2,
                ),
                BoxShadow(
                  color: DashColors.orange.withValues(alpha: 0.3),
                  blurRadius: 24,
                ),
              ],
            ),
            child: ClipOval(
              child: SizedBox(
                width: size,
                height: size,
                child: url == null
                    ? Center(child: _inicial())
                    : Image.network(
                        url,
                        fit: BoxFit.cover,
                        width: size,
                        height: size,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return const Center(
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: DashColors.orange,
                              ),
                            ),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) =>
                            Center(child: _inicial()),
                      ),
              ),
            ),
          ),
          // Área táctil de 46 pt alrededor de la insignia de 30 pt.
          Positioned(
            right: -10,
            bottom: -10,
            child: Semantics(
              button: true,
              label: 'Cambiar foto de perfil',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: uploading ? null : onChangePhoto,
                child: SizedBox(
                  width: 46,
                  height: 46,
                  child: Center(
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: DashColors.orange,
                        border: Border.all(color: DashColors.surface, width: 3),
                      ),
                      child: uploading
                          ? const Padding(
                              padding: EdgeInsets.all(5),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(
                              Icons.photo_camera_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Chip con el rango actual, teñido con el color de su tier.
class PerfilRankChip extends StatelessWidget {
  final String label;
  final Color color;

  const PerfilRankChip({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    // Sin `alignment` en el Container: con alignment se expandiría a todo el
    // ancho disponible en lugar de ajustarse al texto.
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          label.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: dashDisplay(size: 13, color: color, letterSpacing: 1.3),
        ),
      ),
    );
  }
}

/// Tarjeta de identidad: avatar, nombre en display, correo y rango.
class PerfilIdentityCard extends StatelessWidget {
  final String name;
  final String email;
  final String? photoUrl;
  final bool uploadingPhoto;
  final VoidCallback? onChangePhoto;

  /// Rango actual; null mientras Mi Camino no cargó (no se muestra el chip
  /// para no anunciar el rango inicial por defecto).
  final String? rankLabel;
  final Color rankColor;

  const PerfilIdentityCard({
    super.key,
    required this.name,
    required this.email,
    this.photoUrl,
    this.uploadingPhoto = false,
    this.onChangePhoto,
    this.rankLabel,
    this.rankColor = DashColors.orange,
  });

  @override
  Widget build(BuildContext context) {
    final label = rankLabel;
    return DashCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          PerfilAvatar(
            inicial: perfilInicial(name),
            photoUrl: photoUrl,
            uploading: uploadingPhoto,
            onChangePhoto: onChangePhoto,
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (name.isNotEmpty)
                  Text(
                    name.toUpperCase(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: dashDisplay(
                      size: 28,
                      letterSpacing: 1.1,
                      height: 1.05,
                    ),
                  ),
                if (email.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: DashColors.muted),
                  ),
                ],
                if (label != null) ...[
                  const SizedBox(height: 8),
                  PerfilRankChip(label: label, color: rankColor),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Fila de la tarjeta de datos: icono, etiqueta, valor y, a la derecha, un
/// candado (solo lectura) o un chevron (editable).
class PerfilDataRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  /// El valor es un texto de ayuda ("Seleccionar fecha...") y no un dato.
  final bool placeholder;
  final bool locked;
  final VoidCallback? onTap;
  final String? error;

  const PerfilDataRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.placeholder = false,
    this.locked = false,
    this.onTap,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    final valueColor = locked
        ? Colors.white.withValues(alpha: 0.6)
        : placeholder
        ? Colors.white.withValues(alpha: 0.38)
        : Colors.white;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: const Color(0xFF232323),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                size: 19,
                color: Colors.white.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: dashDisplay(
                      size: 12,
                      weight: FontWeight.w700,
                      color: Colors.white.withValues(alpha: 0.5),
                      letterSpacing: 1.9,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    value,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.25,
                      color: valueColor,
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      error!,
                      style: const TextStyle(fontSize: 12.5, color: _rojoSuave),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (locked)
              Semantics(
                label: 'Solo lectura',
                child: Icon(
                  Icons.lock_outline_rounded,
                  size: 17,
                  color: Colors.white.withValues(alpha: 0.3),
                ),
              )
            else if (onTap != null)
              Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: Colors.white.withValues(alpha: 0.3),
              ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta "Datos personales": nombre y correo de solo lectura (candado),
/// nacimiento y dirección editables.
class PerfilDataCard extends StatelessWidget {
  final String name;
  final String email;
  final DateTime? birthDate;
  final String address;
  final String? emailError;
  final VoidCallback onEditBirth;
  final VoidCallback onEditAddress;

  const PerfilDataCard({
    super.key,
    required this.name,
    required this.email,
    required this.birthDate,
    required this.address,
    this.emailError,
    required this.onEditBirth,
    required this.onEditAddress,
  });

  @override
  Widget build(BuildContext context) {
    final fecha = birthDate;
    final dir = address.trim();
    final divisor = Divider(height: 1, thickness: 1, color: DashColors.line);
    return DashCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Column(
        children: [
          PerfilDataRow(
            icon: Icons.person_outline_rounded,
            label: 'Nombre',
            value: name.isEmpty ? '—' : name,
            locked: true,
          ),
          divisor,
          PerfilDataRow(
            icon: Icons.mail_outline_rounded,
            label: 'Correo',
            value: email.isEmpty ? '—' : email,
            locked: true,
            error: emailError,
          ),
          divisor,
          PerfilDataRow(
            icon: Icons.calendar_today_outlined,
            label: 'Nacimiento',
            value: fecha == null
                ? 'Seleccionar fecha de nacimiento'
                : perfilFormatoFecha(fecha),
            placeholder: fecha == null,
            onTap: onEditBirth,
          ),
          divisor,
          PerfilDataRow(
            icon: Icons.home_outlined,
            label: 'Dirección',
            value: dir.isEmpty ? 'Agregar dirección' : dir,
            placeholder: dir.isEmpty,
            onTap: onEditAddress,
          ),
        ],
      ),
    );
  }
}

/// Tarjeta-acción con icono de color, título, subtítulo y chevron.
class PerfilActionRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const PerfilActionRow({
    super.key,
    required this.icon,
    this.color = _azul,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return DashCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 22, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: DashColors.muted),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            color: Colors.white.withValues(alpha: 0.3),
          ),
        ],
      ),
    );
  }
}

/// Acciones discretas al final: "Cerrar sesión" a la izquierda y "Eliminar
/// cuenta" a la derecha.
class PerfilFooterActions extends StatelessWidget {
  final bool loggingOut;
  final bool requestingDeletion;
  final VoidCallback onLogout;
  final VoidCallback onDeleteAccount;

  const PerfilFooterActions({
    super.key,
    required this.loggingOut,
    required this.requestingDeletion,
    required this.onLogout,
    required this.onDeleteAccount,
  });

  Widget _spinner(Color color) => SizedBox(
    width: 16,
    height: 16,
    child: CircularProgressIndicator(strokeWidth: 2, color: color),
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: loggingOut ? null : onLogout,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (loggingOut)
                      _spinner(_rojoSuave)
                    else
                      const Icon(
                        Icons.logout_rounded,
                        size: 19,
                        color: _rojoSuave,
                      ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        loggingOut ? 'Cerrando sesión...' : 'Cerrar sesión',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _rojoSuave,
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: requestingDeletion ? null : onDeleteAccount,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (requestingDeletion) ...[
                      _spinner(Colors.white.withValues(alpha: 0.4)),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        requestingDeletion
                            ? 'Enviando correo...'
                            : 'Eliminar cuenta',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.4),
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Composición completa de la pantalla a partir de datos ya cargados. No
/// toca Firebase: la página inyecta los datos y las acciones (y los tests
/// también).
class PerfilView extends StatelessWidget {
  final bool loading;
  final bool refreshing;
  final bool uploadingPhoto;
  final bool saving;
  final bool loggingOut;
  final bool requestingDeletion;

  final String name;
  final String email;
  final String? photoUrl;
  final DateTime? birthDate;
  final String address;
  final String? emailError;

  final String? rankLabel;
  final Color rankColor;

  /// Sección completa de Mi Camino (justo bajo la identidad).
  final Widget miCamino;

  /// Sección "Mi familia" (hijos a cargo), entre Mi Camino y Datos
  /// personales. Null si no corresponde mostrarla.
  final Widget? miFamilia;

  final Future<void> Function() onRefresh;
  final VoidCallback onBack;
  final VoidCallback onChangePhoto;
  final VoidCallback onEditBirth;
  final VoidCallback onEditAddress;
  final VoidCallback onChangePassword;
  final VoidCallback onSave;
  final VoidCallback onRepetirRecorrido;

  /// Null si la cuenta es solo de alumno.
  final VoidCallback? onVolverAdmin;
  final VoidCallback onLogout;
  final VoidCallback onDeleteAccount;

  const PerfilView({
    super.key,
    required this.loading,
    this.refreshing = false,
    this.uploadingPhoto = false,
    this.saving = false,
    this.loggingOut = false,
    this.requestingDeletion = false,
    required this.name,
    required this.email,
    this.photoUrl,
    this.birthDate,
    this.address = '',
    this.emailError,
    this.rankLabel,
    this.rankColor = DashColors.orange,
    required this.miCamino,
    this.miFamilia,
    required this.onRefresh,
    required this.onBack,
    required this.onChangePhoto,
    required this.onEditBirth,
    required this.onEditAddress,
    required this.onChangePassword,
    required this.onSave,
    required this.onRepetirRecorrido,
    this.onVolverAdmin,
    required this.onLogout,
    required this.onDeleteAccount,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DashColors.bg,
      body: SafeArea(
        child: Column(
          children: [
            PerfilHeader(
              title: 'Mi perfil',
              onBack: onBack,
              refreshing: refreshing,
            ),
            Expanded(
              child: loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: DashColors.orange,
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: onRefresh,
                      color: DashColors.orange,
                      backgroundColor: DashColors.surface,
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 560),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                PerfilIdentityCard(
                                  name: name,
                                  email: email,
                                  photoUrl: photoUrl,
                                  uploadingPhoto: uploadingPhoto,
                                  onChangePhoto: onChangePhoto,
                                  rankLabel: rankLabel,
                                  rankColor: rankColor,
                                ),
                                if (onVolverAdmin != null) ...[
                                  const SizedBox(height: 12),
                                  PerfilActionRow(
                                    icon: Icons.swap_horiz_rounded,
                                    color: DashColors.orange,
                                    title: 'Volver al panel admin',
                                    subtitle: 'Clases, alumnos y asistencia',
                                    onTap: onVolverAdmin!,
                                  ),
                                ],
                                const SizedBox(height: 16),
                                miCamino,
                                if (miFamilia != null) miFamilia!,
                                const DashSectionHeader(
                                  'Datos personales',
                                  padding: EdgeInsets.fromLTRB(2, 22, 2, 9),
                                ),
                                PerfilDataCard(
                                  name: name,
                                  email: email,
                                  birthDate: birthDate,
                                  address: address,
                                  emailError: emailError,
                                  onEditBirth: onEditBirth,
                                  onEditAddress: onEditAddress,
                                ),
                                const SizedBox(height: 12),
                                PerfilActionRow(
                                  icon: Icons.lock_outline_rounded,
                                  title: 'Cambiar contraseña',
                                  subtitle: 'Elige una nueva contraseña',
                                  onTap: onChangePassword,
                                ),
                                const SizedBox(height: 12),
                                DashButton(
                                  label: 'Guardar cambios',
                                  onPressed: onSave,
                                  loading: saving,
                                ),
                                const DashSectionHeader(
                                  'Ajustes',
                                  padding: EdgeInsets.fromLTRB(2, 22, 2, 9),
                                ),
                                PerfilActionRow(
                                  icon: Icons.explore_outlined,
                                  color: DashColors.orange,
                                  title: 'Repetir recorrido',
                                  subtitle: 'Vuelve a ver cómo usar la app',
                                  onTap: onRepetirRecorrido,
                                ),
                                const SizedBox(height: 6),
                                PerfilFooterActions(
                                  loggingOut: loggingOut,
                                  requestingDeletion: requestingDeletion,
                                  onLogout: onLogout,
                                  onDeleteAccount: onDeleteAccount,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
