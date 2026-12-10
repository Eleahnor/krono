import '../../core/utils/fechas.dart';
import '../rules/reglas_cita.dart';
import 'academico.dart';
import 'social.dart';
import 'trabajo_terminal.dart';
import 'usuario.dart';

/// Clase del horario con sus datos relacionados ya resueltos.
typedef ClaseVista = ({
  ClaseHorario clase,
  Grupo grupo,
  Materia materia,
  Usuario? profesor,
});

/// Motivo por el que un profesor aparece en "Mis profesores" (RF-17).
enum VinculoProfesor { clase, tt, tutor }

/// Función de un profesor, para el filtro del buscador (RF-15).
enum FuncionProfesor { docente, tutor, director, sinodal, seguimiento, externo }

extension FuncionProfesorX on FuncionProfesor {
  String get etiqueta => switch (this) {
        FuncionProfesor.docente => 'Docente',
        FuncionProfesor.tutor => 'Tutor',
        FuncionProfesor.director => 'Director TT',
        FuncionProfesor.sinodal => 'Sinodal',
        FuncionProfesor.seguimiento => 'Seguimiento',
        FuncionProfesor.externo => 'Externo',
      };
}

/// Instantánea de los datos académicos con consultas de solo lectura.
///
/// Se reconstruye cada vez que cambia la caché local, de modo que las vistas
/// trabajan con datos consistentes y sin consultas repetidas.
class Catalogo {
  final List<Usuario> usuarios;
  final List<Materia> materias;
  final List<Grupo> grupos;
  final List<ClaseHorario> clases;
  final List<Inscripcion> inscripciones;
  final List<Franja> franjas;
  final List<TrabajoTerminal> trabajosTerminales;
  final List<Edificio> edificios;
  final List<Amistad> amistades;
  final List<Equipo> equipos;

  /// Listas de grupo (RF-09). El profesor recibe las de sus grupos; el
  /// alumno, solo los renglones con su boleta (RLS).
  final List<AlumnoLista> listas;

  late final Map<String, Usuario> _usuarios = {for (final u in usuarios) u.id: u};
  late final Map<String, Materia> _materias = {for (final m in materias) m.id: m};
  late final Map<String, Grupo> _grupos = {for (final g in grupos) g.id: g};

  Catalogo({
    this.usuarios = const [],
    this.materias = const [],
    this.grupos = const [],
    this.clases = const [],
    this.inscripciones = const [],
    this.franjas = const [],
    this.trabajosTerminales = const [],
    this.edificios = const [],
    this.amistades = const [],
    this.equipos = const [],
    this.listas = const [],
  });

  Usuario? usuario(String? id) => id == null ? null : _usuarios[id];
  Materia? materia(String? id) => id == null ? null : _materias[id];
  Grupo? grupo(String? id) => id == null ? null : _grupos[id];
  TrabajoTerminal? tt(String? id) =>
      trabajosTerminales.where((t) => t.id == id).firstOrNull;
  Edificio? edificio(String? id) => edificios.where((e) => e.id == id).firstOrNull;

  String nombreDe(String? id) => usuario(id)?.nombreMostrar ?? 'Usuario';

  List<Usuario> get profesores =>
      usuarios.where((u) => u.atiendeCitas).toList()..sort((a, b) => a.nombre.compareTo(b.nombre));

  List<Usuario> get alumnos => usuarios.where((u) => u.esAlumno).toList();

  Usuario? alumnoPorBoleta(String boleta) {
    final b = boleta.trim().toUpperCase();
    return usuarios.where((u) => u.esAlumno && u.identificador == b).firstOrNull;
  }

  /// Busca un profesor por número de empleado o correo (importaciones CSV).
  Usuario? profesorPorReferencia(String ref) {
    final r = ref.trim().toLowerCase();
    if (r.isEmpty) return null;
    return usuarios
        .where((u) =>
            u.atiendeCitas &&
            (u.identificador.toLowerCase() == r ||
                u.correo?.toLowerCase() == r ||
                u.correoInstitucional?.toLowerCase() == r))
        .firstOrNull;
  }

