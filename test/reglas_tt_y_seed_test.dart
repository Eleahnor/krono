import 'package:flutter_test/flutter_test.dart';
import 'package:escomeet/core/constants/horario_academico.dart';
import 'package:escomeet/core/errors/app_exception.dart';
import 'package:escomeet/core/utils/fechas.dart';
import 'package:escomeet/core/utils/validadores.dart';
import 'package:escomeet/data/seed/seed_data.dart';
import 'package:escomeet/domain/models/catalogo.dart';
import 'package:escomeet/domain/models/cita.dart';
import 'package:escomeet/domain/models/trabajo_terminal.dart';
import 'package:escomeet/domain/models/usuario.dart';
import 'package:escomeet/domain/rules/reglas_tt.dart';

void main() {
  group('RN-06 integración de TT', () {
    const base = TrabajoTerminal(
      id: 'T',
      folio: '2026-B001',
      titulo: 'Prueba',
      etapa: EtapaTT.tt1,
      periodo: '2027-1',
      alumnoIds: ['A1'],
      directorIds: ['P1'],
      sinodalIds: ['P2', 'P3', 'P4'],
      seguimientoId: 'P5',
    );

    test('acepta un TT completo', () => expect(() => ReglasTT.validarCompleto(base), returnsNormally));

    test('rechaza cantidades fuera de rango y roles duplicados', () {
      expect(() => ReglasTT.validarParcial(base.copyWith(alumnoIds: [])), throwsA(isA<AppException>()));
      expect(() => ReglasTT.validarParcial(base.copyWith(alumnoIds: ['A1', 'A2', 'A3', 'A4', 'A5'])),
          throwsA(isA<AppException>()));
      expect(() => ReglasTT.validarParcial(base.copyWith(directorIds: ['P1', 'P6', 'P7'])),
          throwsA(isA<AppException>()));
      expect(() => ReglasTT.validarParcial(base.copyWith(directorIds: ['P2'])), throwsA(isA<AppException>()));
    });

    test('alta manual admite sinodales pendientes; la carga de CATT no', () {
      final parcial = base.copyWith(sinodalIds: ['P2']);
      expect(() => ReglasTT.validarParcial(parcial), returnsNormally);
      expect(ReglasTT.faltantes(parcial), isNotEmpty);
      expect(() => ReglasTT.validarCompleto(parcial), throwsA(isA<AppException>()));
    });

    test('RN-07 cuotas y máximo de 5 citas de seguimiento', () {
      final ahora = DateTime(2026, 12, 8);
      Cita cita(int i, EstadoCita e, String profesor) => Cita(
            id: 'C$i',
            solicitanteId: 'A1',
            alumnoIds: const ['A1'],
            profesorId: profesor,
            fechaHora: ahora.add(Duration(days: i)),
            proposito: PropositoCita.revisionTT,
            contexto: ContextoCita.equipoTT,
            ttId: 'T',
            motivo: '',
            estado: e,
            creadaEn: ahora,
            actualizadaEn: ahora,
          );
      final citas = [
        for (var i = 0; i < 3; i++) cita(i, EstadoCita.finalizada, 'P5'),
        cita(3, EstadoCita.aceptada, 'P5'),
        cita(4, EstadoCita.cancelada, 'P5'),
        cita(5, EstadoCita.finalizada, 'P2'),
      ];
      final cuotas = ReglasTT.cuotas(base, citas);
      final seguimiento = cuotas.firstWhere((c) => c.rol == RolTT.seguimiento);
      expect(seguimiento.cumplida, isTrue);
      expect(seguimiento.enLimite, isFalse);
      expect(cuotas.firstWhere((c) => c.profesorId == 'P2').cumplida, isTrue);
      expect(cuotas.firstWhere((c) => c.profesorId == 'P3').cumplida, isFalse);
      expect(() => ReglasTT.validarNuevaCita(base, 'P5', citas), returnsNormally);
      final llenas = [...citas, cita(6, EstadoCita.pendiente, 'P5')];
      expect(() => ReglasTT.validarNuevaCita(base, 'P5', llenas), throwsA(isA<AppException>()));
      expect(() => ReglasTT.validarNuevaCita(base, 'P1', llenas), returnsNormally); // directores sin límite
    });
  });

  group('datos de demostración', () {
    final cat = Catalogo(
      usuarios: SeedData.usuarios,
      materias: SeedData.materias,
      grupos: SeedData.grupos,
      clases: SeedData.clases,
      inscripciones: SeedData.inscripciones,
      franjas: SeedData.franjas,
      trabajosTerminales: SeedData.trabajosTerminales,
      edificios: SeedData.edificios,
      amistades: SeedData.amistades,
      equipos: SeedData.equipos,
    );

    test('identificadores válidos y únicos (RN-01 a RN-03)', () {
      final vistos = <String>{};
      for (final u in SeedData.usuarios) {
        if (u.identificador.isNotEmpty) expect(vistos.add(u.identificador), isTrue, reason: u.id);
        if (u.esAlumno) {
          expect(Validadores.boleta(u.identificador), isNull, reason: u.id);
          expect(u.carrera, isNotNull);
        } else if (u.identificador.isNotEmpty) {
          expect(Validadores.numeroEmpleado(u.identificador), isNull, reason: u.id);
        }
      }
    });

    test('grupos con clave RN-05 coherente con la carrera', () {
      for (final g in SeedData.grupos) {
        expect(Validadores.grupo(g.clave), isNull, reason: g.id);
        expect(CarreraX.desdeLetra(g.clave[1]), g.carrera, reason: g.id);
      }
    });

    test('ningún alumno ni profesor tiene clases traslapadas', () {
      for (final u in SeedData.usuarios) {
        final clases = cat.clasesDe(u);
        for (var i = 0; i < clases.length; i++) {
          for (var j = i + 1; j < clases.length; j++) {
            final a = clases[i].clase;
            final b = clases[j].clase;
            final choca = a.diaSemana == b.diaSemana &&
                Fechas.traslapan(Fechas.minutos(a.horaInicio), Fechas.minutos(a.horaFin),
                    Fechas.minutos(b.horaInicio), Fechas.minutos(b.horaFin));
            expect(choca, isFalse, reason: '${u.id}: ${a.id} vs ${b.id}');
          }
        }
      }
    });

    test('clases en bloques oficiales y alumnos en grupos de su carrera', () {
      for (final c in SeedData.clases) {
        expect(HorarioAcademico.esBloqueValido(c.horaInicio, c.horaFin), isTrue, reason: c.id);
        expect(Validadores.salon(c.salon), isNull, reason: c.id);
      }
      for (final i in SeedData.inscripciones) {
        expect(cat.usuario(i.alumnoId)!.carrera, cat.grupo(i.grupoId)!.carrera, reason: i.id);
      }
    });

    test('los TT de ejemplo cumplen RN-06 y las citas son coherentes', () {
      for (final tt in SeedData.trabajosTerminales) {
        expect(() => ReglasTT.validarCompleto(tt), returnsNormally, reason: tt.folio);
      }
      for (final c in SeedData.citas(DateTime(2026, 12, 8))) {
        expect(cat.usuario(c.profesorId)?.atiendeCitas, isTrue, reason: c.id);
        expect(c.alumnoIds, contains(c.solicitanteId), reason: c.id);
      }
    });

    test('profesores vinculados y buscador', () {
      final ana = cat.usuario('A1')!;
      final vinculos = cat.profesoresDeAlumno(ana);
      expect(vinculos['P1'], containsAll([VinculoProfesor.clase, VinculoProfesor.tt]));
      expect(vinculos['P4'], containsAll([VinculoProfesor.tt, VinculoProfesor.tutor]));
      expect(cat.funcionesDe(cat.usuario('P4')!), containsAll([FuncionProfesor.tutor, FuncionProfesor.seguimiento]));
      expect(cat.funcionesDe(cat.usuario('X1')!), contains(FuncionProfesor.externo));
      expect(cat.usuarioPorCodigo(Catalogo.codigoDe('A3'))?.id, 'A3');
    });
  });
}
