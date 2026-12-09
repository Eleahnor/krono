import '../../core/constants/horario_academico.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/fechas.dart';
import '../models/academico.dart';
import '../models/cita.dart';
import '../models/usuario.dart';

/// Intervalo semanal ocupado (clase de un alumno o profesor).
typedef BloqueSemanal = ({int dia, int inicio, int fin});

/// Intervalo concreto ocupado en la agenda de un profesor.
typedef Ocupado = ({String citaId, DateTime inicio, DateTime fin});

/// Reglas de negocio del ciclo de vida de una cita.
///
/// Es código Dart puro (sin Flutter ni base de datos): recibe el estado actual
/// y devuelve la nueva versión de la cita o lanza [AppException]. Así se puede
/// probar de forma aislada (ver `test/reglas_cita_test.dart`).
class ReglasCita {
  final DateTime ahora;

  const ReglasCita(this.ahora);

  // ---------------------------------------------------------------------------
  // Disponibilidad (RF-16, RF-20, RN-08)
  // ---------------------------------------------------------------------------

  DateTime get limiteAgenda =>
      ahora.add(const Duration(days: HorarioAcademico.diasMaximosAgenda));

  /// Huecos libres del profesor entre [desde] y [desde] + [dias].
  List<DateTime> huecosDisponibles({
    required Usuario profesor,
    required List<Franja> franjas,
    required List<Ocupado> ocupados,
    List<BloqueSemanal> bloqueos = const [],
    required DateTime desde,
    int dias = 14,
    int duracion = HorarioAcademico.duracionCitaMinutos,
  }) {
    final minimo = ahora.add(Duration(hours: profesor.anticipacionHoras));
    final resultado = <DateTime>[];
    final inicio = Fechas.soloDia(desde);
    for (var d = 0; d < dias; d++) {
      final dia = DateTime(inicio.year, inicio.month, inicio.day + d);
      if (dia.isAfter(limiteAgenda)) break;
      for (final franja in franjas.where((f) => f.diaSemana == dia.weekday)) {
        final fin = Fechas.minutos(franja.horaFin);
        for (var t = Fechas.minutos(franja.horaInicio); t + duracion <= fin; t += duracion) {
          final hueco = DateTime(dia.year, dia.month, dia.day, t ~/ 60, t % 60);
          if (hueco.isBefore(minimo) || hueco.isAfter(limiteAgenda)) continue;
          if (_chocaConOcupados(hueco, duracion, ocupados)) continue;
          if (_chocaConBloqueos(hueco, duracion, bloqueos)) continue;
          resultado.add(hueco);
        }
      }
    }
    resultado.sort();
    return resultado;
  }

  /// Valida una nueva solicitud (o el cambio de horario de una existente).
  void validarHorario({
    required Usuario profesor,
    required DateTime fecha,
    required List<Franja> franjas,
    required List<Ocupado> ocupados,
    List<BloqueSemanal> bloqueos = const [],
    int duracion = HorarioAcademico.duracionCitaMinutos,
    bool exigirFranja = true,
    bool exigirAnticipacion = true,
    String? ignorarCitaId,
  }) {
    if (!fecha.isAfter(ahora)) {
      throw const AppException('No puedes agendar en una fecha u hora pasada.');
    }
    if (fecha.isAfter(limiteAgenda)) {
      throw const AppException(
        'Solo puedes agendar dentro del semestre vigente (180 días).',
      );
    }
    if (exigirAnticipacion &&
        fecha.isBefore(ahora.add(Duration(hours: profesor.anticipacionHoras)))) {
      throw AppException(
        '${profesor.nombreMostrar} pide al menos '
        '${profesor.anticipacionHoras} h de anticipación.',
      );
    }
    if (exigirFranja && !dentroDeFranja(fecha, duracion, franjas)) {
      throw const AppException(
        'El horario está fuera de la disponibilidad del profesor.',
      );
    }
    final otros = ocupados.where((o) => o.citaId != ignorarCitaId).toList();
    if (_chocaConOcupados(fecha, duracion, otros)) {
      throw const ConflictoException('Ese horario ya está ocupado.');
    }
    if (_chocaConBloqueos(fecha, duracion, bloqueos)) {
      throw const AppException('El horario choca con una clase.');
    }
  }

