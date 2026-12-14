import '../../core/utils/validadores.dart';

/// Renglón de una lista de grupo en la vista previa editable (RF-09, RNF-13).
class FilaListaGrupo {
  /// Línea o fila del archivo de origen (0 = captura manual).
  final int linea;
  String boleta;
  String nombre;

  /// Clave de grupo que traía el archivo ('' si no venía).
  String grupo;
  bool incluir = true;

  FilaListaGrupo({required this.linea, this.boleta = '', this.nombre = '', this.grupo = ''});
}

/// Lectura y validación de listas de grupo (RF-09).
///
/// Las listas del SAES y las que arman los profesores cambian de formato,
/// así que la lectura es tolerante: busca en cada renglón una boleta
/// (RN-01/RN-02), toma como nombre el texto restante y detecta la clave del
/// grupo (RN-05) en el renglón o en el encabezado del documento. El profesor
/// corrige lo que haga falta en la vista previa antes de guardar.
class ReglasListaGrupo {
  const ReglasListaGrupo._();

  static final _boleta = RegExp(r'(?<![0-9A-Z])(\d{10}|DAE63[A-Z0-9]\d{4})(?![0-9])');
  static final _grupo = RegExp(r'(?<![0-9A-Z])([1-9][ABC][MV][1-9]\d?)(?![0-9A-Z])');
  static final _correo = RegExp(r'\S+@\S+');
  static final _soloLetras = RegExp(r"[^A-Za-zÁÉÍÓÚÜÑáéíóúüñ\s'.-]");
  static const _particulas = {'de', 'del', 'la', 'las', 'los', 'y', 'e'};

  /// Encabezados reconocidos (sin acentos, en minúsculas).
  static const _colBoleta = {'boleta', 'no. boleta', 'no boleta', 'numero de boleta', 'matricula'};
  static const _colNombre = {'nombre', 'nombre completo', 'alumno', 'nombre del alumno', 'estudiante'};
  static const _colPaterno = {'apellido paterno', 'paterno', 'primer apellido'};
  static const _colMaterno = {'apellido materno', 'materno', 'segundo apellido'};
  static const _colNombres = {'nombre(s)', 'nombres'};
  static const _colGrupo = {'grupo', 'secuencia'};

  // ---------------------------------------------------------------- lectura
  /// Texto corrido (PDF o texto pegado): un alumno por renglón.
  static List<FilaListaGrupo> desdeTexto(String texto) {
    final lineas = texto.split(RegExp(r'\r?\n'));
    final general = grupoDelDocumento(texto);
    final filas = <FilaListaGrupo>[];
    for (var i = 0; i < lineas.length; i++) {
      final linea = lineas[i].toUpperCase().contains('DAE') ? lineas[i].toUpperCase() : lineas[i];
      final m = _boleta.firstMatch(linea);
      if (m == null) continue;
      var nombre = limpiarNombre(_resto(linea, m.group(1)!));
      // Algunos PDF separan las columnas en renglones distintos.
      if (nombre.isEmpty) {
        for (var j = i + 1; j < lineas.length && j <= i + 2; j++) {
          if (_boleta.hasMatch(lineas[j].toUpperCase())) break;
          final candidato = limpiarNombre(_resto(lineas[j], ''));
          if (candidato.split(' ').length >= 2) {
            nombre = candidato;
            break;
          }
        }
      }
      filas.add(FilaListaGrupo(
        linea: i + 1,
        boleta: m.group(1)!.toUpperCase(),
        nombre: nombre,
        grupo: _grupo.firstMatch(linea.toUpperCase())?.group(1) ?? general ?? '',
      ));
    }
    return filas;
  }