  // ------------------------------------------------------------- horarios
  List<ClaseHorario> clasesDeGrupo(String grupoId) =>
      clases.where((c) => c.grupoId == grupoId).toList();

  List<Grupo> gruposDeAlumno(String alumnoId) => inscripciones
      .where((i) => i.alumnoId == alumnoId)
      .map((i) => grupo(i.grupoId))
      .whereType<Grupo>()
      .toList();

  List<Grupo> gruposDeProfesor(String profesorId) =>
      grupos.where((g) => g.profesorId == profesorId).toList();

  List<Grupo> gruposDeUsuario(Usuario u) =>
      u.esAlumno ? gruposDeAlumno(u.id) : gruposDeProfesor(u.id);

  /// Alumnos que tienen el grupo en su horario.
  List<String> alumnosDeGrupo(String grupoId) =>
      inscripciones.where((i) => i.grupoId == grupoId).map((i) => i.alumnoId).toList();

  /// Alumnos con cuenta del grupo: inscritos o en la lista del profesor
  /// (para convocatorias y asesorías grupales).
  List<String> integrantesDeGrupo(String grupoId) => {
        ...alumnosDeGrupo(grupoId),
        for (final a in listaDeGrupo(grupoId))
          if (alumnoPorBoleta(a.boleta) case final u?) u.id,
      }.toList();

  // ------------------------------------------------------- listas (RF-09)
  List<AlumnoLista> listaDeGrupo(String grupoId) =>
      listas.where((a) => a.grupoId == grupoId).toList()..sort((a, b) => a.nombre.compareTo(b.nombre));

  /// Grupos en cuya lista aparece la boleta del alumno.
  List<Grupo> gruposPorLista(Usuario alumno) {
    final boleta = alumno.identificador.toUpperCase();
    if (!alumno.esAlumno || boleta.isEmpty) return const [];
    return {
      for (final a in listas)
        if (a.boleta == boleta) ?grupo(a.grupoId),
    }.toList();
  }

  /// Grupos de la lista del alumno que todavía no están en su horario.
  List<Grupo> gruposSugeridosPorLista(Usuario alumno) {
    final propios = gruposDeAlumno(alumno.id).map((g) => g.id).toSet();
    return gruposPorLista(alumno).where((g) => !propios.contains(g.id)).toList();
  }

  List<ClaseVista> clasesDe(Usuario u) {
    final resultado = <ClaseVista>[];
    for (final g in gruposDeUsuario(u)) {
      final m = materia(g.materiaId);
      if (m == null) continue;
      for (final c in clasesDeGrupo(g.id)) {
        resultado.add((clase: c, grupo: g, materia: m, profesor: usuario(g.profesorId)));
      }
    }
    resultado.sort((a, b) {
      final d = a.clase.diaSemana.compareTo(b.clase.diaSemana);
      return d != 0 ? d : a.clase.horaInicio.compareTo(b.clase.horaInicio);
    });
    return resultado;
  }

  List<ClaseVista> clasesDelDia(Usuario u, int dia) =>
      clasesDe(u).where((c) => c.clase.diaSemana == dia).toList();

  /// Bloques semanales ocupados por clases (para bloquear huecos de citas).
  List<BloqueSemanal> bloqueosDe(Usuario u) => [
        for (final c in clasesDe(u))
          (
            dia: c.clase.diaSemana,
            inicio: Fechas.minutos(c.clase.horaInicio),
            fin: Fechas.minutos(c.clase.horaFin),
          ),
      ];

  /// Grupo existente con esa clave y materia en el periodo (RF-07).
  Grupo? buscarGrupo(String clave, String materiaId, String periodo) => grupos
      .where((g) =>
          g.clave.toUpperCase() == clave.toUpperCase() &&
          g.materiaId == materiaId &&
          g.periodo == periodo)
      .firstOrNull;

  Materia? materiaPorNombre(String nombre) {
    final n = nombre.trim().toLowerCase();
    return materias.where((m) => m.nombre.toLowerCase() == n).firstOrNull;
  }