  static bool dentroDeFranja(DateTime fecha, int duracion, List<Franja> franjas) {
    final inicio = fecha.hour * 60 + fecha.minute;
    final fin = inicio + duracion;
    return franjas.any(
      (f) =>
          f.diaSemana == fecha.weekday &&
          inicio >= Fechas.minutos(f.horaInicio) &&
          fin <= Fechas.minutos(f.horaFin),
    );
  }

  /// Intervalos que ocupan las citas activas (incluye propuestas de reagenda).
  static List<Ocupado> ocupadosDe(Iterable<Cita> citas) => [
        for (final c in citas.where((c) => c.estado.ocupaHorario)) ...[
          (citaId: c.id, inicio: c.fechaHora, fin: c.fin),
          if (c.estado == EstadoCita.reagendada && c.propuestaFecha != null)
            (
              citaId: c.id,
              inicio: c.propuestaFecha!,
              fin: c.propuestaFecha!.add(Duration(minutes: c.duracionMin)),
            ),
        ],
      ];

  bool _chocaConOcupados(DateTime inicio, int duracion, List<Ocupado> ocupados) {
    final fin = inicio.add(Duration(minutes: duracion));
    return ocupados.any((o) => inicio.isBefore(o.fin) && o.inicio.isBefore(fin));
  }

  bool _chocaConBloqueos(DateTime inicio, int duracion, List<BloqueSemanal> bloqueos) {
    final m = inicio.hour * 60 + inicio.minute;
    return bloqueos.any(
      (b) => b.dia == inicio.weekday && Fechas.traslapan(m, m + duracion, b.inicio, b.fin),
    );
  }

  /// Fechas semanales para una cita recurrente dentro del semestre (RF-20).
  List<DateTime> fechasRecurrentes(DateTime primera, int semanas) => [
        for (var i = 0; i < semanas; i++) primera.add(Duration(days: 7 * i)),
      ].where((f) => !f.isAfter(limiteAgenda)).toList();

  /// Etiqueta de contexto de la solicitud (RF-18).
  static ContextoCita contextoPara({
    required bool esEquipoTT,
    required bool esTutorado,
    required bool esDeClase,
  }) {
    if (esEquipoTT) return ContextoCita.equipoTT;
    if (esDeClase) return ContextoCita.clase;
    if (esTutorado) return ContextoCita.tutorado;
    return ContextoCita.otro;
  }

  // ---------------------------------------------------------------------------
  // Transiciones de estado (RF-20)
  // ---------------------------------------------------------------------------

  Cita aceptar(Cita c, String profesorId, {String? mensaje}) {
    _exigirProfesor(c, profesorId);
    if (c.estado != EstadoCita.pendiente) {
      throw const ConflictoException('Esta solicitud ya fue respondida.');
    }
    if (!c.fechaHora.isAfter(ahora)) {
      throw const AppException('La fecha de la solicitud ya pasó.');
    }
    return c.copyWith(
      estado: EstadoCita.aceptada,
      respuesta: _limpio(mensaje),
      actualizadaEn: ahora,
    );
  }

  Cita rechazar(
    Cita c,
    String profesorId, {
    String? motivo,
    DateTime? contrapropuesta,
  }) {
    _exigirProfesor(c, profesorId);
    if (c.estado != EstadoCita.pendiente) {
      throw const ConflictoException('Esta solicitud ya fue respondida.');
    }
    if (contrapropuesta != null) _exigirFechaValida(contrapropuesta);
    return c.copyWith(
      estado: EstadoCita.rechazada,
      respuesta: _limpio(motivo),
      propuestaFecha: contrapropuesta,
      propuestaDeId: contrapropuesta == null ? null : profesorId,
      actualizadaEn: ahora,
    );
  }

  /// El alumno acepta la contrapropuesta enviada con un rechazo.
  Cita aceptarContrapropuesta(Cita c, String alumnoId) {
    if (c.solicitanteId != alumnoId) {
      throw const AppException('Solo quien solicitó la cita puede responder.');
    }
    final propuesta = c.propuestaFecha;
    if (c.estado != EstadoCita.rechazada || propuesta == null) {
      throw const AppException('Esta cita no tiene una contrapropuesta vigente.');
    }
    _exigirFechaValida(propuesta);
    return c.copyWith(
      estado: EstadoCita.aceptada,
      fechaHora: propuesta,
      propuestaFecha: null,
      propuestaDeId: null,
      actualizadaEn: ahora,
    );
  }

