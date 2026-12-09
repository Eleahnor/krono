import 'package:flutter_test/flutter_test.dart';
import 'package:escomeet/core/errors/app_exception.dart';
import 'package:escomeet/domain/models/academico.dart';
import 'package:escomeet/domain/models/cita.dart';
import 'package:escomeet/domain/models/usuario.dart';
import 'package:escomeet/domain/rules/reglas_cita.dart';

void main() {
  // Martes 8 de diciembre de 2026, 09:00.
  final ahora = DateTime(2026, 12, 8, 9);
  final reglas = ReglasCita(ahora);
  const profesor = Usuario(id: 'P1', nombre: 'Ramírez', identificador: '10001', rol: Rol.profesor, anticipacionHoras: 24);
  const franjas = [
    Franja(id: 'F1', profesorId: 'P1', diaSemana: 3, horaInicio: '12:00', horaFin: '13:00'), // miércoles
  ];
  final miercoles = DateTime(2026, 12, 9, 12);

  Cita cita({
    String id = 'C1',
    DateTime? fecha,
    EstadoCita estado = EstadoCita.pendiente,
    DateTime? propuesta,
    String? propuestaDe,
  }) =>
      Cita(
        id: id,
        solicitanteId: 'A1',
        alumnoIds: const ['A1', 'A2'],
        profesorId: 'P1',
        fechaHora: fecha ?? DateTime(2026, 12, 16, 12),
        proposito: PropositoCita.asesoriaPersonal,
        contexto: ContextoCita.clase,
        motivo: 'Dudas',
        estado: estado,
        propuestaFecha: propuesta,
        propuestaDeId: propuestaDe,
        creadaEn: ahora,
        actualizadaEn: ahora,
      );

  group('huecos disponibles (RF-16, RN-08)', () {
    test('divide la franja en citas de 30 min respetando la anticipación', () {
      final huecos = reglas.huecosDisponibles(
        profesor: profesor,
        franjas: franjas,
        ocupados: const [],
        desde: ahora,
        dias: 8,
      );
      // Mañana (miércoles 9) está a 27 h: cumple 24 h. El siguiente miércoles queda fuera de la ventana.
      expect(huecos, [
        DateTime(2026, 12, 9, 12),
        DateTime(2026, 12, 9, 12, 30),
      ]);
    });

    test('excluye huecos ocupados, clases y los que no cumplen anticipación', () {
      final huecos = reglas.huecosDisponibles(
        profesor: profesor.copyWith(anticipacionHoras: 48),
        franjas: franjas,
        ocupados: ReglasCita.ocupadosDe([cita(fecha: DateTime(2026, 12, 16, 12), estado: EstadoCita.aceptada)]),
        bloqueos: const [(dia: 3, inicio: 12 * 60 + 30, fin: 14 * 60)],
        desde: ahora,
        dias: 14,
      );
      expect(huecos, isEmpty);
    });

    test('las citas canceladas liberan el horario', () {
      final huecos = reglas.huecosDisponibles(
        profesor: profesor,
        franjas: franjas,
        ocupados: ReglasCita.ocupadosDe([cita(fecha: miercoles, estado: EstadoCita.cancelada)]),
        desde: ahora,
        dias: 2,
      );
      expect(huecos, contains(miercoles));
    });
  });

  group('validación de solicitud (RF-20)', () {
    test('bloquea fechas pasadas, fuera de franja, ocupadas y a más de 180 días', () {
      void validar(DateTime f, {List<Ocupado> ocupados = const []}) => reglas.validarHorario(
            profesor: profesor,
            fecha: f,
            franjas: franjas,
            ocupados: ocupados,
          );
      expect(() => validar(DateTime(2026, 12, 1, 12)), throwsA(isA<AppException>()));
      expect(() => validar(DateTime(2026, 12, 9, 10)), throwsA(isA<AppException>()));
      expect(() => validar(DateTime(2027, 7, 7, 12)), throwsA(isA<AppException>()));
      expect(
        () => validar(miercoles, ocupados: ReglasCita.ocupadosDe([cita(fecha: miercoles)])),
        throwsA(isA<ConflictoException>()),
      );
      expect(() => validar(miercoles), returnsNormally);
    });

    test('respeta la anticipación configurada por el profesor', () {
      expect(
        () => ReglasCita(DateTime(2026, 12, 9, 8)).validarHorario(
          profesor: profesor,
          fecha: miercoles,
          franjas: franjas,
          ocupados: const [],
        ),
        throwsA(isA<AppException>()),
      );
    });

    test('las fechas recurrentes no pasan del semestre', () {
      final fechas = reglas.fechasRecurrentes(DateTime(2027, 5, 26, 12), 4);
      expect(fechas.length, 2); // el límite es el 6 de junio de 2027
    });
  });

  group('transiciones (RF-20)', () {
    test('aceptar solo una vez y solo el profesor', () {
      final c = cita();
      expect(() => reglas.aceptar(c, 'P2'), throwsA(isA<AppException>()));
      final aceptada = reglas.aceptar(c, 'P1', mensaje: 'Nos vemos');
      expect(aceptada.estado, EstadoCita.aceptada);
      expect(aceptada.respuesta, 'Nos vemos');
      expect(() => reglas.aceptar(aceptada, 'P1'), throwsA(isA<ConflictoException>()));
    });

    test('rechazo con contrapropuesta que el alumno acepta', () {
      final otra = DateTime(2026, 12, 17, 16);
      final rechazada = reglas.rechazar(cita(), 'P1', motivo: 'Junta', contrapropuesta: otra);
      expect(rechazada.estado, EstadoCita.rechazada);
      expect(rechazada.propuestaFecha, otra);
      expect(() => reglas.aceptarContrapropuesta(rechazada, 'A2'), throwsA(isA<AppException>()));
      final aceptada = reglas.aceptarContrapropuesta(rechazada, 'A1');
      expect(aceptada.estado, EstadoCita.aceptada);
      expect(aceptada.fechaHora, otra);
      expect(aceptada.propuestaFecha, isNull);
    });

    test('reagenda: la contraparte decide; rechazar conserva la fecha', () {
      final original = DateTime(2026, 12, 16, 12);
      final nueva = DateTime(2026, 12, 18, 12);
      final c = cita(fecha: original, estado: EstadoCita.aceptada);
      final propuesta = reglas.proponerReagenda(c, 'P1', nueva, anticipacionHoras: 24);
      expect(propuesta.estado, EstadoCita.reagendada);
      expect(() => reglas.responderReagenda(propuesta, 'P1', aceptar: true), throwsA(isA<AppException>()));
      expect(reglas.responderReagenda(propuesta, 'A1', aceptar: true).fechaHora, nueva);
      final rechazo = reglas.responderReagenda(propuesta, 'A1', aceptar: false);
      expect(rechazo.estado, EstadoCita.aceptada);
      expect(rechazo.fechaHora, original);
    });

    test('el alumno no cancela ni reagenda sin la anticipación mínima', () {
      final c = cita(fecha: DateTime(2026, 12, 8, 20), estado: EstadoCita.aceptada);
      expect(() => reglas.cancelar(c, 'A1', anticipacionHoras: 24), throwsA(isA<AppException>()));
      expect(
        () => reglas.proponerReagenda(c, 'A1', DateTime(2026, 12, 16, 12), anticipacionHoras: 24),
        throwsA(isA<AppException>()),
      );
      // El profesor sí puede cancelar.
      expect(reglas.cancelar(c, 'P1', anticipacionHoras: 24).estado, EstadoCita.cancelada);
      // Una solicitud pendiente se puede retirar en cualquier momento.
      expect(reglas.cancelar(cita(fecha: DateTime(2026, 12, 8, 20)), 'A1', anticipacionHoras: 24).estado,
          EstadoCita.cancelada);
    });
  });

  group('cierre mutuo y asistencia (RN-09, RF-24, RF-25)', () {
    final despues = ReglasCita(DateTime(2026, 12, 16, 12, 40));
    final aceptada = cita(fecha: DateTime(2026, 12, 16, 12), estado: EstadoCita.aceptada);
    CierreCita cierre(String id) => CierreCita(
          usuarioId: id,
          realizada: true,
          lugarRespetado: true,
          duracionAdecuada: true,
          fecha: DateTime(2026, 12, 16, 13),
        );

    test('finaliza solo cuando ambas partes responden', () {
      expect(() => reglas.registrarCierre(aceptada, cierre('P1')), throwsA(isA<AppException>()));
      final uno = despues.registrarCierre(aceptada, cierre('P1'));
      expect(uno.estado, EstadoCita.aceptada);
      expect(() => despues.registrarCierre(uno, cierre('P1')), throwsA(isA<ConflictoException>()));
      expect(() => despues.registrarCierre(uno, cierre('A2')), throwsA(isA<AppException>()));
      expect(despues.registrarCierre(uno, cierre('A1')).estado, EstadoCita.finalizada);
    });

    test('en convocatorias del profesor responde cualquier asistente', () {
      final convocatoria = Cita(
        id: 'C9',
        solicitanteId: 'P1',
        alumnoIds: const ['A1', 'A2'],
        profesorId: 'P1',
        fechaHora: DateTime(2026, 12, 16, 12),
        proposito: PropositoCita.asesoriaGrupal,
        contexto: ContextoCita.clase,
        motivo: '',
        estado: EstadoCita.aceptada,
        creadaEn: ahora,
        actualizadaEn: ahora,
      );
      final uno = despues.registrarCierre(convocatoria, cierre('P1'));
      expect(uno.estado, EstadoCita.aceptada);
      expect(despues.registrarCierre(uno, cierre('A2')).estado, EstadoCita.finalizada);
    });

    test('QR dinámico: expira y solo registra a asistentes', () {
      final conQr = despues.generarQr(aceptada, 'P1', 'tok123');
      final datos = ReglasCita.leerQr(ReglasCita.contenidoQr(conQr))!;
      expect(datos.citaId, aceptada.id);
      expect(despues.registrarAsistencia(conQr, 'A2', datos.token).asistentes, ['A2']);
      expect(() => despues.registrarAsistencia(conQr, 'A9', datos.token), throwsA(isA<AppException>()));
      expect(() => despues.registrarAsistencia(conQr, 'A2', 'otro'), throwsA(isA<AppException>()));
      final tarde = ReglasCita(DateTime(2026, 12, 16, 12, 42));
      expect(() => tarde.registrarAsistencia(conQr, 'A2', datos.token), throwsA(isA<AppException>()));
      expect(ReglasCita.leerQr('https://otra.cosa'), isNull);
    });

    test('reportar que no se realizó cancela la cita', () {
      final r = despues.reportarNoRealizada(aceptada, 'A2', detalle: 'No llegó');
      expect(r.estado, EstadoCita.cancelada);
      expect(r.respuesta, contains('No llegó'));
    });
  });

  test('contexto de la solicitud (RF-18)', () {
    expect(ReglasCita.contextoPara(esEquipoTT: true, esTutorado: true, esDeClase: true), ContextoCita.equipoTT);
    expect(ReglasCita.contextoPara(esEquipoTT: false, esTutorado: true, esDeClase: true), ContextoCita.clase);
    expect(ReglasCita.contextoPara(esEquipoTT: false, esTutorado: true, esDeClase: false), ContextoCita.tutorado);
    expect(ReglasCita.contextoPara(esEquipoTT: false, esTutorado: false, esDeClase: false), ContextoCita.otro);
  });

  test('serialización de cita ida y vuelta', () {
    final c = cita(estado: EstadoCita.reagendada, propuesta: DateTime(2026, 12, 18, 12), propuestaDe: 'P1');
    final copia = Cita.fromJson(c.toJson());
    expect(copia.toJson(), c.toJson());
  });
}
