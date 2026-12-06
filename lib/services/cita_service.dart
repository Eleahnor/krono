import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/seed_data.dart';
import '../models/cita.dart';
import 'equipo_service.dart';
import 'notificacion_service.dart';
import 'recordatorio_service.dart';

class CitaService extends ChangeNotifier {
  static const _storageKey = 'krono_citas_v2';
  final List<Cita> _citas = [];
  final NotificacionService _notificaciones;
  final EquipoService? _equipos;
  final RecordatorioService? _recordatorios;
  Future<void> _syncRecordatoriosPendiente = Future<void>.value();

  CitaService({
    NotificacionService? notificaciones,
    EquipoService? equipos,
    RecordatorioService? recordatorios,
  }) : _notificaciones = notificaciones ?? NotificacionService(),
       _equipos = equipos,
       _recordatorios = recordatorios {
    _citas.addAll(SeedData.citasIniciales());
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_storageKey);
    if (stored != null) {
      final decoded = jsonDecode(stored) as List;
      _citas
        ..clear()
        ..addAll(
          decoded.map((value) => Cita.fromMap(value as Map<String, dynamic>)),
        );
    }
    await _recordatorios?.sincronizarCitas(
      _citas,
      _notificaciones,
      solicitarPermiso: false,
    );
  }

  List<Cita> citasDeAlumno(String id) =>
      _citas.where((c) => c.participantes.contains(id)).toList()
        ..sort((a, b) => a.fechaHora.compareTo(b.fechaHora));

  List<Cita> citasDeProfesor(String id) =>
      _citas.where((c) => c.profesorId == id).toList()
        ..sort((a, b) => a.fechaHora.compareTo(b.fechaHora));

  bool _alumnoInscritoConProfesor(String alumnoId, String profesorId) {
    final gIds = SeedData.inscripciones[alumnoId] ?? [];
    return gIds.any((gid) => SeedData.grupoPorId(gid).profesorId == profesorId);
  }

  /// Crea cita. Devuelve null si OK, o un mensaje de error.
  String? crearCita({
    required String alumnoId,
    required String grupoId,
    required DateTime fechaHora,
    required String motivo,
  }) {
    final g = SeedData.grupoPorId(grupoId);
    if (!_alumnoInscritoConProfesor(alumnoId, g.profesorId)) {
      return 'No estás inscrito con este profesor.';
    }
    if (fechaHora.isBefore(DateTime.now())) {
      return 'Selecciona una fecha futura.';
    }
    _citas.add(
      Cita(
        id: 'C${DateTime.now().microsecondsSinceEpoch}',
        alumnoId: alumnoId,
        profesorId: g.profesorId,
        grupoId: grupoId,
        fechaHora: fechaHora,
        motivo: motivo,
      ),
    );
    _notificar(
      usuarioId: g.profesorId,
      citaId: _citas.last.id,
      titulo: 'Nueva solicitud de cita',
      mensaje: 'Un alumno solicita una cita para ${_fecha(fechaHora)}.',
    );
    _citasCambiaron();
    return null;
  }

  String? crearCitaEquipo({
    required String equipoId,
    required String liderId,
    required String grupoId,
    required DateTime fechaHora,
    required String motivo,
  }) {
    final equipo = _equipos?.porId(equipoId);
    if (equipo == null) return 'Equipo no encontrado.';
    if (equipo.liderId != liderId) {
      return 'Solo el líder puede agendar citas para el equipo.';
    }
    if (!_equipos!
        .gruposCompartidos(equipo.integrantesIds, equipo.materiaId)
        .any((grupo) => grupo.id == grupoId)) {
      return 'El equipo no cursa un grupo común con ese profesor.';
    }
    if (fechaHora.isBefore(DateTime.now())) {
      return 'Selecciona una fecha futura.';
    }
    final grupo = SeedData.grupoPorId(grupoId);
    _citas.add(
      Cita(
        id: 'C${DateTime.now().microsecondsSinceEpoch}',
        alumnoId: liderId,
        alumnoIds: equipo.integrantesIds,
        equipoId: equipo.id,
        profesorId: grupo.profesorId,
        grupoId: grupoId,
        fechaHora: fechaHora,
        motivo: motivo,
      ),
    );
    final cita = _citas.last;
    _notificar(
      usuarioId: grupo.profesorId,
      citaId: cita.id,
      titulo: 'Solicitud de cita de equipo',
      mensaje: '${equipo.nombre} solicita una cita para ${_fecha(fechaHora)}.',
    );
    for (final alumnoId in equipo.integrantesIds.where((id) => id != liderId)) {
      _notificar(
        usuarioId: alumnoId,
        citaId: cita.id,
        titulo: 'Solicitud de cita de tu equipo',
        mensaje:
            '${equipo.nombre} solicitó una cita para ${_fecha(fechaHora)}.',
      );
    }
    _citasCambiaron();
    return null;
  }

  /// Respuesta del profesor. Devuelve null si OK o mensaje de error.
  String? responder({
    required String citaId,
    required String profesorId,
    required EstadoCita nuevoEstado,
    String? respuesta,
  }) {
    if (nuevoEstado != EstadoCita.aceptada &&
        nuevoEstado != EstadoCita.rechazada) {
      return 'Respuesta de cita no válida.';
    }
    final i = _citas.indexWhere((c) => c.id == citaId);
    if (i < 0) return 'Cita no encontrada.';
    final c = _citas[i];
    if (c.profesorId != profesorId) return 'No puedes gestionar esta cita.';
    if (!_alumnoInscritoConProfesor(c.alumnoId, profesorId)) {
      return 'El alumno no está inscrito en tus materias.';
    }
    if (c.estado != EstadoCita.pendiente) {
      return 'Esta cita ya fue respondida.';
    }
    _citas[i] = c.copyWith(estado: nuevoEstado, respuestaProfesor: respuesta);
    _notificarParticipantes(
      c,
      titulo: nuevoEstado == EstadoCita.aceptada
          ? 'Cita aceptada'
          : 'Solicitud rechazada',
      mensaje: respuesta?.trim().isNotEmpty == true
          ? respuesta!.trim()
          : 'El profesor ${nuevoEstado == EstadoCita.aceptada ? 'aceptó' : 'rechazó'} tu solicitud.',
    );
    _citasCambiaron();
    return null;
  }

  /// Propone una nueva fecha. El horario confirmado no cambia hasta aceptarse.
  String? proponerReagendacion({
    required String citaId,
    required String solicitanteId,
    required DateTime fechaHora,
    String? mensaje,
  }) {
    final i = _citas.indexWhere((c) => c.id == citaId);
    if (i < 0) return 'Cita no encontrada.';
    final c = _citas[i];
    final esProfesor = c.profesorId == solicitanteId;
    final esAlumno = c.participantes.contains(solicitanteId);
    if (!esProfesor && !esAlumno) return 'No puedes gestionar esta cita.';
    if (!_alumnoInscritoConProfesor(c.alumnoId, c.profesorId)) {
      return 'El alumno ya no está inscrito con este profesor.';
    }
    if (fechaHora.isBefore(DateTime.now())) {
      return 'Selecciona una fecha futura.';
    }

    final esContraPropuesta = esProfesor
        ? c.estado == EstadoCita.reagendacionPendienteAlumno
        : c.estado == EstadoCita.reagendacionPendienteProfesor;
    final esEdicionDePropuesta = esProfesor
        ? c.estado == EstadoCita.reagendacionPendienteProfesor
        : c.estado == EstadoCita.reagendacionPendienteAlumno;
    final estadoPermitido =
        c.estado == EstadoCita.aceptada ||
        (esProfesor && c.estado == EstadoCita.pendiente) ||
        esContraPropuesta ||
        esEdicionDePropuesta;
    if (!estadoPermitido) {
      return 'Esta cita no admite una nueva propuesta en su estado actual.';
    }

    final base = esContraPropuesta || esEdicionDePropuesta
        ? c.estadoBaseReagendacion ?? EstadoCita.aceptada
        : c.estado;
    _citas[i] = c.copyWith(
      estado: esProfesor
          ? EstadoCita.reagendacionPendienteProfesor
          : EstadoCita.reagendacionPendienteAlumno,
      fechaHoraPropuesta: fechaHora,
      mensajeReagendacion: mensaje?.trim().isEmpty == true
          ? null
          : mensaje?.trim(),
      estadoBaseReagendacion: base,
      respuestaProfesor: null,
    );
    final destinatarios = {c.profesorId, ...c.participantes};
    for (final destinatario in destinatarios) {
      if (destinatario == solicitanteId) continue;
      _notificar(
        usuarioId: destinatario,
        citaId: c.id,
        titulo: esProfesor
            ? 'Propuesta de nuevo horario'
            : 'Contrapropuesta de horario',
        mensaje:
            'Se propone ${_fecha(fechaHora)}${mensaje?.trim().isNotEmpty == true ? ': ${mensaje!.trim()}' : '.'}',
      );
    }
    _citasCambiaron();
    return null;
  }

  String? aceptarReagendacion({
    required String citaId,
    required String respondedorId,
  }) {
    final i = _citas.indexWhere((c) => c.id == citaId);
    if (i < 0) return 'Cita no encontrada.';
    final c = _citas[i];
    final esPropuestaProfesor =
        c.estado == EstadoCita.reagendacionPendienteProfesor;
    final esPropuestaAlumno =
        c.estado == EstadoCita.reagendacionPendienteAlumno;
    if (!esPropuestaProfesor && !esPropuestaAlumno) {
      return 'No hay una reagendación pendiente.';
    }
    final esRespondedorValido = esPropuestaProfesor
        ? c.participantes.contains(respondedorId)
        : c.profesorId == respondedorId;
    if (!esRespondedorValido) return 'No puedes gestionar esta cita.';
    if (!_alumnoInscritoConProfesor(c.alumnoId, c.profesorId)) {
      return 'El alumno ya no está inscrito con este profesor.';
    }
    final propuesta = c.fechaHoraPropuesta;
    if (propuesta == null) return 'La propuesta no tiene una fecha válida.';
    if (propuesta.isBefore(DateTime.now())) {
      return 'La fecha propuesta ya pasó. Solicita un nuevo horario.';
    }

    _citas[i] = c.copyWith(
      estado: EstadoCita.aceptada,
      fechaHora: propuesta,
      fechaHoraPropuesta: null,
      mensajeReagendacion: null,
      estadoBaseReagendacion: null,
    );
    final destinatarios = {c.profesorId, ...c.participantes};
    for (final destinatario in destinatarios) {
      if (destinatario == respondedorId) continue;
      _notificar(
        usuarioId: destinatario,
        citaId: c.id,
        titulo: 'Reagendación aceptada',
        mensaje: 'La cita quedó confirmada para ${_fecha(propuesta)}.',
      );
    }
    _citasCambiaron();
    return null;
  }

  String? rechazarReagendacion({
    required String citaId,
    required String respondedorId,
    String? respuesta,
  }) {
    final i = _citas.indexWhere((c) => c.id == citaId);
    if (i < 0) return 'Cita no encontrada.';
    final c = _citas[i];
    if (!_alumnoInscritoConProfesor(c.alumnoId, c.profesorId)) {
      return 'El alumno ya no está inscrito con este profesor.';
    }
    final esPropuestaProfesor =
        c.estado == EstadoCita.reagendacionPendienteProfesor;
    final esPropuestaAlumno =
        c.estado == EstadoCita.reagendacionPendienteAlumno;
    if (!esPropuestaProfesor && !esPropuestaAlumno) {
      return 'No hay una reagendación pendiente.';
    }
    final esRespondedorValido = esPropuestaProfesor
        ? c.participantes.contains(respondedorId)
        : c.profesorId == respondedorId;
    if (!esRespondedorValido) return 'No puedes gestionar esta cita.';

    _citas[i] = c.copyWith(
      estado: c.estadoBaseReagendacion ?? EstadoCita.aceptada,
      fechaHoraPropuesta: null,
      mensajeReagendacion: null,
      estadoBaseReagendacion: null,
      respuestaProfesor: esPropuestaProfesor ? respuesta : c.respuestaProfesor,
    );
    final destinatarios = {c.profesorId, ...c.participantes};
    for (final destinatario in destinatarios) {
      if (destinatario == respondedorId) continue;
      _notificar(
        usuarioId: destinatario,
        citaId: c.id,
        titulo: 'Propuesta de horario rechazada',
        mensaje: respuesta?.trim().isNotEmpty == true
            ? respuesta!.trim()
            : 'La otra persona rechazó el horario propuesto. Se mantiene la fecha anterior.',
      );
    }
    _citasCambiaron();
    return null;
  }

  String? cancelarPorAlumno(String citaId, String alumnoId) {
    final i = _citas.indexWhere(
      (c) => c.id == citaId && c.participantes.contains(alumnoId),
    );
    if (i < 0) return 'Cita no encontrada.';
    final c = _citas[i];
    if (c.estado == EstadoCita.cancelada || c.estado == EstadoCita.rechazada) {
      return 'Esta cita ya no se puede cancelar.';
    }
    _citas[i] = c.copyWith(
      estado: EstadoCita.cancelada,
      fechaHoraPropuesta: null,
      mensajeReagendacion: null,
      estadoBaseReagendacion: null,
    );
    for (final destinatario in {c.profesorId, ...c.participantes}) {
      if (destinatario == alumnoId) continue;
      _notificar(
        usuarioId: destinatario,
        citaId: c.id,
        titulo: 'Cita cancelada',
        mensaje: 'El alumno canceló la cita del ${_fecha(c.fechaHora)}.',
      );
    }
    _citasCambiaron();
    return null;
  }

  void _notificar({
    required String usuarioId,
    required String citaId,
    required String titulo,
    required String mensaje,
  }) {
    _notificaciones.agregar(
      usuarioId: usuarioId,
      citaId: citaId,
      titulo: titulo,
      mensaje: mensaje,
    );
  }

  void _notificarParticipantes(
    Cita cita, {
    required String titulo,
    required String mensaje,
  }) {
    for (final alumnoId in cita.participantes) {
      _notificar(
        usuarioId: alumnoId,
        citaId: cita.id,
        titulo: titulo,
        mensaje: mensaje,
      );
    }
  }

  void _citasCambiaron() {
    notifyListeners();
    unawaited(_guardar());
    final recordatorios = _recordatorios;
    if (recordatorios != null) {
      _syncRecordatoriosPendiente = _syncRecordatoriosPendiente
          .then(
            (_) => recordatorios.sincronizarCitas(
              List.unmodifiable(_citas),
              _notificaciones,
            ),
          )
          .catchError((Object error, StackTrace stackTrace) {
            debugPrint(
              'No se pudieron programar recordatorios: $error\n$stackTrace',
            );
          });
    }
  }

  Future<void> _guardar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(_citas.map((cita) => cita.toMap()).toList()),
      );
    } catch (error, stackTrace) {
      debugPrint('No se pudieron guardar las citas: $error\n$stackTrace');
    }
  }

  String _fecha(DateTime fecha) {
    final f = fecha.toLocal();
    String dos(int valor) => valor.toString().padLeft(2, '0');
    return '${dos(f.day)}/${dos(f.month)}/${f.year} ${dos(f.hour)}:${dos(f.minute)}';
  }
}
