import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/utils/fechas.dart';
import '../../../data/providers.dart';
import '../../../domain/models/catalogo.dart';
import '../../../domain/models/cita.dart';
import '../../../domain/models/social.dart';
import '../../../domain/models/usuario.dart';
import '../../../domain/repositories/repositorios.dart';
import '../../../domain/rules/reglas_cita.dart';
import '../../../domain/rules/reglas_tt.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';

/// Datos capturados al solicitar una cita (RF-17, RF-18, RF-19).
class SolicitudCita {
  final Usuario profesor;
  final DateTime fecha;
  final PropositoCita proposito;
  final String? propositoOtro;
  final String motivo;

  /// Asistentes (incluye al solicitante).
  final List<String> alumnoIds;
  final String? grupoId;
  final String? ttId;
  final String? equipoId;

  /// 1 = cita puntual; >1 = recurrente semanal (RF-20).
  final int semanas;

  const SolicitudCita({
    required this.profesor,
    required this.fecha,
    required this.proposito,
    required this.motivo,
    required this.alumnoIds,
    this.propositoOtro,
    this.grupoId,
    this.ttId,
    this.equipoId,
    this.semanas = 1,
  });
}

/// Resultado de una solicitud (las recurrentes pueden crear solo algunas).
typedef ResultadoSolicitud = ({int creadas, int omitidas, String? aviso});

/// Citas en las que participa el usuario actual.
final citasProvider = AsyncNotifierProvider<CitasViewModel, List<Cita>>(CitasViewModel.new);

/// Una cita concreta (se actualiza al cambiar la lista).
final citaPorIdProvider = Provider.family<Cita?, String>((ref, id) {
  final citas = ref.watch(citasProvider).value ?? const [];
  return citas.where((c) => c.id == id).firstOrNull;
});

/// Alertas personalizadas del usuario actual (RF-21).
final alertasProvider = FutureProvider<List<AlertaPersonalizada>>((ref) async {
  ref.watch(versionDatosProvider);
  final yo = ref.watch(sesionProvider).value;
  if (yo == null) return [];
  return (await ref.read(alertaRepoProvider).todos()).where((a) => a.usuarioId == yo.id).toList();
});

class CitasViewModel extends AsyncNotifier<List<Cita>> {
  final _random = Random.secure();

  CitaRepository get _repo => ref.read(citaRepositoryProvider);
  DateTime get _ahora => ref.read(relojProvider)();
  ReglasCita get _reglas => ReglasCita(_ahora);
  Usuario get _yo => ref.read(usuarioActualProvider);

  @override
  Future<List<Cita>> build() async {
    ref.watch(versionDatosProvider);
    final yo = ref.watch(sesionProvider).value;
    if (yo == null) return [];
    final mias = (await ref.read(citaRepositoryProvider).todos())
        .where((c) => c.esParticipante(yo.id))
        .toList()
      ..sort((a, b) => a.fechaHora.compareTo(b.fechaHora));
    unawaited(_programarRecordatorios(yo, mias));
    return mias;
  }

  Future<void> _programarRecordatorios(Usuario yo, List<Cita> citas) async {
    try {
      final alertas = (await ref.read(alertaRepoProvider).todos())
          .where((a) => a.usuarioId == yo.id)
          .toList();
      await ref.read(recordatoriosProvider).sincronizar(
            usuarioId: yo.id,
            citas: citas,
            alertas: alertas,
          );
    } catch (e) {
      debugPrint('No se pudieron programar recordatorios: $e');
    }
  }

  void _refrescar() => ref.read(versionDatosProvider.notifier).incrementar();

  String _nuevoId(String prefijo) =>
      '$prefijo${_ahora.microsecondsSinceEpoch}${_random.nextInt(1 << 20)}';

  List<Cita> get _mias => state.value ?? const [];

  // ------------------------------------------------------------------ consultas

  /// Intervalos ocupados del profesor más las demás citas del usuario.
  Future<List<Ocupado>> _ocupados(String profesorId) async => [
        ...await _repo.ocupadosDe(profesorId),
        ...ReglasCita.ocupadosDe(_mias.where((c) => c.profesorId != profesorId)),
      ];

  /// Huecos libres para pedir cita con [profesor] (RF-16, RF-20).
  Future<List<DateTime>> huecos(Usuario profesor, {DateTime? desde, int dias = 14}) async {
    final cat = await ref.read(catalogoProvider.future);
    return _reglas.huecosDisponibles(
      profesor: profesor,
      franjas: cat.franjasDe(profesor.id),
      ocupados: await _ocupados(profesor.id),
      bloqueos: [...cat.bloqueosDe(profesor), ...cat.bloqueosDe(_yo)],
      desde: desde ?? _ahora,
      dias: dias,
    );
  }

