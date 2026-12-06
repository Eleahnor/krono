import 'package:flutter_test/flutter_test.dart';
import 'package:krono/data/seed_data.dart';
import 'package:krono/models/cita.dart';
import 'package:krono/models/clase_horario.dart';
import 'package:krono/models/usuario.dart';
import 'package:krono/core/constants/horario_academico.dart';
import 'package:krono/core/utils/campus.dart';
import 'package:krono/services/amistad_service.dart';
import 'package:krono/services/cita_service.dart';
import 'package:krono/services/equipo_service.dart';
import 'package:krono/services/notificacion_service.dart';
import 'package:krono/services/recordatorio_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Datos académicos de prueba', () {
    test('alumnos, carreras, semestres, salones y horarios son válidos', () {
      SeedData.validarTodo();
      final alumnos = SeedData.usuarios.where(
        (usuario) => usuario.rol == Rol.alumno,
      );
      expect(
        alumnos.map((alumno) => alumno.carrera).toSet(),
        containsAll(Carrera.values),
      );
      expect(
        alumnos.every(
          (alumno) =>
              alumno.semestre != null &&
              alumno.semestre! >= 1 &&
              alumno.semestre! <= 12,
        ),
        isTrue,
      );
      expect(
        SeedData.grupos.every(
          (grupo) =>
              RegExp(r'^[1-4][0-2](0[1-9]|1[0-9]|20)$').hasMatch(grupo.salon),
        ),
        isTrue,
      );
      expect(
        SeedData.horariosPorGrupo.values.every(
          (clase) =>
              HorarioAcademico.esBloqueValido(clase.horaInicio, clase.horaFin),
        ),
        isTrue,
      );
      expect(HorarioAcademico.descansos, [(600, 630), (1080, 1110)]);
      expect(SeedData.horariosAlumnos.values.every(_sinTraslapes), isTrue);
      expect(SeedData.horariosProfesores.values.every(_sinTraslapes), isTrue);
      expect(descripcionSalon('1001'), 'Edificio 1 · Planta baja · Salón 01');
      expect(descripcionSalon('4201'), 'Edificio 4 · Piso 2 · Salón 01');
    });

    test('cada profesor imparte grupos de varias carreras', () {
      for (final profesor in SeedData.usuarios.where(
        (usuario) => usuario.rol == Rol.profesor,
      )) {
        final carreras = SeedData.grupos
            .where((grupo) => grupo.profesorId == profesor.id)
            .map((grupo) => grupo.carrera)
            .toSet();
        expect(carreras.length, greaterThan(1), reason: profesor.id);
      }
    });
  });

  group('CitaService reagendaciones', () {
    late NotificacionService notificaciones;
    late CitaService citas;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      notificaciones = NotificacionService();
      citas = CitaService(notificaciones: notificaciones);
    });

    test('el alumno puede aceptar la propuesta del profesor', () {
      final original = citas
          .citasDeProfesor('P1')
          .firstWhere((c) => c.id == 'C2');
      final propuesta = DateTime.now().add(const Duration(days: 12));

      expect(
        citas.proponerReagendacion(
          citaId: 'C2',
          solicitanteId: 'P1',
          fechaHora: propuesta,
          mensaje: 'Cambio de horario',
        ),
        isNull,
      );
      final solicitud = citas
          .citasDeAlumno('A2')
          .firstWhere((c) => c.id == 'C2');
      expect(solicitud.estado, EstadoCita.reagendacionPendienteProfesor);
      expect(solicitud.fechaHora, original.fechaHora);
      expect(solicitud.fechaHoraPropuesta, propuesta);

      expect(
        citas.aceptarReagendacion(citaId: 'C2', respondedorId: 'A2'),
        isNull,
      );
      final actualizada = citas
          .citasDeAlumno('A2')
          .firstWhere((c) => c.id == 'C2');
      expect(actualizada.estado, EstadoCita.aceptada);
      expect(actualizada.fechaHora, propuesta);
      expect(actualizada.fechaHoraPropuesta, isNull);
      expect(notificaciones.noLeidasDe('A2'), 1);
      expect(notificaciones.noLeidasDe('P1'), 1);
    });

    test(
      'el alumno propone un horario alternativo y el profesor lo acepta',
      () {
        final nuevaFecha = DateTime.now().add(const Duration(days: 15));
        final contrapropuesta = DateTime.now().add(const Duration(days: 18));

        expect(
          citas.proponerReagendacion(
            citaId: 'C2',
            solicitanteId: 'P1',
            fechaHora: nuevaFecha,
          ),
          isNull,
        );
        expect(
          citas.proponerReagendacion(
            citaId: 'C2',
            solicitanteId: 'A2',
            fechaHora: contrapropuesta,
          ),
          isNull,
        );
        expect(
          citas.citasDeAlumno('A2').firstWhere((c) => c.id == 'C2').estado,
          EstadoCita.reagendacionPendienteAlumno,
        );
        expect(
          citas.aceptarReagendacion(citaId: 'C2', respondedorId: 'P1'),
          isNull,
        );
        expect(
          citas.citasDeAlumno('A2').firstWhere((c) => c.id == 'C2').fechaHora,
          contrapropuesta,
        );
      },
    );

    test('rechazar la propuesta conserva la fecha y estado previos', () {
      final original = citas
          .citasDeAlumno('A2')
          .firstWhere((c) => c.id == 'C2');
      expect(
        citas.proponerReagendacion(
          citaId: 'C2',
          solicitanteId: 'P1',
          fechaHora: DateTime.now().add(const Duration(days: 12)),
        ),
        isNull,
      );

      expect(
        citas.rechazarReagendacion(citaId: 'C2', respondedorId: 'A2'),
        isNull,
      );
      final result = citas.citasDeAlumno('A2').firstWhere((c) => c.id == 'C2');
      expect(result.estado, EstadoCita.aceptada);
      expect(result.fechaHora, original.fechaHora);
      expect(result.fechaHoraPropuesta, isNull);
    });

    test('no permite que alguien ajeno responda a una propuesta', () {
      expect(
        citas.proponerReagendacion(
          citaId: 'C2',
          solicitanteId: 'P1',
          fechaHora: DateTime.now().add(const Duration(days: 12)),
        ),
        isNull,
      );
      expect(
        citas.aceptarReagendacion(citaId: 'C2', respondedorId: 'A1'),
        isNotNull,
      );
    });

    test('carrera y semestre se conservan al serializar un perfil', () {
      final alumno = SeedData.usuarioPorId('A5');
      final restaurado = Usuario.fromMap(alumno.toMap());
      expect(restaurado.carrera, Carrera.iia);
      expect(restaurado.semestre, 5);
    });
  });

  group('Equipos y citas grupales', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('los códigos de alumno son estables y únicos', () {
      final amistad = AmistadService();
      final codigoA1 = amistad.generarCodigo('A1');
      expect(amistad.generarCodigo('A1'), codigoA1);
      expect(amistad.alumnoIdPorCodigo(codigoA1), 'A1');
      expect(
        SeedData.usuarios
            .where((usuario) => usuario.rol == Rol.alumno)
            .map((usuario) => amistad.generarCodigo(usuario.id))
            .toSet()
            .length,
        SeedData.usuarios.where((usuario) => usuario.rol == Rol.alumno).length,
      );
    });

    test('solo crea equipo si comparten materia y grupo', () async {
      final equipos = EquipoService();
      final error = equipos.crear(
        nombre: 'Proyecto de programación',
        materiaId: 'M3',
        liderId: 'A1',
        integrantesIds: ['A2'],
      );

      expect(error, isNull);
      final equipo = equipos.deAlumno('A2').single;
      expect(equipo.liderId, 'A1');
      expect(equipo.integrantesIds, containsAll(['A1', 'A2']));
      expect(
        equipos.crear(
          nombre: 'Sin grupo común',
          materiaId: 'M1',
          liderId: 'A2',
          integrantesIds: ['A3'],
        ),
        isNotNull,
      );
      expect(
        equipos.crear(
          nombre: 'Sin integrantes',
          materiaId: 'M3',
          liderId: 'A1',
          integrantesIds: [],
        ),
        isNotNull,
      );
    });

    test('cita del equipo llega a sus integrantes y al profesor del grupo', () {
      final equipos = EquipoService();
      expect(
        equipos.crear(
          nombre: 'Equipo Krono',
          materiaId: 'M3',
          liderId: 'A1',
          integrantesIds: ['A2'],
        ),
        isNull,
      );
      final equipo = equipos.deAlumno('A1').single;
      final notificaciones = NotificacionService();
      final citas = CitaService(
        equipos: equipos,
        notificaciones: notificaciones,
      );

      expect(
        citas.crearCitaEquipo(
          equipoId: equipo.id,
          liderId: 'A1',
          grupoId: 'G3',
          fechaHora: DateTime.now().add(const Duration(days: 3)),
          motivo: 'Revisión del proyecto',
        ),
        isNull,
      );
      expect(
        citas
            .citasDeAlumno('A2')
            .singleWhere((cita) => cita.equipoId != null)
            .equipoId,
        equipo.id,
      );
      expect(
        citas
            .citasDeProfesor('P1')
            .singleWhere((cita) => cita.equipoId != null)
            .equipoId,
        equipo.id,
      );
      expect(notificaciones.noLeidasDe('A2'), 1);
      expect(notificaciones.noLeidasDe('P1'), 1);
      expect(
        citas.crearCitaEquipo(
          equipoId: equipo.id,
          liderId: 'A2',
          grupoId: 'G3',
          fechaHora: DateTime.now().add(const Duration(days: 3)),
          motivo: 'Solicitud inválida',
        ),
        isNotNull,
      );
    });
  });

  test('recordatorios configurados para una semana, un día y 30 minutos', () {
    expect(RecordatorioService.intervalos.map((intervalo) => intervalo.antes), [
      const Duration(days: 7),
      const Duration(days: 1),
      const Duration(minutes: 30),
    ]);
  });
}

bool _sinTraslapes(List<ClaseHorario> clases) {
  int minutos(String hora) {
    final partes = hora.split(':').map(int.parse).toList();
    return partes[0] * 60 + partes[1];
  }

  for (var dia = 1; dia <= 7; dia++) {
    final delDia = clases.where((clase) => clase.diaSemana == dia).toList()
      ..sort((a, b) => a.horaInicio.compareTo(b.horaInicio));
    for (var i = 1; i < delDia.length; i++) {
      if (minutos(delDia[i - 1].horaFin) > minutos(delDia[i].horaInicio)) {
        return false;
      }
    }
  }
  return true;
}
