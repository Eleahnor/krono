import '../../core/errors/app_exception.dart';
import '../models/cita.dart';
import '../models/trabajo_terminal.dart';

/// Avance de cuotas de un profesor en un TT durante el semestre (RN-07).
class CuotaTT {
  final String profesorId;
  final RolTT rol;
  final int finalizadas;
  final int agendadas;
  final int minimo;
  final int? maximo;

  const CuotaTT({
    required this.profesorId,
    required this.rol,
    required this.finalizadas,
    required this.agendadas,
    required this.minimo,
    this.maximo,
  });

  bool get cumplida => finalizadas >= minimo;
  bool get enLimite => maximo != null && finalizadas + agendadas >= maximo!;

  String get descripcion {
    final max = maximo == null ? '' : ' (máx. $maximo)';
    return '$finalizadas de $minimo$max · $agendadas agendada(s)';
  }
}

/// Reglas de Trabajo Terminal: integración (RN-06) y cuotas (RN-07).
class ReglasTT {
  const ReglasTT._();

  static const minimoSinodal = 1;
  static const minimoSeguimiento = 3;
  static const maximoSeguimiento = 5;

  /// Validación estricta (carga de la CATT): el TT debe estar completo.
  static void validarCompleto(TrabajoTerminal tt) {
    validarParcial(tt);
    final faltan = faltantes(tt);
    if (faltan.isNotEmpty) throw AppException(faltan.join(' '));
  }

  /// Validación para altas manuales (RF-14): admite sinodales y seguimiento
  /// pendientes de asignar, pero nunca más de lo permitido.
  static void validarParcial(TrabajoTerminal tt) {
    if (tt.folio.trim().isEmpty) throw const AppException('El folio es obligatorio.');
    if (tt.titulo.trim().isEmpty) throw const AppException('El título es obligatorio.');
    if (tt.alumnoIds.isEmpty || tt.alumnoIds.length > 4) {
      throw const AppException('Un TT tiene de 1 a 4 alumnos.');
    }
    if (tt.directorIds.isEmpty || tt.directorIds.length > 2) {
      throw const AppException('Un TT tiene 1 o 2 directores.');
    }
    if (tt.sinodalIds.length > 3) {
      throw const AppException('Un TT tiene exactamente 3 sinodales.');
    }
    if (tt.alumnoIds.toSet().length != tt.alumnoIds.length) {
      throw const AppException('Hay alumnos repetidos.');
    }
    final profesores = [...tt.directorIds, ...tt.sinodalIds, ?tt.seguimientoId];
    if (profesores.toSet().length != profesores.length) {
      throw const AppException('Un profesor no puede tener dos roles en el mismo TT.');
    }
  }

  static List<String> faltantes(TrabajoTerminal tt) => [
        if (tt.sinodalIds.length < 3) 'Faltan ${3 - tt.sinodalIds.length} sinodal(es).',
        if (tt.seguimientoId == null) 'Falta el profesor de seguimiento.',
      ];

  /// Cuotas de citas por profesor en el semestre (RN-07). Los directores no
  /// tienen límite, por lo que no aparecen.
  static List<CuotaTT> cuotas(TrabajoTerminal tt, List<Cita> citas) {
    List<Cita> de(String profesorId) => citas
        .where((c) => c.ttId == tt.id && c.profesorId == profesorId)
        .toList();
    CuotaTT cuota(String id, RolTT rol, int minimo, int? maximo) {
      final lista = de(id);
      return CuotaTT(
        profesorId: id,
        rol: rol,
        finalizadas: lista.where((c) => c.estado == EstadoCita.finalizada).length,
        agendadas: lista.where((c) => c.estado.ocupaHorario).length,
        minimo: minimo,
        maximo: maximo,
      );
    }

    return [
      for (final s in tt.sinodalIds) cuota(s, RolTT.sinodal, minimoSinodal, null),
      if (tt.seguimientoId != null)
        cuota(tt.seguimientoId!, RolTT.seguimiento, minimoSeguimiento, maximoSeguimiento),
    ];
  }

  /// Impide rebasar el máximo de citas con el profesor de seguimiento.
  static void validarNuevaCita(TrabajoTerminal tt, String profesorId, List<Cita> citas) {
    if (tt.seguimientoId != profesorId) return;
    final cuota = cuotas(tt, citas).firstWhere((c) => c.rol == RolTT.seguimiento);
    if (cuota.enLimite) {
      throw const AppException(
        'El TT ya alcanzó el máximo de 5 citas de seguimiento este semestre.',
      );
    }
  }
}