  // ------------------------------------------------------------------ alta

  Future<ResultadoSolicitud> solicitar(SolicitudCita s) async {
    final yo = _yo;
    final cat = await ref.read(catalogoProvider.future);
    final tt = cat.tt(s.ttId);
    if (tt != null) {
      if (tt.responsable != yo.id) {
        throw const AppException('Solo el responsable del TT agenda citas del equipo.');
      }
      ReglasTT.validarNuevaCita(tt, s.profesor.id, _mias);
    }
    if (s.proposito == PropositoCita.otro && (s.propositoOtro?.trim().isEmpty ?? true)) {
      throw const AppException('Describe el propósito de la cita.');
    }

    final fechas = s.semanas > 1 ? _reglas.fechasRecurrentes(s.fecha, s.semanas) : [s.fecha];
    final serieId = fechas.length > 1 ? _nuevoId('S') : null;
    final contexto = ReglasCita.contextoPara(
      esEquipoTT: s.ttId != null,
      esDeClase: s.grupoId != null,
      esTutorado: yo.tutorId == s.profesor.id,
    );
    final franjas = cat.franjasDe(s.profesor.id);
    final bloqueos = [...cat.bloqueosDe(s.profesor), ...cat.bloqueosDe(yo)];
    var creadas = 0;
    String? aviso;

    for (final fecha in fechas) {
      try {
        _reglas.validarHorario(
          profesor: s.profesor,
          fecha: fecha,
          franjas: franjas,
          ocupados: await _ocupados(s.profesor.id),
          bloqueos: bloqueos,
        );
        final franja = franjas.where((f) => ReglasCita.dentroDeFranja(fecha, 30, [f])).firstOrNull;
        final cita = Cita(
          id: _nuevoId('C'),
          solicitanteId: yo.id,
          alumnoIds: {yo.id, ...s.alumnoIds}.toList(),
          profesorId: s.profesor.id,
          fechaHora: fecha,
          proposito: s.proposito,
          propositoOtro: s.propositoOtro?.trim(),
          contexto: contexto,
          grupoId: s.grupoId,
          ttId: s.ttId,
          equipoId: s.equipoId,
          motivo: s.motivo.trim(),
          lugar: franja?.lugar ?? s.profesor.cubiculo,
          serieId: serieId,
          creadoPor: yo.id,
          creadaEn: _ahora,
          actualizadaEn: _ahora,
        );
        await _repo.crear(cita);
        creadas++;
        await _notificar(
          cita,
          'Nueva solicitud de cita',
          '${cat.nombreDe(yo.id)} · ${cita.propositoTexto} · ${Fechas.corta(fecha)}',
          soloA: {s.profesor.id},
        );
        await _notificar(
          cita,
          'Te incluyeron en una cita',
          '${cat.nombreDe(yo.id)} solicitó ${cita.propositoTexto} con ${s.profesor.nombreMostrar}.',
          soloA: cita.alumnoIds.toSet(),
        );
      } on AppException catch (e) {
        if (fechas.length == 1) rethrow;
        aviso ??= '${Fechas.corta(fecha)}: ${e.mensaje}';
      }
    }
    _refrescar();
    return (creadas: creadas, omitidas: fechas.length - creadas, aviso: aviso);
  }

  /// El profesor convoca a todo un grupo (tutor grupal / asesoría grupal).
  Future<void> convocarGrupo({
    required String grupoId,
    required DateTime fecha,
    required String motivo,
    PropositoCita proposito = PropositoCita.asesoriaGrupal,
  }) async {
    final yo = _yo;
    final cat = await ref.read(catalogoProvider.future);
    // Inscritos por su horario o en la lista del profesor con cuenta (RF-09).
    final alumnos = cat.integrantesDeGrupo(grupoId);
    if (alumnos.isEmpty) throw const AppException('El grupo no tiene alumnos registrados.');
    _reglas.validarHorario(
      profesor: yo,
      fecha: fecha,
      franjas: const [],
      ocupados: await _ocupados(yo.id),
      bloqueos: cat.bloqueosDe(yo),
      exigirFranja: false,
      exigirAnticipacion: false,
    );
    final cita = Cita(
      id: _nuevoId('C'),
      solicitanteId: yo.id,
      alumnoIds: alumnos,
      profesorId: yo.id,
      fechaHora: fecha,
      proposito: proposito,
      contexto: ContextoCita.clase,
      grupoId: grupoId,
      motivo: motivo.trim(),
      lugar: yo.cubiculo,
      estado: EstadoCita.aceptada,
      creadoPor: yo.id,
      creadaEn: _ahora,
      actualizadaEn: _ahora,
    );
    await _repo.crear(cita);
    await _notificar(
      cita,
      'Convocatoria de ${yo.nombreMostrar}',
      '${cita.propositoTexto} · ${Fechas.corta(fecha)}',
    );
    _refrescar();
  }

