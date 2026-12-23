import '../../core/ui/coach_tour.dart';

/// Elementos que ilumina el recorrido (`id` de cada `TourTarget`).
class TourIds {
  TourIds._();

  static const proximaClase = 'proxima_clase';
  static const resumenClases = 'resumen_clases';
  static const miCamino = 'mi_camino';
  static const agendar = 'agendar';
  static const escanear = 'escanear';
  static const misClases = 'mis_clases';
  static const pagos = 'pagos';
  static const campana = 'campana';
  static const perfil = 'perfil';

  static const adminResumen = 'admin_resumen';
  static const adminAlertas = 'admin_alertas';
  static const adminQr = 'admin_qr';
  static const adminCampana = 'admin_campana';
  static const adminAlumnos = 'admin_alumnos';
  static const adminPagos = 'admin_pagos';
  static const adminClases = 'admin_clases';
  static const adminReportes = 'admin_reportes';
  static const adminPerfil = 'admin_perfil';
}

/// Un recorrido por cada vista de la app. Una cuenta que tiene las dos ve
/// cada uno la primera vez que entra a esa vista.
enum OnboardingTour {
  alumno([
    TourStep(
      objetivo: TourIds.proximaClase,
      titulo: 'Tu próxima clase',
      texto:
          'Aquí ves la clase que viene. Ese día confirmas tu asistencia '
          'desde aquí, hasta 20 minutos después de que termine.',
    ),
    TourStep(
      objetivo: TourIds.resumenClases,
      titulo: 'Tus números',
      texto:
          'Cuántas clases llevas asistidas, agendadas y perdidas. En «Ver '
          'historial» está el detalle.',
    ),
    TourStep(
      objetivo: TourIds.miCamino,
      titulo: 'Mi Camino',
      texto:
          'Cada clase a la que asistes te acerca al siguiente rango. Toca la '
          'tarjeta para ver tu racha y tus misiones.',
    ),
    TourStep(
      objetivo: TourIds.agendar,
      titulo: 'Reserva tu clase',
      texto: 'Elige el día y la hora, y asegura tu cupo.',
    ),
    TourStep(
      objetivo: TourIds.escanear,
      titulo: 'Escanea el QR',
      texto:
          'En el gimnasio, escanea el código para marcar tu asistencia. Es '
          'otra forma de confirmar.',
    ),
    TourStep(
      objetivo: TourIds.misClases,
      titulo: 'Mis clases',
      texto:
          'Revisa tus reservas, cancela si no puedes ir y mira la foto de las '
          'clases a las que fuiste.',
    ),
    TourStep(
      objetivo: TourIds.pagos,
      titulo: 'Pagos',
      texto:
          'Paga tu mensualidad por transferencia o en efectivo y revisa hasta '
          'cuándo estás al día.',
    ),
    TourStep(
      objetivo: TourIds.campana,
      titulo: 'Avisos del gimnasio',
      texto: 'Clases suspendidas y novedades. El número rojo es lo nuevo.',
      radio: 999,
    ),
    TourStep(
      objetivo: TourIds.perfil,
      titulo: 'Tu perfil',
      texto:
          'Tu foto, tus datos y tu contraseña. En Ajustes puedes repetir este '
          'recorrido cuando quieras.',
      radio: 999,
    ),
  ]),
  admin([
    TourStep(
      objetivo: TourIds.adminResumen,
      titulo: 'El día de un vistazo',
      texto:
          'Asistencias, clases, alumnos nuevos e ingresos del mes. Se '
          'actualiza solo.',
    ),
    TourStep(
      objetivo: TourIds.adminAlertas,
      titulo: 'Alertas importantes',
      texto: 'Lo que necesita tu atención, como una clase casi llena.',
    ),
    TourStep(
      objetivo: TourIds.adminQr,
      titulo: 'Código QR',
      texto:
          'Muéstralo en pantalla o imprímelo. Los alumnos lo escanean para '
          'marcar su asistencia.',
      radio: 999,
    ),
    TourStep(
      objetivo: TourIds.adminCampana,
      titulo: 'Inscripciones',
      texto:
          'Quién se inscribió a las clases, lo más reciente primero. El '
          'número rojo es lo nuevo.',
      radio: 999,
    ),
    TourStep(
      objetivo: TourIds.adminAlumnos,
      titulo: 'Alumnos',
      texto: 'Busca a un alumno y revisa su historial de clases.',
    ),
    TourStep(
      objetivo: TourIds.adminPagos,
      titulo: 'Pagos',
      texto:
          'Confirma los pagos de los alumnos. Para registrar uno que ya '
          'recibiste, entra a su ficha en Alumnos.',
    ),
    TourStep(
      objetivo: TourIds.adminClases,
      titulo: 'Clases',
      texto:
          'Pasa lista, agrega a quien llegó sin reserva, sube la foto de la '
          'clase o suspéndela.',
    ),
    TourStep(
      objetivo: TourIds.adminReportes,
      titulo: 'Reportes',
      texto: 'Cómo va el gimnasio por día, por semana y por mes.',
    ),
    TourStep(
      objetivo: TourIds.adminPerfil,
      titulo: 'Perfil',
      texto:
          'Publica anuncios y crea administradores. En Ajustes puedes repetir '
          'este recorrido cuando quieras.',
    ),
  ]);

  final List<TourStep> pasos;

  const OnboardingTour(this.pasos);
}
