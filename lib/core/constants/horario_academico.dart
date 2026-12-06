class HorarioAcademico {
  static const duracionClaseMinutos = 90;
  static const inicioJornada = 7 * 60;
  static const finJornada = 21 * 60 + 30;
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

  static bool esBloqueValido(String inicio, String fin) =>
      bloques.contains((inicio, fin));
}