  // ------------------------------------------------------------------ ciclo de vida

  Future<Cita> _actual(Cita c) async => await _repo.porId(c.id) ?? c;

  Future<void> _transicion(
    Cita cita,
    Cita Function(ReglasCita reglas, Cita actual) cambio, {
    required String titulo,
    required String Function(Cita nueva) mensaje,
  }) async {
    final anterior = await _actual(cita);
    final nueva = cambio(_reglas, anterior);
    final guardada = await _repo.actualizarSi(nueva, anterior);
    await _notificar(guardada, titulo, mensaje(guardada));
    _refrescar();
  }

  Future<void> aceptar(Cita c, {String? mensaje}) => _transicion(
        c,
        (r, a) => r.aceptar(a, _yo.id, mensaje: mensaje),
        titulo: 'Cita aceptada',
        mensaje: (n) => '${_yo.nombreMostrar} aceptó la cita del ${Fechas.corta(n.fechaHora)}.',
      );

  Future<void> rechazar(Cita c, {String? motivo, DateTime? contrapropuesta}) async {
    if (contrapropuesta != null) await _validarLibre(c, contrapropuesta);
    await _transicion(
      c,
      (r, a) => r.rechazar(a, _yo.id, motivo: motivo, contrapropuesta: contrapropuesta),
      titulo: 'Solicitud rechazada',
      mensaje: (n) => n.propuestaFecha == null
          ? 'La solicitud no fue aceptada.${motivo == null ? '' : ' $motivo'}'
          : 'Contrapropuesta: ${Fechas.corta(n.propuestaFecha!)}.',
    );
  }

  Future<void> aceptarContrapropuesta(Cita c) async {
    await _validarLibre(c, c.propuestaFecha!);
    await _transicion(
      c,
      (r, a) => r.aceptarContrapropuesta(a, _yo.id),
      titulo: 'Contrapropuesta aceptada',
      mensaje: (n) => 'La cita quedó para el ${Fechas.corta(n.fechaHora)}.',
    );
  }

  Future<void> proponerReagenda(Cita c, DateTime fecha, {String? mensaje}) async {
    final cat = await ref.read(catalogoProvider.future);
    final profesor = cat.usuario(c.profesorId)!;
    await _validarLibre(c, fecha, exigirFranja: _yo.id != c.profesorId);
    await _transicion(
      c,
      (r, a) => r.proponerReagenda(a, _yo.id, fecha,
          anticipacionHoras: profesor.anticipacionHoras, mensaje: mensaje),
      titulo: 'Propuesta de nuevo horario',
      mensaje: (n) => '${_yo.nombreMostrar} propone el ${Fechas.corta(fecha)}.',
    );
  }

  Future<void> responderReagenda(Cita c, {required bool aceptar}) async {
    if (aceptar) await _validarLibre(c, c.propuestaFecha!, exigirFranja: false);
    await _transicion(
      c,
      (r, a) => r.responderReagenda(a, _yo.id, aceptar: aceptar),
      titulo: aceptar ? 'Reagenda aceptada' : 'Reagenda rechazada',
      mensaje: (n) => aceptar
          ? 'Nuevo horario confirmado: ${Fechas.corta(n.fechaHora)}.'
          : 'Se mantiene el horario original: ${Fechas.corta(n.fechaHora)}.',
    );
  }

  Future<void> cancelar(Cita c, {String? motivo}) async {
    final cat = await ref.read(catalogoProvider.future);
    final profesor = cat.usuario(c.profesorId);
    await _transicion(
      c,
      (r, a) => r.cancelar(a, _yo.id,
          anticipacionHoras: profesor?.anticipacionHoras ?? 24, motivo: motivo),
      titulo: 'Cita cancelada',
      mensaje: (n) => '${_yo.nombreMostrar} canceló la cita del ${Fechas.corta(n.fechaHora)}.',
    );
  }

