class ClaseHorario {
  final String id;
  final String grupoId;
  final int diaSemana;
  final String horaInicio;
  final String horaFin;
  final String salon;
  final bool esLaboratorio;

  const ClaseHorario({
    required this.id,
    required this.grupoId,
    required this.diaSemana,
    required this.horaInicio,
    required this.horaFin,
    required this.salon,
    required this.esLaboratorio,
  });
}
