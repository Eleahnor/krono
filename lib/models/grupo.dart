import 'usuario.dart';

class Grupo {
  final String id;
  final String materiaId;
  final String profesorId;
  final String salon;
  final String periodo;
  final Carrera carrera;
  final int semestre;

  const Grupo({
    required this.id,
    required this.materiaId,
    required this.profesorId,
    required this.salon,
    required this.periodo,
    required this.carrera,
    required this.semestre,
  });
}