  /// Encuesta de cierre (RF-25, RN-09).
  Future<void> cerrar(
    Cita c, {
    required bool lugarRespetado,
    required bool duracionAdecuada,
    String? observaciones,
  }) =>
      _transicion(
        c,
        (r, a) => r.registrarCierre(
          a,
          CierreCita(
            usuarioId: _yo.id,
            realizada: true,
            lugarRespetado: lugarRespetado,
            duracionAdecuada: duracionAdecuada,
            observaciones: observaciones?.trim().isEmpty ?? true ? null : observaciones!.trim(),
            fecha: _ahora,
          ),
        ),
        titulo: 'Encuesta de cierre',
        mensaje: (n) => n.estado == EstadoCita.finalizada
            ? 'La cita quedó finalizada.'
            : '${_yo.nombreMostrar} confirmó la cita; falta tu encuesta.',
      );

  Future<void> reportarNoRealizada(Cita c, {String? detalle}) => _transicion(
        c,
        (r, a) => r.reportarNoRealizada(a, _yo.id, detalle: detalle),
        titulo: 'Cita reportada como no realizada',
        mensaje: (n) => n.respuesta ?? 'Un alumno reportó que la cita no se realizó.',
      );

  /// Genera o renueva el QR dinámico de asistencia (RF-24).
  Future<Cita> generarQr(Cita c) async {
    final anterior = await _actual(c);
    final token = List.generate(10, (_) => _random.nextInt(36).toRadixString(36)).join();
    final nueva = _reglas.generarQr(anterior, _yo.id, token);
    final guardada = await _repo.actualizarSi(nueva, anterior);
    _refrescar();
    return guardada;
  }

  Future<Cita> registrarAsistencia(String contenidoQr) async {
    final datos = ReglasCita.leerQr(contenidoQr);
    if (datos == null) throw const AppException('Ese código no es un QR de asistencia de ESCOMeet.');
    final anterior = await _repo.porId(datos.citaId);
    if (anterior == null) throw const AppException('No encontramos la cita de este QR.');
    final nueva = _reglas.registrarAsistencia(anterior, _yo.id, datos.token);
    final guardada = await _repo.actualizarSi(nueva, anterior);
    await _notificar(guardada, 'Asistencia registrada', '${_yo.nombreMostrar} registró su asistencia.',
        soloA: {guardada.profesorId});
    _refrescar();
    return guardada;
  }

  // ------------------------------------------------------------------ alertas

  Future<void> agregarAlerta(Cita c, int minutosAntes) async {
    if (minutosAntes <= 0) throw const AppException('Elige cuánto tiempo antes avisar.');
    if (!c.fechaHora.subtract(Duration(minutes: minutosAntes)).isAfter(_ahora)) {
      throw const AppException('Ese aviso quedaría en el pasado.');
    }
    await ref.read(alertaRepoProvider).guardar(AlertaPersonalizada(
          id: '${c.id}_${_yo.id}_$minutosAntes',
          citaId: c.id,
          usuarioId: _yo.id,
          minutosAntes: minutosAntes,
        ));
    _refrescar();
  }

  Future<void> eliminarAlerta(AlertaPersonalizada a) async {
    await ref.read(alertaRepoProvider).eliminar(a.id);
    _refrescar();
  }

  // ------------------------------------------------------------------ apoyo

  Future<void> _validarLibre(Cita c, DateTime fecha, {bool exigirFranja = false}) async {
    final cat = await ref.read(catalogoProvider.future);
    final profesor = cat.usuario(c.profesorId);
    if (profesor == null) throw const AppException('Profesor no encontrado.');
    _reglas.validarHorario(
      profesor: profesor,
      fecha: fecha,
      franjas: cat.franjasDe(profesor.id),
      ocupados: await _ocupados(profesor.id),
      bloqueos: cat.bloqueosDe(profesor),
      exigirFranja: exigirFranja,
      exigirAnticipacion: false,
      ignorarCitaId: c.id,
    );
  }

  Future<void> _notificar(Cita c, String titulo, String mensaje, {Set<String>? soloA}) async {
    final destinatarios = (soloA ?? c.participantes)..remove(_yo.id);
    if (destinatarios.isEmpty) return;
    final repo = ref.read(notificacionRepoProvider);
    try {
      await repo.guardarVarios([
        for (final id in destinatarios)
          Notificacion(
            id: _nuevoId('N'),
            usuarioId: id,
            citaId: c.id,
            titulo: titulo,
            mensaje: mensaje,
            creadaEn: _ahora,
          ),
      ]);
    } catch (e) {
      // La notificación es secundaria: nunca debe revertir la operación.
      debugPrint('No se pudo notificar: $e');
    }
  }
}