  // ------------------------------------------------------------- profesores
  List<Franja> franjasDe(String profesorId) =>
      franjas.where((f) => f.profesorId == profesorId).toList()
        ..sort((a, b) {
          final d = a.diaSemana.compareTo(b.diaSemana);
          return d != 0 ? d : a.horaInicio.compareTo(b.horaInicio);
        });

  List<TrabajoTerminal> ttsDe(String usuarioId) =>
      trabajosTerminales.where((t) => t.involucra(usuarioId)).toList();

  /// Profesores relacionados con un alumno: por horario, TT o tutoría.
  Map<String, Set<VinculoProfesor>> profesoresDeAlumno(Usuario alumno) {
    final mapa = <String, Set<VinculoProfesor>>{};
    for (final g in {...gruposDeAlumno(alumno.id), ...gruposPorLista(alumno)}) {
      if (g.profesorId != null) {
        mapa.putIfAbsent(g.profesorId!, () => {}).add(VinculoProfesor.clase);
      }
    }
    for (final t in ttsDe(alumno.id)) {
      for (final p in t.profesores) {
        mapa.putIfAbsent(p, () => {}).add(VinculoProfesor.tt);
      }
    }
    if (alumno.tutorId != null) {
      mapa.putIfAbsent(alumno.tutorId!, () => {}).add(VinculoProfesor.tutor);
    }
    return mapa;
  }

  Set<FuncionProfesor> funcionesDe(Usuario profesor) => {
        if (profesor.rol == Rol.directorExterno) FuncionProfesor.externo,
        if (gruposDeProfesor(profesor.id).isNotEmpty) FuncionProfesor.docente,
        if (profesor.esTutor) FuncionProfesor.tutor,
        for (final t in ttsDe(profesor.id))
          switch (t.rolDe(profesor.id)) {
            RolTT.director => FuncionProfesor.director,
            RolTT.sinodal => FuncionProfesor.sinodal,
            RolTT.seguimiento => FuncionProfesor.seguimiento,
            null => FuncionProfesor.docente,
          },
      };

  /// Grupos que el alumno comparte con el profesor (contexto "clase"): por
  /// su horario o porque aparece en la lista del grupo (RF-09).
  List<Grupo> gruposEnComun(String alumnoId, String profesorId) {
    final alumno = usuario(alumnoId);
    return {
      ...gruposDeAlumno(alumnoId),
      if (alumno != null) ...gruposPorLista(alumno),
    }.where((g) => g.profesorId == profesorId).toList();
  }

  // ------------------------------------------------------------- comunidad
  List<String> amigosDe(String id) => amistades
      .where((a) => a.estado == EstadoAmistad.aceptada && a.involucra(id))
      .map((a) => a.otro(id))
      .toList();

  bool sonAmigos(String a, String b) => amigosDe(a).contains(b);

  List<Equipo> equiposDe(String alumnoId) =>
      equipos.where((e) => e.integranteIds.contains(alumnoId)).toList();

  /// Código de invitación estable (RF-26).
  static String codigoDe(String usuarioId) {
    var hash = 0;
    for (final u in usuarioId.codeUnits) {
      hash = (hash * 37 + u) % 60466176;
    }
    return 'K${hash.toRadixString(36).toUpperCase().padLeft(5, '0')}';
  }

  Usuario? usuarioPorCodigo(String codigo) {
    final c = codigo.trim().toUpperCase();
    return usuarios.where((u) => u.esAlumno && codigoDe(u.id) == c).firstOrNull;
  }

  /// Materias en las que todos los alumnos comparten un grupo.
  List<Grupo> gruposCompartidos(Iterable<String> alumnoIds, String materiaId) {
    final ids = alumnoIds.toSet();
    return grupos
        .where((g) =>
            g.materiaId == materiaId &&
            ids.every((a) => inscripciones.any((i) => i.alumnoId == a && i.grupoId == g.id)))
        .toList();
  }
}
