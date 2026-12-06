class Equipo {
  final String id;
  final String nombre;
  final String materiaId;
  final String liderId;
  final List<String> integrantesIds;

  Equipo({
    required this.id,
    required this.nombre,
    required this.materiaId,
    required this.liderId,
    required List<String> integrantesIds,
  }) : integrantesIds = List.unmodifiable(integrantesIds);

  Map<String, dynamic> toMap() => {
    'id': id,
    'nombre': nombre,
    'materiaId': materiaId,
    'liderId': liderId,
    'integrantesIds': integrantesIds,
  };

  factory Equipo.fromMap(Map<String, dynamic> map) => Equipo(
    id: map['id'] as String,
    nombre: map['nombre'] as String,
    materiaId: map['materiaId'] as String,
    liderId: map['liderId'] as String,
    integrantesIds: (map['integrantesIds'] as List).cast<String>(),
  );
}