  /// Hoja de cálculo o CSV. Si hay encabezado se usan sus columnas; si no,
  /// cada fila se interpreta como un renglón de texto.
  static List<FilaListaGrupo> desdeTabla(List<List<String>> tabla) {
    final iEncabezado = tabla.indexWhere((f) => f.map(_normalizar).any(_colBoleta.contains));
    if (iEncabezado < 0) {
      return desdeTexto([for (final f in tabla) f.join('  ')].join('\n'));
    }
    final enc = tabla[iEncabezado].map(_normalizar).toList();
    int col(Set<String> nombres) => enc.indexWhere(nombres.contains);
    final cBoleta = col(_colBoleta);
    final cNombre = col(_colNombre);
    final cPaterno = col(_colPaterno);
    final cMaterno = col(_colMaterno);
    final cNombres = col(_colNombres);
    final cGrupo = col(_colGrupo);
    String celda(List<String> f, int c) => c >= 0 && c < f.length ? f[c].trim() : '';
    final general = grupoDelDocumento(tabla.take(iEncabezado).expand((f) => f).join(' '));

    final filas = <FilaListaGrupo>[];
    for (var i = iEncabezado + 1; i < tabla.length; i++) {
      final f = tabla[i];
      if (f.every((c) => c.trim().isEmpty)) continue;
      final textoBoleta = celda(f, cBoleta).toUpperCase().replaceAll(' ', '');
      final boleta = _boleta.firstMatch(textoBoleta)?.group(1) ?? textoBoleta;
      final nombre = cNombre >= 0
          ? celda(f, cNombre)
          : [celda(f, cPaterno), celda(f, cMaterno), celda(f, cNombres)].where((s) => s.isNotEmpty).join(' ');
      final grupo = _grupo.firstMatch(celda(f, cGrupo).toUpperCase())?.group(1) ?? general ?? '';
      filas.add(FilaListaGrupo(linea: i + 1, boleta: boleta, nombre: limpiarNombre(nombre), grupo: grupo));
    }
    return filas;
  }

  /// Clave de grupo del encabezado del documento ("Grupo: 3CM1").
  static String? grupoDelDocumento(String texto) {
    final mayus = texto.toUpperCase();
    final etiquetado = RegExp(r'GRUPO\s*:?\s*([1-9][ABC][MV][1-9]\d?)(?![0-9A-Z])').firstMatch(mayus);
    return etiquetado?.group(1) ?? _grupo.firstMatch(mayus)?.group(1);
  }

  /// Texto del renglón sin la boleta, grupos, correos ni números sueltos.
  static String _resto(String linea, String boleta) {
    var resto = boleta.isEmpty ? linea : linea.replaceFirst(RegExp(RegExp.escape(boleta), caseSensitive: false), ' ');
    resto = resto.replaceAll(_correo, ' ').replaceAll(_grupo, ' ');
    return resto.replaceAll(RegExp(r'\b\d+\b'), ' ');
  }

  /// Deja solo letras; "GARCÍA LÓPEZ, ANA" → "García López Ana".
  static String limpiarNombre(String texto) {
    final limpio = texto.replaceAll(',', ' ').replaceAll(_soloLetras, ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    final sinBordes = limpio.replaceAll(RegExp(r"^[\s'.-]+|[\s'.-]+$"), '');
    if (sinBordes.isEmpty || sinBordes.contains(RegExp('[a-záéíóúüñ]'))) return sinBordes;
    final palabras = sinBordes.toLowerCase().split(' ');
    return [
      for (final (i, p) in palabras.indexed)
        i > 0 && _particulas.contains(p) ? p : (p.isEmpty ? p : p[0].toUpperCase() + p.substring(1)),
    ].join(' ');
  }

  static String _normalizar(String s) {
    const acentos = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u'};
    final minus = s.trim().toLowerCase();
    return minus.split('').map((c) => acentos[c] ?? c).join().replaceAll(RegExp(r'\s+'), ' ');
  }

  // ------------------------------------------------------------- validación
  /// Errores de cada fila marcada; las desmarcadas no se validan.
  static Map<FilaListaGrupo, List<String>> revisar(List<FilaListaGrupo> filas, {required String claveGrupo}) {
    final lineasPorBoleta = <String, List<int>>{};
    for (final f in filas.where((f) => f.incluir)) {
      final b = f.boleta.trim().toUpperCase();
      if (b.isNotEmpty) lineasPorBoleta.putIfAbsent(b, () => []).add(f.linea);
    }
    return {
      for (final f in filas)
        f: !f.incluir
            ? const []
            : [
                ?Validadores.boleta(f.boleta),
                if (f.nombre.trim().isEmpty) 'Falta el nombre',
                if (f.grupo.isNotEmpty && f.grupo.toUpperCase() != claveGrupo.toUpperCase())
                  'El archivo lo ubica en ${f.grupo.toUpperCase()}, no en $claveGrupo',
                if ((lineasPorBoleta[f.boleta.trim().toUpperCase()]?.length ?? 0) > 1)
                  'Boleta repetida (líneas ${lineasPorBoleta[f.boleta.trim().toUpperCase()]!.join(', ')})',
              ],
    };
  }
}
