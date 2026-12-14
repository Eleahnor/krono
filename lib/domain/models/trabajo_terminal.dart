/// Etapa del Trabajo Terminal.
enum EtapaTT { tt1, tt2, ttr }

extension EtapaTTX on EtapaTT {
  String get etiqueta => switch (this) {
        EtapaTT.tt1 => 'TT1',
        EtapaTT.tt2 => 'TT2',
        EtapaTT.ttr => 'TTR',
      };

  static EtapaTT? desdeTexto(String texto) {
    final t = texto.trim().toUpperCase();
    for (final e in EtapaTT.values) {
      if (e.etiqueta == t) return e;
    }
    return null;
  }
}

/// Rol de un profesor dentro de un TT.
enum RolTT { director, sinodal, seguimiento }

extension RolTTX on RolTT {
  String get etiqueta => switch (this) {
        RolTT.director => 'Director',
        RolTT.sinodal => 'Sinodal',
        RolTT.seguimiento => 'Seguimiento',
      };
}

class TrabajoTerminal {
  final String id;
  final String folio;
  final String titulo;
  final EtapaTT etapa;
  final String periodo;

  /// RN-06: 1 a 4 alumnos.
  final List<String> alumnoIds;

  /// RN-06: 1 a 2 directores (internos o externos).
  final List<String> directorIds;

  /// RN-06: 3 sinodales.
  final List<String> sinodalIds;

  /// RN-06: 1 profesor de seguimiento.
  final String? seguimientoId;

  /// Alumno responsable que agenda las citas del equipo (RF-19).
  final String? responsableId;
  final String? creadoPor;

  const TrabajoTerminal({
    required this.id,
    required this.folio,
    required this.titulo,
    required this.etapa,
    required this.periodo,
    required this.alumnoIds,
    required this.directorIds,
    required this.sinodalIds,
    this.seguimientoId,
    this.responsableId,
    this.creadoPor,
  });

  String get responsable => responsableId ?? alumnoIds.first;

  Set<String> get profesores =>
      {...directorIds, ...sinodalIds, ?seguimientoId};

  bool involucra(String usuarioId) =>
      alumnoIds.contains(usuarioId) || profesores.contains(usuarioId);

  RolTT? rolDe(String profesorId) {
    if (directorIds.contains(profesorId)) return RolTT.director;
    if (seguimientoId == profesorId) return RolTT.seguimiento;
    if (sinodalIds.contains(profesorId)) return RolTT.sinodal;
    return null;
  }

  TrabajoTerminal copyWith({
    String? folio,
    String? titulo,
    EtapaTT? etapa,
    List<String>? alumnoIds,
    List<String>? directorIds,
    List<String>? sinodalIds,
    String? seguimientoId,
    String? responsableId,
  }) =>
      TrabajoTerminal(
        id: id,
        folio: folio ?? this.folio,
        titulo: titulo ?? this.titulo,
        etapa: etapa ?? this.etapa,
        periodo: periodo,
        alumnoIds: alumnoIds ?? this.alumnoIds,
        directorIds: directorIds ?? this.directorIds,
        sinodalIds: sinodalIds ?? this.sinodalIds,
        seguimientoId: seguimientoId ?? this.seguimientoId,
        responsableId: responsableId ?? this.responsableId,
        creadoPor: creadoPor,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'folio': folio,
        'titulo': titulo,
        'etapa': etapa.name,
        'periodo': periodo,
        'alumno_ids': alumnoIds,
        'director_ids': directorIds,
        'sinodal_ids': sinodalIds,
        'seguimiento_id': seguimientoId,
        'responsable_id': responsableId,
        'creado_por': creadoPor,
      };

  factory TrabajoTerminal.fromJson(Map<String, dynamic> j) => TrabajoTerminal(
        id: j['id'] as String,
        folio: j['folio'] as String,
        titulo: j['titulo'] as String,
        etapa: EtapaTT.values.firstWhere(
          (e) => e.name == j['etapa'],
          orElse: () => EtapaTT.tt1,
        ),
        periodo: (j['periodo'] as String?) ?? '',
        alumnoIds: ((j['alumno_ids'] as List?) ?? const []).cast<String>(),
        directorIds: ((j['director_ids'] as List?) ?? const []).cast<String>(),
        sinodalIds: ((j['sinodal_ids'] as List?) ?? const []).cast<String>(),
        seguimientoId: j['seguimiento_id'] as String?,
        responsableId: j['responsable_id'] as String?,
        creadoPor: j['creado_por'] as String?,
      );
}