/// Filtros de la lista de citas (RF-28).
enum FiltroFecha { proximas, pasadas, todas }

enum OrdenCitas { fechaAsc, fechaDesc, estado, prioridad }

extension OrdenCitasX on OrdenCitas {
  String get etiqueta => switch (this) {
        OrdenCitas.fechaAsc => 'Fecha (más próxima)',
        OrdenCitas.fechaDesc => 'Fecha (más reciente)',
        OrdenCitas.estado => 'Estado',
        OrdenCitas.prioridad => 'Contexto / prioridad',
      };
}

class FiltrosCitas {
  final String texto;
  final Set<EstadoCita> estados;
  final FiltroFecha fecha;
  final PropositoCita? proposito;
  final OrdenCitas orden;

  const FiltrosCitas({
    this.texto = '',
    this.estados = const {},
    this.fecha = FiltroFecha.proximas,
    this.proposito,
    this.orden = OrdenCitas.fechaAsc,
  });

  FiltrosCitas copyWith({
    String? texto,
    Set<EstadoCita>? estados,
    FiltroFecha? fecha,
    Object? proposito = _sin,
    OrdenCitas? orden,
  }) =>
      FiltrosCitas(
        texto: texto ?? this.texto,
        estados: estados ?? this.estados,
        fecha: fecha ?? this.fecha,
        proposito: identical(proposito, _sin) ? this.proposito : proposito as PropositoCita?,
        orden: orden ?? this.orden,
      );

  static const _sin = Object();

  bool get activos => texto.isNotEmpty || estados.isNotEmpty || proposito != null;

  /// Aplica búsqueda, filtros y orden. [nombre] resuelve nombres para buscar.
  List<Cita> aplicar(List<Cita> citas, Catalogo cat, DateTime ahora) {
    final q = texto.trim().toLowerCase();
    final lista = citas.where((c) {
      if (estados.isNotEmpty && !estados.contains(c.estado)) return false;
      if (proposito != null && c.proposito != proposito) return false;
      final esPasada = c.fin.isBefore(ahora);
      if (fecha == FiltroFecha.proximas && esPasada && c.estado != EstadoCita.aceptada) return false;
      if (fecha == FiltroFecha.pasadas && !esPasada) return false;
      if (q.isEmpty) return true;
      final campos = [
        c.motivo,
        c.propositoTexto,
        c.estado.etiqueta,
        c.contexto.etiqueta,
        cat.nombreDe(c.profesorId),
        cat.usuario(c.profesorId)?.nombre ?? '',
        for (final a in c.alumnoIds) cat.usuario(a)?.nombre ?? '',
        cat.materia(cat.grupo(c.grupoId)?.materiaId)?.nombre ?? '',
        cat.tt(c.ttId)?.folio ?? '',
      ];
      return campos.any((t) => t.toLowerCase().contains(q));
    }).toList();
    switch (orden) {
      case OrdenCitas.fechaAsc:
        lista.sort((a, b) => a.fechaHora.compareTo(b.fechaHora));
      case OrdenCitas.fechaDesc:
        lista.sort((a, b) => b.fechaHora.compareTo(a.fechaHora));
      case OrdenCitas.estado:
        lista.sort((a, b) {
          final e = a.estado.index.compareTo(b.estado.index);
          return e != 0 ? e : a.fechaHora.compareTo(b.fechaHora);
        });
      case OrdenCitas.prioridad:
        lista.sort((a, b) {
          final p = a.contexto.prioridad.compareTo(b.contexto.prioridad);
          return p != 0 ? p : a.fechaHora.compareTo(b.fechaHora);
        });
    }
    return lista;
  }
}

final filtrosCitasProvider = NotifierProvider<FiltrosCitasNotifier, FiltrosCitas>(FiltrosCitasNotifier.new);

class FiltrosCitasNotifier extends Notifier<FiltrosCitas> {
  @override
  FiltrosCitas build() => const FiltrosCitas();

  void actualizar(FiltrosCitas Function(FiltrosCitas f) cambio) => state = cambio(state);

  void limpiar() => state = FiltrosCitas(fecha: state.fecha, orden: state.orden);
}
