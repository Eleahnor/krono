/// Validaciones de las reglas de negocio RN-01 a RN-05.
///
/// Cada método devuelve `null` si el valor es válido o un mensaje de error
/// listo para mostrarse en un `TextFormField` (validación en tiempo real).
class Validadores {
  const Validadores._();

  /// RN-01: boleta regular AAAA UU CCCC.
  static final _boletaRegular = RegExp(r'^(\d{4})(\d{2})(\d{4})$');

  /// RN-02: boleta de movilidad, 10 caracteres alfanuméricos con prefijo DAE,
  /// clave 63 y folio de 4 dígitos. El carácter intermedio queda libre hasta
  /// contar con muestras reales de DAE.
  static final _boletaMovilidad = RegExp(r'^DAE63[A-Z0-9]\d{4}$');

  /// RN-03: número de empleado numérico de 5 a 10 dígitos.
  static final _empleado = RegExp(r'^\d{5,10}$');

  /// RN-04: formato general de correo.
  static final _correo = RegExp(r'^[\w.+-]+@([\w-]+\.)+[a-zA-Z]{2,}$');

  /// RN-05: grupo, p. ej. 3CM1 (A = LCD, B = IIA, C = ISC; M/V = turno).
  static final grupoRegExp = RegExp(r'^[1-9][ABC][MV][1-9]\d?$');

  /// Clave de la unidad académica de ESCOM dentro de la boleta.
  static const claveEscom = '63';
  static const dominioAlumno = 'alumno.ipn.mx';
  static const dominioProfesor = 'ipn.mx';

  static String? boleta(String? valor, {DateTime? hoy}) {
    final texto = (valor ?? '').trim().toUpperCase();
    if (texto.isEmpty) return 'Ingresa tu boleta';
    if (texto.startsWith('DAE')) {
      return _boletaMovilidad.hasMatch(texto)
          ? null
          : 'Boleta de movilidad: DAE63 + 5 caracteres (10 en total)';
    }
    final m = _boletaRegular.firstMatch(texto);
    if (m == null) return 'La boleta tiene 10 dígitos (AAAA UU CCCC)';
    final anio = int.parse(m.group(1)!);
    final maximo = (hoy ?? DateTime.now()).year + 1;
    if (anio < 1993 || anio > maximo) {
      return 'El año de ingreso debe estar entre 1993 y $maximo';
    }
    if (m.group(2) == '00') return 'La clave de unidad académica no es válida';
    return null;
  }

  /// `true` si la boleta pertenece a ESCOM (clave 63). Otras claves IPN se
  /// aceptan por cambio de carrera (RN-01), pero se pueden señalar en la UI.
  static bool esBoletaEscom(String boleta) =>
      boleta.length == 10 && boleta.substring(4, 6) == claveEscom;

  static bool esBoletaMovilidad(String boleta) =>
      _boletaMovilidad.hasMatch(boleta.trim().toUpperCase());

  static String? numeroEmpleado(String? valor) {
    final texto = (valor ?? '').trim();
    if (texto.isEmpty) return 'Ingresa tu número de empleado';
    if (!_empleado.hasMatch(texto)) return 'Debe tener de 5 a 10 dígitos';
    return null;
  }

  static String? correo(String? valor, {bool requerido = true}) {
    final texto = (valor ?? '').trim();
    if (texto.isEmpty) return requerido ? 'Ingresa tu correo' : null;
    if (!_correo.hasMatch(texto)) return 'Correo no válido';
    return null;
  }

  /// RN-04: el correo institucional es opcional (se vincula después), pero si
  /// se captura debe ser del dominio correcto.
  static String? correoInstitucional(String? valor, {required bool esAlumno}) {
    final texto = (valor ?? '').trim().toLowerCase();
    if (texto.isEmpty) return null;
    final base = correo(texto);
    if (base != null) return base;
    final dominio = esAlumno ? dominioAlumno : dominioProfesor;
    if (!texto.endsWith('@$dominio')) return 'Debe terminar en @$dominio';
    return null;
  }

  /// Correo con el que una cuenta puede ser de profesor: solo el dominio
  /// exacto @ipn.mx (no @alumno.ipn.mx). El servidor aplica la misma regla.
  static bool esCorreoProfesor(String correo) =>
      RegExp(r'^[^@\s]+@ipn\.mx$').hasMatch(correo.trim().toLowerCase());

  /// Correo de registro (RN-04): los profesores se registran con su correo
  /// institucional para que nadie pueda hacerse pasar por docente.
  static String? correoRegistro(String? valor, {required bool esProfesor}) {
    final base = correo(valor);
    if (base != null) return base;
    if (esProfesor && !esCorreoProfesor(valor!)) {
      return 'Los profesores se registran con su correo @$dominioProfesor';
    }
    return null;
  }

  static bool esCorreoInstitucional(String correo) {
    final c = correo.trim().toLowerCase();
    return c.endsWith('@$dominioAlumno') || c.endsWith('@$dominioProfesor');
  }

  /// Identificador de inicio de sesión: boleta, número de empleado o correo.
  static String? identificador(String? valor) {
    final texto = (valor ?? '').trim();
    if (texto.isEmpty) return 'Ingresa tu boleta, número de empleado o correo';
    if (texto.contains('@')) return correo(texto);
    if (texto.toUpperCase().startsWith('DAE')) return boleta(texto);
    if (texto.length == 10 && boleta(texto) == null) return null;
    if (_empleado.hasMatch(texto)) return null;
    return 'Usa tu boleta (10 dígitos), número de empleado o correo';
  }

  static String? grupo(String? valor) {
    final texto = (valor ?? '').trim().toUpperCase();
    if (texto.isEmpty) return 'Ingresa el grupo';
    if (!grupoRegExp.hasMatch(texto)) return 'Formato de grupo inválido (ej. 3CM1)';
    return null;
  }

  static String? password(String? valor) {
    final texto = valor ?? '';
    if (texto.isEmpty) return 'Ingresa una contraseña';
    if (texto.length < 8) return 'Mínimo 8 caracteres';
    if (!RegExp(r'[A-Za-z]').hasMatch(texto) || !RegExp(r'\d').hasMatch(texto)) {
      return 'Combina letras y números';
    }
    return null;
  }

  static String? requerido(String? valor, [String campo = 'Este campo']) =>
      (valor ?? '').trim().isEmpty ? '$campo es obligatorio' : null;

  /// Salón ESCOM: edificio (1-5) + piso (0-2) + salón (01-20), o texto libre
  /// para laboratorios ("Lab 2").
  static String? salon(String? valor) {
    final texto = (valor ?? '').trim();
    if (texto.isEmpty) return 'Ingresa el salón o laboratorio';
    if (RegExp(r'^\d+$').hasMatch(texto) &&
        !RegExp(r'^[1-5][0-2](0[1-9]|1[0-9]|20)$').hasMatch(texto)) {
      return 'Formato edificio+piso+salón (ej. 1203)';
    }
    return null;
  }
}