  /// Cualquiera de las partes propone otro horario para una cita aceptada.
  Cita proponerReagenda(
    Cita c,
    String usuarioId,
    DateTime nuevaFecha, {
    required int anticipacionHoras,
    String? mensaje,
  }) {
    final esProfesor = c.profesorId == usuarioId;
    if (!esProfesor && c.solicitanteId != usuarioId) {
      throw const AppException('Solo el profesor o el responsable pueden reagendar.');
    }
    if (c.estado != EstadoCita.aceptada) {
      throw const AppException('Solo se pueden reagendar citas aceptadas.');
    }
    if (!esProfesor) _exigirAnticipacion(c, anticipacionHoras, 'reagendar');
    _exigirFechaValida(nuevaFecha);
    return c.copyWith(
      estado: EstadoCita.reagendada,
      propuestaFecha: nuevaFecha,
      propuestaDeId: usuarioId,
      respuesta: _limpio(mensaje),
      actualizadaEn: ahora,
    );
  }

  /// La contraparte acepta o rechaza la propuesta de reagenda.
  Cita responderReagenda(Cita c, String usuarioId, {required bool aceptar}) {
    final propuesta = c.propuestaFecha;
    if (c.estado != EstadoCita.reagendada || propuesta == null) {
      throw const ConflictoException('No hay una propuesta de horario pendiente.');
    }
    final propusoProfesor = c.propuestaDeId == c.profesorId;
    final puedeResponder =
        propusoProfesor ? c.solicitanteId == usuarioId : c.profesorId == usuarioId;
    if (!puedeResponder) {
      throw const AppException('La propuesta debe responderla la otra parte.');
    }
    if (aceptar) _exigirFechaValida(propuesta);
    return c.copyWith(
      estado: EstadoCita.aceptada,
      fechaHora: aceptar ? propuesta : c.fechaHora,
      propuestaFecha: null,
      propuestaDeId: null,
      actualizadaEn: ahora,
    );
  }

  Cita cancelar(
    Cita c,
    String usuarioId, {
    required int anticipacionHoras,
    String? motivo,
  }) {
    final esProfesor = c.profesorId == usuarioId;
    if (!esProfesor && c.solicitanteId != usuarioId) {
      throw const AppException('Solo el profesor o el responsable pueden cancelar.');
    }
    if (c.estado.esTerminal) {
      throw const AppException('Esta cita ya no se puede cancelar.');
    }
    if (!esProfesor && c.estado != EstadoCita.pendiente && c.estado != EstadoCita.rechazada) {
      _exigirAnticipacion(c, anticipacionHoras, 'cancelar');
    }
    return c.copyWith(
      estado: EstadoCita.cancelada,
      respuesta: _limpio(motivo) ?? c.respuesta,
      propuestaFecha: null,
      propuestaDeId: null,
      actualizadaEn: ahora,
    );
  }

  // ---------------------------------------------------------------------------
  // Cierre mutuo, encuesta y asistencia (RN-09, RF-24, RF-25)
  // ---------------------------------------------------------------------------

  bool puedeCerrar(Cita c) =>
      c.estado == EstadoCita.aceptada && !ahora.isBefore(c.fechaHora);

  /// ¿Puede [usuarioId] responder la encuesta de cierre?
  ///
  /// Participan el profesor y el responsable. En convocatorias del profesor
  /// (RF-19, el profesor es el solicitante) responde cualquier asistente.
  static bool participaEnCierre(Cita c, String usuarioId) =>
      usuarioId == c.profesorId ||
      usuarioId == c.solicitanteId ||
      (c.solicitanteId == c.profesorId && c.alumnoIds.contains(usuarioId));

