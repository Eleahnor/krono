import 'dart:convert';

import '../../core/errors/app_exception.dart';

import '../../domain/models/cita.dart';
import '../../domain/models/social.dart';
import '../../domain/models/trabajo_terminal.dart';
import '../../domain/models/usuario.dart';
import '../../domain/models/academico.dart';
import '../../domain/models/curricular.dart';
import '../../domain/repositories/repositorios.dart';
import '../../domain/rules/reglas_cita.dart';
import '../local/local_store.dart';
import '../remote/remote_data_source.dart';

/// Nombres de colecciones locales = tablas de PostgreSQL.
class Tablas {
  const Tablas._();
  static const perfiles = 'perfiles';
  static const materias = 'materias';
  static const grupos = 'grupos';
  static const clases = 'clases';
  static const inscripciones = 'inscripciones';
  static const franjas = 'franjas';
  static const citas = 'citas';
  static const notificaciones = 'notificaciones';
  static const amistades = 'amistades';
  static const equipos = 'equipos';
  static const trabajosTerminales = 'trabajos_terminales';
  static const edificios = 'edificios';
  static const alertas = 'alertas';
  static const listasGrupo = 'listas_grupo';
  static const carreras = 'carreras';
  static const planesEstudio = 'planes_estudio';
  static const planMaterias = 'plan_materias';
  static const trayectoriasOptativas = 'trayectorias_optativas';
  static const trayectoriaMaterias = 'trayectoria_materias';

  static const todas = [
    perfiles,
    carreras,
    planesEstudio,
    materias,
    planMaterias,
    trayectoriasOptativas,
    trayectoriaMaterias,
    grupos,
    clases,
    inscripciones,
    franjas,
    citas,
    notificaciones,
    amistades,
    equipos,
    trabajosTerminales,
    edificios,
    alertas,
    listasGrupo,
  ];
}

/// Describe cómo serializar un modelo dentro de una colección.
class Coleccion<T> {
  final String nombre;
  final T Function(Map<String, dynamic>) fromJson;
  final Map<String, dynamic> Function(T) toJson;
  final String Function(T) idDe;

  const Coleccion(this.nombre, this.fromJson, this.toJson, this.idDe);

  static final perfiles = Coleccion<Usuario>(
    Tablas.perfiles,
    Usuario.fromJson,
    (u) => u.toJson(),
    (u) => u.id,
  );
  static final materias = Coleccion<Materia>(
    Tablas.materias,
    Materia.fromJson,
    (m) => m.toJson(),
    (m) => m.id,
  );
  static final grupos = Coleccion<Grupo>(
    Tablas.grupos,
    Grupo.fromJson,
    (g) => g.toJson(),
    (g) => g.id,
  );
  static final clases = Coleccion<ClaseHorario>(
    Tablas.clases,
    ClaseHorario.fromJson,
    (c) => c.toJson(),
    (c) => c.id,
  );
  static final inscripciones = Coleccion<Inscripcion>(
    Tablas.inscripciones,
    Inscripcion.fromJson,
    (i) => i.toJson(),
    (i) => i.id,
  );
  static final franjas = Coleccion<Franja>(
    Tablas.franjas,
    Franja.fromJson,
    (f) => f.toJson(),
    (f) => f.id,
  );
  static final citas = Coleccion<Cita>(
    Tablas.citas,
    Cita.fromJson,
    (c) => c.toJson(),
    (c) => c.id,
  );
  static final notificaciones = Coleccion<Notificacion>(
    Tablas.notificaciones,
    Notificacion.fromJson,
    (n) => n.toJson(),
    (n) => n.id,
  );
  static final amistades = Coleccion<Amistad>(
    Tablas.amistades,
    Amistad.fromJson,
    (a) => a.toJson(),
    (a) => a.id,
  );
  static final equipos = Coleccion<Equipo>(
    Tablas.equipos,
    Equipo.fromJson,
    (e) => e.toJson(),
    (e) => e.id,
  );
  static final trabajosTerminales = Coleccion<TrabajoTerminal>(
    Tablas.trabajosTerminales,
    TrabajoTerminal.fromJson,
    (t) => t.toJson(),
    (t) => t.id,
  );
  static final edificios = Coleccion<Edificio>(
    Tablas.edificios,
    Edificio.fromJson,
    (e) => e.toJson(),
    (e) => e.id,
  );
  static final alertas = Coleccion<AlertaPersonalizada>(
    Tablas.alertas,
    AlertaPersonalizada.fromJson,
    (a) => a.toJson(),
    (a) => a.id,
  );
  static final listasGrupo = Coleccion<AlumnoLista>(
    Tablas.listasGrupo,
    AlumnoLista.fromJson,
    (a) => a.toJson(),
    (a) => a.id,
  );
  static final carreras = Coleccion<CarreraAcademica>(
    Tablas.carreras,
    CarreraAcademica.fromJson,
    (c) => c.toJson(),
    (c) => c.id,
  );
  static final planesEstudio = Coleccion<PlanEstudio>(
    Tablas.planesEstudio,
    PlanEstudio.fromJson,
    (p) => p.toJson(),
    (p) => p.id,
  );
  static final planMaterias = Coleccion<PlanMateria>(
    Tablas.planMaterias,
    PlanMateria.fromJson,
    (p) => p.toJson(),
    (p) => p.id,
  );
  static final trayectoriasOptativas = Coleccion<TrayectoriaOptativa>(
    Tablas.trayectoriasOptativas,
    TrayectoriaOptativa.fromJson,
    (t) => t.toJson(),
    (t) => t.id,
  );
  static final trayectoriaMaterias = Coleccion<TrayectoriaMateria>(
    Tablas.trayectoriaMaterias,
    TrayectoriaMateria.fromJson,
    (t) => t.toJson(),
    (t) => t.id,
  );
}

