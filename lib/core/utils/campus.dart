/// Ubicación dentro de ESCOM a partir de un código de salón o cubículo.
///
/// Formato de 4 dígitos: edificio (1-5) + piso (0-2, 0 = planta baja) +
/// salón (01-20). Ej. `3114` = Edificio 3, 1er piso, salón 14;
/// `2010` = Edificio 2, planta baja, salón 10; `1205` = Edificio 1, 2.º piso,
/// salón 05.
class UbicacionEscom {
  final String edificioId;
  final int? piso;
  final String? salon;
  final String original;

  const UbicacionEscom({
    required this.edificioId,
    required this.original,
    this.piso,
    this.salon,
  });

  static final _codigo = RegExp(r'^([1-5])([0-2])(0[1-9]|1[0-9]|20)$');

  /// Interpreta un código de salón, cubículo o texto libre ("Lab 3",
  /// "Gobierno"). Devuelve `null` si no se reconoce el edificio.
  static UbicacionEscom? desde(String? texto) {
    if (texto == null || texto.trim().isEmpty) return null;
    final t = texto.trim();
    final m = _codigo.firstMatch(t);
    if (m != null) {
      return UbicacionEscom(
        edificioId: 'E${m.group(1)}',
        piso: int.parse(m.group(2)!),
        salon: m.group(3),
        original: t,
      );
    }
    final lower = t.toLowerCase();
    if (lower.contains('lab')) {
      return UbicacionEscom(edificioId: 'LAB', original: t);
    }
    if (lower.contains('gob') || lower.contains('direcc')) {
      return UbicacionEscom(edificioId: 'GOB', original: t);
    }
    if (lower.contains('audit')) {
      return UbicacionEscom(edificioId: 'AUD', original: t);
    }
    final edificio = RegExp(r'edificio\s*([1-5])').firstMatch(lower);
    if (edificio != null) {
      return UbicacionEscom(edificioId: 'E${edificio.group(1)}', original: t);
    }
    return null;
  }

  String get nombrePiso => nombreDePiso(piso);

  static String nombreDePiso(int? piso) => switch (piso) {
        null => '',
        0 => 'Planta baja',
        1 => '1er piso',
        2 => '2.º piso',
        final p => '$p.º piso',
      };
}

/// Descripción legible de un salón: "Edificio 1 · Planta baja · Salón 01".
String descripcionSalon(String codigo) {
  final u = UbicacionEscom.desde(codigo);
  if (u == null || u.piso == null) return codigo;
  final numero = u.edificioId.substring(1);
  return 'Edificio $numero · ${u.nombrePiso} · Salón ${u.salon}';
}

/// Etiqueta corta para listas: "Edificio 3 · 1er piso · Salón 14" si el
/// código es válido; si no, el texto tal cual ("Lab 1") o "Salón X".
String etiquetaSalon(String codigo, {bool esLaboratorio = false}) {
  final t = codigo.trim();
  final u = UbicacionEscom.desde(t);
  if (u != null && u.piso != null) return descripcionSalon(t);
  if (esLaboratorio) return t.toLowerCase().contains('lab') ? t : 'Laboratorio $t';
  return RegExp(r'^\d+$').hasMatch(t) ? 'Salón $t' : t;
}
