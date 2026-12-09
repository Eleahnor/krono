/// Reglas fijas del calendario escolar de ESCOM.
class HorarioAcademico {
  const HorarioAcademico._();

  static const duracionClaseMinutos = 90;
  static const inicioJornada = 7 * 60;
  static const finJornada = 21 * 60 + 30;

  /// Duración estándar de una cita (las franjas se dividen en huecos de este tamaño).
  static const duracionCitaMinutos = 30;

  /// RN-08: las citas se agendan dentro del semestre vigente (hasta 180 días).
  static const diasMaximosAgenda = 180;

  /// Anticipación mínima por defecto si el profesor no configuró otra (horas).
  static const anticipacionPorDefectoHoras = 24;

  /// Periodo escolar vigente.
  static const periodoActual = '2027-1';

  static const descansos = <(int, int)>[
    (10 * 60, 10 * 60 + 30),
    (18 * 60, 18 * 60 + 30),
  ];

  static const bloques = <(String, String)>[
    ('07:00', '08:30'),
    ('08:30', '10:00'),
    ('10:30', '12:00'),
    ('12:00', '13:30'),
    ('13:30', '15:00'),
    ('15:00', '16:30'),
    ('16:30', '18:00'),
    ('18:30', '20:00'),
    ('20:00', '21:30'),
  ];

  static const dias = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];
  static const diasCortos = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

  static bool esBloqueValido(String inicio, String fin) =>
      bloques.contains((inicio, fin));

  /// Nombre del día (1 = lunes … 7 = domingo).
  static String nombreDia(int dia) => dias[(dia - 1).clamp(0, 6)];
}