  /// Registra la encuesta de una de las partes. Pasa a Finalizada cuando
  /// ambas partes (profesor y alumnos) ya respondieron (RN-09).
  Cita registrarCierre(Cita c, CierreCita cierre) {
    if (!participaEnCierre(c, cierre.usuarioId)) {
      throw const AppException('Solo el profesor y el responsable cierran la cita.');
    }
    if (!puedeCerrar(c)) {
      throw const AppException('La cita se cierra cuando ya comenzó y está aceptada.');
    }
    if (c.cierreDe(cierre.usuarioId) != null) {
      throw const ConflictoException('Ya respondiste la encuesta de esta cita.');
    }
    final cierres = [...c.cierres, cierre];
    final ladoProfesor = cierres.any((x) => x.usuarioId == c.profesorId);
    final ladoAlumno = cierres.any(
      (x) => x.usuarioId != c.profesorId && participaEnCierre(c, x.usuarioId),
    );
    return c.copyWith(
      cierres: cierres,
      estado: ladoProfesor && ladoAlumno ? EstadoCita.finalizada : c.estado,
      actualizadaEn: ahora,
    );
  }

  /// El alumno reporta que la cita no se realizó (RF-24).
  Cita reportarNoRealizada(Cita c, String alumnoId, {String? detalle}) {
    if (!c.alumnoIds.contains(alumnoId) && c.solicitanteId != alumnoId) {
      throw const AppException('Solo los asistentes pueden reportar la cita.');
    }
    if (!puedeCerrar(c)) {
      throw const AppException('Solo puedes reportar una cita aceptada que ya inició.');
    }
    final texto = _limpio(detalle);
    return c.copyWith(
      estado: EstadoCita.cancelada,
      respuesta: 'No se realizó (reportado por un alumno)${texto == null ? '' : ': $texto'}',
      actualizadaEn: ahora,
    );
  }

  static const vigenciaQr = Duration(seconds: 45);
  static const prefijoQr = 'escomeet:asistencia';

  /// El profesor genera (o renueva) el QR dinámico de asistencia.
  Cita generarQr(Cita c, String profesorId, String token) {
    _exigirProfesor(c, profesorId);
    if (c.estado != EstadoCita.aceptada) {
      throw const AppException('Solo se registra asistencia de citas aceptadas.');
    }
    if (ahora.isBefore(c.fechaHora.subtract(const Duration(minutes: 15)))) {
      throw const AppException('El QR se habilita 15 minutos antes de la cita.');
    }
    return c.copyWith(qrToken: token, qrExpira: ahora.add(vigenciaQr), actualizadaEn: ahora);
  }

  static String contenidoQr(Cita c) => '$prefijoQr:${c.id}:${c.qrToken}';

  static ({String citaId, String token})? leerQr(String contenido) {
    final partes = contenido.trim().split(':');
    if (partes.length != 4 || '${partes[0]}:${partes[1]}' != prefijoQr) return null;
    return (citaId: partes[2], token: partes[3]);
  }

  Cita registrarAsistencia(Cita c, String alumnoId, String token) {
    if (!c.alumnoIds.contains(alumnoId) && c.solicitanteId != alumnoId) {
      throw const AppException('No estás registrado en esta cita.');
    }
    final expira = c.qrExpira;
    if (c.qrToken == null || c.qrToken != token || expira == null || ahora.isAfter(expira)) {
      throw const AppException('El código QR expiró. Pide al profesor que lo actualice.');
    }
    if (c.asistentes.contains(alumnoId)) return c;
    return c.copyWith(asistentes: [...c.asistentes, alumnoId], actualizadaEn: ahora);
  }

  // ---------------------------------------------------------------------------

  void _exigirProfesor(Cita c, String profesorId) {
    if (c.profesorId != profesorId) {
      throw const AppException('No puedes gestionar esta cita.');
    }
  }

  void _exigirFechaValida(DateTime fecha) {
    if (!fecha.isAfter(ahora)) {
      throw const AppException('La fecha propuesta ya pasó.');
    }
    if (fecha.isAfter(limiteAgenda)) {
      throw const AppException('La fecha debe estar dentro del semestre (180 días).');
    }
  }

  void _exigirAnticipacion(Cita c, int horas, String accion) {
    if (c.fechaHora.difference(ahora) < Duration(hours: horas)) {
      throw AppException('Solo puedes $accion con al menos $horas h de anticipación.');
    }
  }

  static String? _limpio(String? texto) {
    final t = texto?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }
}
