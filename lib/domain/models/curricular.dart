/// Carrera académica disponible en ESCOM.
class CarreraAcademica {
  final String id;
  final String nombre;

  const CarreraAcademica({required this.id, required this.nombre});

  factory CarreraAcademica.fromJson(Map<String, dynamic> json) =>
      CarreraAcademica(
        id: json['id'] as String,
        nombre: json['nombre'] as String,
      );

  Map<String, dynamic> toJson() => {'id': id, 'nombre': nombre};
}

/// Plan de estudios asociado a una carrera.
class PlanEstudio {
  final String id;
  final String carreraId;
  final int anio;
  final String organizacion;
  final int totalEtapas;
  final bool activo;

  const PlanEstudio({
    required this.id,
    required this.carreraId,
    required this.anio,
    required this.organizacion,
    required this.totalEtapas,
    this.activo = true,
  });

  bool get porNiveles => organizacion == 'nivel';

  factory PlanEstudio.fromJson(Map<String, dynamic> json) => PlanEstudio(
    id: json['id'] as String,
    carreraId: json['carrera_id'] as String,
    anio: json['anio'] as int,
    organizacion: json['organizacion'] as String,
    totalEtapas: json['total_etapas'] as int,
    activo: json['activo'] as bool? ?? true,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'carrera_id': carreraId,
    'anio': anio,
    'organizacion': organizacion,
    'total_etapas': totalEtapas,
    'activo': activo,
  };
}

/// Relación entre una materia y un plan de estudios.
class PlanMateria {
  final String id;
  final String planId;
  final String materiaId;
  final int etapa;
  final String tipo;
  final bool activo;
  final bool esEspacioCurricular;

  const PlanMateria({
    required this.id,
    required this.planId,
    required this.materiaId,
    required this.etapa,
    required this.tipo,
    this.activo = true,
    this.esEspacioCurricular = false,
  });

  bool get esObligatoria => tipo == 'obligatoria';
  bool get esOptativa => tipo == 'optativa';
  bool get esElectiva => tipo == 'electiva';

  bool get seleccionable => activo && !esEspacioCurricular;

  factory PlanMateria.fromJson(Map<String, dynamic> json) => PlanMateria(
    id: json['id'] as String,
    planId: json['plan_id'] as String,
    materiaId: json['materia_id'] as String,
    etapa: json['etapa'] as int,
    tipo: json['tipo'] as String,
    activo: json['activo'] as bool? ?? true,
    esEspacioCurricular: json['es_espacio_curricular'] as bool? ?? false,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'plan_id': planId,
    'materia_id': materiaId,
    'etapa': etapa,
    'tipo': tipo,
    'activo': activo,
    'es_espacio_curricular': esEspacioCurricular,
  };
}

/// Área de especialización mediante materias optativas.
class TrayectoriaOptativa {
  final String id;
  final String planId;
  final String nombre;
  final bool activo;

  const TrayectoriaOptativa({
    required this.id,
    required this.planId,
    required this.nombre,
    this.activo = true,
  });

  factory TrayectoriaOptativa.fromJson(Map<String, dynamic> json) =>
      TrayectoriaOptativa(
        id: json['id'] as String,
        planId: json['plan_id'] as String,
        nombre: json['nombre'] as String,
        activo: json['activo'] as bool? ?? true,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'plan_id': planId,
    'nombre': nombre,
    'activo': activo,
  };
}

/// Relación entre una trayectoria y una materia del plan.
class TrayectoriaMateria {
  final String trayectoriaId;
  final String planMateriaId;

  const TrayectoriaMateria({
    required this.trayectoriaId,
    required this.planMateriaId,
  });

  /// Identificador compuesto para la caché local.
  String get id => '$trayectoriaId:$planMateriaId';

  factory TrayectoriaMateria.fromJson(Map<String, dynamic> json) =>
      TrayectoriaMateria(
        trayectoriaId: json['trayectoria_id'] as String,
        planMateriaId: json['plan_materia_id'] as String,
      );

  Map<String, dynamic> toJson() => {
    'trayectoria_id': trayectoriaId,
    'plan_materia_id': planMateriaId,
  };
}