/// Repositorio offline-first (RF-22).
///
/// * Lecturas: siempre desde la caché SQLite (funciona sin internet).
/// * Escrituras: si hay backend se envían primero al servidor; si no hay
///   conexión se guardan como pendientes y [SyncService] las sube al
///   reconectar. Sin backend (modo demostración) solo se usa SQLite.
class RepositorioOfflineFirst<T> implements Repositorio<T> {
  final LocalStore local;
  final RemoteDataSource? remote;
  final Coleccion<T> col;

  const RepositorioOfflineFirst(this.local, this.remote, this.col);

  @override
  Future<List<T>> todos() async =>
      (await local.todos(col.nombre)).map(col.fromJson).toList();

  @override
  Future<T?> porId(String id) async {
    final datos = await local.porId(col.nombre, id);
    return datos == null ? null : col.fromJson(datos);
  }

  @override
  Future<void> guardar(T item) => guardarVarios([item]);

  @override
  Future<void> guardarVarios(List<T> items) async {
    final porId = {for (final i in items) col.idDe(i): col.toJson(i)};
    final r = remote;
    if (r == null) {
      await local.guardarVarios(col.nombre, porId);
      return;
    }
    try {
      for (final datos in porId.values) {
        await r.upsert(col.nombre, datos);
      }
      await local.guardarVarios(col.nombre, porId);
    } on AppException {
      rethrow; // El servidor lo rechazó: no se guarda localmente.
    } catch (_) {
      await local.guardarVarios(col.nombre, porId, pendiente: true);
    }
  }

  @override
  Future<void> eliminar(String id) async {
    final r = remote;
    if (r == null) {
      await local.eliminar(col.nombre, id);
      return;
    }
    try {
      await r.eliminar(col.nombre, id);
      await local.eliminar(col.nombre, id);
    } on AppException {
      rethrow;
    } catch (_) {
      await local.eliminar(col.nombre, id, pendiente: true);
    }
  }
}

/// Citas: las reservas y respuestas exigen atomicidad (RNF-09), por lo que
/// con backend requieren conexión y se validan en el servidor.
class CitaRepositoryImpl extends RepositorioOfflineFirst<Cita>
    implements CitaRepository {
  CitaRepositoryImpl(LocalStore local, RemoteDataSource? remote)
    : super(local, remote, Coleccion.citas);

  static const _sinConexion =
      'Necesitas conexión a internet para reservar o responder citas.';

  @override
  Future<void> crear(Cita cita) async {
    final r = remote;
    if (r != null) {
      try {
        await r.insertar(col.nombre, cita.toJson());
      } on AppException {
        rethrow;
      } catch (_) {
        throw const AppException(_sinConexion);
      }
      await local.guardar(col.nombre, cita.id, cita.toJson());
      return;
    }
    // Modo local: verificación y escritura secuenciales en el mismo isolate.
    final ocupadas = (await todos()).where(
      (c) =>
          c.profesorId == cita.profesorId &&
          c.estado.ocupaHorario &&
          cita.fechaHora.isBefore(c.fin) &&
          c.fechaHora.isBefore(cita.fin),
    );
    if (ocupadas.isNotEmpty) {
      throw const ConflictoException('Ese horario acaba de ser reservado.');
    }
    await local.guardar(col.nombre, cita.id, cita.toJson());
  }

  @override
  Future<List<Ocupado>> ocupadosDe(String profesorId) async {
    final r = remote;
    if (r != null) {
      try {
        final filas = await r.rpc('ocupados_de_profesor', {
          'p_profesor': profesorId,
        });
        await local.guardarMeta('ocupados_$profesorId', jsonEncode(filas));
        return _ocupadosDesdeFilas(filas);
      } on AppException {
        rethrow;
      } catch (_) {
        final cache = await local.meta('ocupados_$profesorId');
        if (cache == null) throw const AppException(_sinConexion);
        return _ocupadosDesdeFilas(
          (jsonDecode(cache) as List).cast<Map<String, dynamic>>(),
        );
      }
    }
    final citas = (await todos()).where((c) => c.profesorId == profesorId);
    return ReglasCita.ocupadosDe(citas);
  }

  static List<Ocupado> _ocupadosDesdeFilas(List<Map<String, dynamic>> filas) =>
      [
        for (final f in filas)
          (
            citaId: f['cita_id'] as String,
            inicio: DateTime.parse(f['inicio'] as String).toLocal(),
            fin: DateTime.parse(f['fin'] as String).toLocal(),
          ),
      ];

  @override
  Future<Cita> actualizarSi(Cita nueva, Cita anterior) async {
    const conflicto = ConflictoException(
      'La cita cambió mientras la respondías. Revisa su estado actual.',
    );
    final cita = nueva.copyWith(version: anterior.version + 1);
    final r = remote;
    if (r != null) {
      bool ok;
      try {
        ok = await r.actualizarSiVersion(
          col.nombre,
          cita.toJson(),
          anterior.version,
        );
      } on AppException {
        rethrow;
      } catch (_) {
        throw const AppException(_sinConexion);
      }
      if (!ok) throw conflicto;
      await local.guardar(col.nombre, cita.id, cita.toJson());
      return cita;
    }
    final actual = await porId(cita.id);
    if (actual == null || actual.version != anterior.version) throw conflicto;
    await local.guardar(col.nombre, cita.id, cita.toJson());
    return cita;
  }
}
