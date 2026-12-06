String descripcionSalon(String codigo) {
  final match = RegExp(
    r'^([1-4])([0-2])(0[1-9]|1[0-9]|20)$',
  ).firstMatch(codigo);
  if (match == null) return 'Salón $codigo';

  final edificio = match.group(1);
  final piso = int.parse(match.group(2)!);
  final salon = match.group(3);
  final nombrePiso = piso == 0 ? 'Planta baja' : 'Piso $piso';
  return 'Edificio $edificio · $nombrePiso · Salón $salon';
}
