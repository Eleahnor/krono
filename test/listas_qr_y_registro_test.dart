import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:escomeet/core/errors/app_exception.dart';
import 'package:escomeet/core/utils/validadores.dart';
import 'package:escomeet/data/importacion/lector_archivos.dart';
import 'package:escomeet/data/importacion/lector_xlsx.dart';
import 'package:escomeet/data/providers.dart';
import 'package:escomeet/domain/models/catalogo.dart';
import 'package:escomeet/domain/models/usuario.dart';
import 'package:escomeet/domain/repositories/repositorios.dart';
import 'package:escomeet/domain/rules/horario_compartido.dart';
import 'package:escomeet/domain/rules/reglas_lista_grupo.dart';
import 'package:escomeet/features/auth/viewmodels/sesion_viewmodel.dart';
import 'package:escomeet/features/horario/viewmodels/horario_viewmodel.dart';
import 'package:escomeet/features/listas/viewmodels/listas_viewmodel.dart';
import 'package:escomeet/features/tt/viewmodels/tt_viewmodel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

/// Construye un .xlsx mínimo en memoria (como lo guarda Excel).
Uint8List xlsx(List<List<Object?>> filas, {List<String> compartidos = const []}) {
  String celda(int f, int c, Object? v) {
    final ref = '${String.fromCharCode(65 + c)}${f + 1}';
    return switch (v) {
      null => '',
      int i when i < 0 => '<c r="$ref" t="s"><v>${-i - 1}</v></c>', // índice compartido codificado en negativo
      num n => '<c r="$ref"><v>$n</v></c>',
      String s when s.startsWith('=') => '<c r="$ref" t="str"><f>X</f><v>${s.substring(1)}</v></c>',
      String s => '<c r="$ref" t="inlineStr"><is><t>$s</t></is></c>',
      _ => '',
    };
  }

  final hoja = StringBuffer('<?xml version="1.0" encoding="UTF-8"?>'
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><sheetData>');
  for (final (f, fila) in filas.indexed) {
    hoja.write('<row r="${f + 1}">');
    for (final (c, v) in fila.indexed) {
      hoja.write(celda(f, c, v));
    }
    hoja.write('</row>');
  }
  hoja.write('</sheetData></worksheet>');
  final zip = Archive()
    ..add(ArchiveFile.string('xl/workbook.xml',
        '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
        '<sheets><sheet name="Hoja1" sheetId="1" r:id="rId1"/></sheets></workbook>'))
    ..add(ArchiveFile.string('xl/_rels/workbook.xml.rels',
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
        '<Relationship Id="rId1" Type="worksheet" Target="worksheets/sheet1.xml"/></Relationships>'))
    ..add(ArchiveFile.string('xl/sharedStrings.xml',
        '<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
        '${compartidos.map((s) => '<si><r><t>${s.substring(0, 1)}</t></r><r><t>${s.substring(1)}</t></r></si>').join()}'
        '</sst>'))
    ..add(ArchiveFile.string('xl/worksheets/sheet1.xml', hoja.toString()));
  return ZipEncoder().encodeBytes(zip);
}

void main() {
  // ------------------------------------------------------------ registro
  group('registro seguro (RN-04)', () {
    test('solo @ipn.mx puede registrarse como profesor', () {
      expect(Validadores.correoRegistro('profe@ipn.mx', esProfesor: true), isNull);
      expect(Validadores.correoRegistro('Profe@IPN.MX ', esProfesor: true), isNull);
      expect(Validadores.correoRegistro('alguien@gmail.com', esProfesor: true), isNotNull);
      expect(Validadores.correoRegistro('alumno@alumno.ipn.mx', esProfesor: true), isNotNull);
      expect(Validadores.correoRegistro('x@ipn.mx.evil.com', esProfesor: true), isNotNull);
      expect(Validadores.correoRegistro('alguien@gmail.com', esProfesor: false), isNull);
    });

    test('el repositorio rechaza un profesor sin correo institucional', () async {
      final c = ProviderContainer.test(overrides: await overridesDePrueba(), retry: (_, _) => null);
      await c.read(sesionProvider.future);
      DatosRegistro datos(String correo, Rol rol) => DatosRegistro(
            rol: rol,
            identificador: rol == Rol.profesor ? '77777' : '2025630999',
            nombre: 'Prueba',
            correo: correo,
            password: 'segura123',
          );
      await expectLater(
        c.read(sesionProvider.notifier).registrar(datos('falso@gmail.com', Rol.profesor)),
        throwsA(isA<AppException>().having((e) => e.mensaje, 'mensaje', contains('@ipn.mx'))),
      );
      await expectLater(
        c.read(sesionProvider.notifier).registrar(datos('coordinador@gmail.com', Rol.catt)),
        throwsA(isA<AppException>()),
      );
      await c.read(sesionProvider.notifier).registrar(datos('nuevo.profe@ipn.mx', Rol.profesor));
      expect(c.read(sesionProvider).value?.rol, Rol.profesor);
    });
  });

  // ------------------------------------------------------- listas (RF-09)
  group('lectura de listas de grupo', () {
    const pdfSaes = '''
INSTITUTO POLITÉCNICO NACIONAL
ESCUELA SUPERIOR DE CÓMPUTO
LISTA DE ALUMNOS        Periodo 2027-1
Grupo: 1CM1     Unidad de aprendizaje: CÁLCULO
No.  Boleta       Nombre
1    2024630101   LÓPEZ DÍAZ MARIANA
2    2024630102   CASTILLO REYES, JORGE
3    dae63a0042   FLORES DE LA CRUZ CAMILA
4    2024630103
ORTIZ LUNA FERNANDA
Página 1 de 1''';

    test('PDF del SAES: boleta, nombre y grupo del encabezado', () {
      final filas = ReglasListaGrupo.desdeTexto(pdfSaes);
      expect(filas.map((f) => f.boleta), ['2024630101', '2024630102', 'DAE63A0042', '2024630103']);
      expect(filas.map((f) => f.nombre), [
        'López Díaz Mariana',
        'Castillo Reyes Jorge',
        'Flores de la Cruz Camila',
        'Ortiz Luna Fernanda', // nombre en el renglón siguiente
      ]);
      expect(filas.every((f) => f.grupo == '1CM1'), isTrue);
      expect(ReglasListaGrupo.revisar(filas, claveGrupo: '1CM1').values.every((e) => e.isEmpty), isTrue);
    });

    test('Excel con apellidos separados y columna secuencia', () {
      final filas = ReglasListaGrupo.desdeTabla([
        ['Lista del grupo'],
        ['No.', 'Boleta', 'Apellido paterno', 'Apellido materno', 'Nombre(s)', 'Secuencia'],
        ['1', '2024630101', 'LÓPEZ', 'DÍAZ', 'MARIANA', '1CM1'],
        ['2', '2024630102', 'Castillo', 'Reyes', 'Jorge', '1CM2'],
        ['', '', '', '', '', ''],
        ['3', '12345', 'Sin', 'Boleta', 'Válida', '1CM1'],
      ]);
      expect(filas, hasLength(3));
      expect(filas.first.nombre, 'López Díaz Mariana');
      final revision = ReglasListaGrupo.revisar(filas, claveGrupo: '1CM1');
      expect(revision[filas[0]], isEmpty);
      expect(revision[filas[1]]!.single, contains('1CM2'));
      expect(revision[filas[2]], isNotEmpty); // boleta inválida
    });

    test('boletas repetidas y renglones excluidos', () {
      final filas = ReglasListaGrupo.desdeTexto('2024630101 Ana\n2024630101 Ana otra vez\n2024630102');
      var revision = ReglasListaGrupo.revisar(filas, claveGrupo: '1CM1');
      expect(revision[filas[0]]!.single, contains('repetida'));
      expect(revision[filas[2]], contains('Falta el nombre'));
      filas[1].incluir = false;
      revision = ReglasListaGrupo.revisar(filas, claveGrupo: '1CM1');
      expect(revision[filas[0]], isEmpty);
      expect(revision[filas[1]], isEmpty);
    });
  });

  // --------------------------------------------------------------- xlsx
  group('lector de Excel', () {
    test('textos compartidos, en línea, números y celdas vacías', () {
      final bytes = xlsx([
        ['Boleta', -1, null, 'Grupo'],
        [2023630001, 'Ana García', null, '=1CM1'],
        [2.023630002e9, -2, null, '1CM1'],
      ], compartidos: ['Nombre', 'Luis Pérez']);
      expect(LectorXlsx.leer(bytes), [
        ['Boleta', 'Nombre', '', 'Grupo'],
        ['2023630001', 'Ana García', '', '1CM1'],
        ['2023630002', 'Luis Pérez', '', '1CM1'],
      ]);
    });

    test('un archivo que no es xlsx da un error claro', () {
      expect(() => LectorXlsx.leer(Uint8List.fromList(utf8.encode('hola'))), throwsA(isA<AppException>()));
      expect(LectorArchivos.leer(Uint8List(0), 'lista.xls'), throwsA(isA<AppException>()));
    });

    test('RF-13: la CATT importa TT desde .xlsx', () async {
      final c = ProviderContainer.test(overrides: await overridesDePrueba(), retry: (_, _) => null);
      await c.read(sesionProvider.future);
      await c.read(sesionProvider.notifier).iniciarSesion('20001', 'escomeet123'); // CATT
      final bytes = xlsx([
        ['Trabajos Terminales 2027-1'],
        ['Folio', 'Título', 'Etapa', 'Alumnos', 'Directores', 'Sinodales', 'Seguimiento'],
        ['2027-B001', 'Detector de plagas', 'TT1', '2023630004\n2025630006', 10001, '10002;10003;10004', 10005],
      ]);
      final contenido = await LectorArchivos.leer(bytes, 'tt.xlsx');
      final filas = c.read(ttViewModelProvider).leerTabla((contenido as TablaImportada).filas);
      expect(filas, hasLength(1));
      expect(filas.single.linea, 3);
      expect(FilaImportacionTT.lista(filas.single.integrantes), ['2023630004', '2025630006']);
      expect(filas.single.directores, '10001');
    });
  });

  // ----------------------------------------------------- listas en la app
  group('listas en la app (RF-09)', () {
    late ProviderContainer c;
    setUp(() async {
      c = ProviderContainer.test(overrides: await overridesDePrueba(), retry: (_, _) => null);
      await c.read(sesionProvider.future);
    });

    Future<void> entrarComo(String id) async {
      if (c.read(sesionProvider).value != null) await c.read(sesionProvider.notifier).cerrarSesion();
      await c.read(sesionProvider.notifier).iniciarSesion(id, 'escomeet123');
    }

    test('el alumno de la lista es "de clase" aunque no tenga el grupo', () async {
      await entrarComo('DAE63A0042'); // Camila (A6) está en la lista de 3AM1 de P1
      final cat = await c.read(catalogoProvider.future);
      final camila = cat.usuario('A6')!;
      expect(cat.gruposDeAlumno('A6').map((g) => g.id), isNot(contains('G13')));
      expect(cat.gruposEnComun('A6', 'P1').map((g) => g.id), contains('G13'));
      expect(cat.profesoresDeAlumno(camila)['P1'], contains(VinculoProfesor.clase));
      final sugeridos = await c.read(gruposSugeridosProvider.future);
      expect(sugeridos.map((s) => s.grupo.id), ['G13']);

      await c.read(horarioViewModelProvider).inscribirse(sugeridos.single.grupo);
      expect(await c.read(gruposSugeridosProvider.future), isEmpty);
    });

    test('el profesor importa su lista y solo él la puede modificar', () async {
      await entrarComo('10001'); // Ramírez (P1)
      final cat = await c.read(catalogoProvider.future);
      final g1 = cat.grupo('G1')!;
      final vm = c.read(listasViewModelProvider);
      final filas = vm.leerTexto('Boleta\tNombre\n2024630101\tMariana López Díaz\n2025630200\tNUEVO ALUMNO');
      expect(await vm.guardar(g1, filas), 2); // una actualiza, otra es nueva
      final lista = await c.read(listaDeGrupoProvider('G1').future);
      expect(lista, hasLength(6));
      expect(lista.where((a) => a.cuenta != null).map((a) => a.alumno.boleta), containsAll(['2023630001', '2024630003']));
      expect(lista.firstWhere((a) => a.alumno.boleta == '2023630001').enHorario, isTrue);

      final g2 = cat.grupo('G2')!; // de Torres (P2)
      expect(() => vm.agregar(g2, boleta: '2025630201', nombre: 'Intruso'), throwsA(isA<AppException>()));
    });
  });

  // ---------------------------------------------------- horario por QR
  group('horario compartido por QR (RF-08)', () {
    late ProviderContainer c;
    setUp(() async {
      c = ProviderContainer.test(overrides: await overridesDePrueba(), retry: (_, _) => null);
      await c.read(sesionProvider.future);
    });

    Future<void> entrarComo(String id) async {
      if (c.read(sesionProvider).value != null) await c.read(sesionProvider.notifier).cerrarSesion();
      await c.read(sesionProvider.notifier).iniciarSesion(id, 'escomeet123');
    }

    test('ida y vuelta del QR y reconocimiento de otros QR', () async {
      await entrarComo('2023630001'); // Ana
      final qr = await c.read(horarioViewModelProvider).qrDeMiHorario();
      expect(qr, startsWith(HorarioQr.prefijo));
      expect(qr.length, lessThan(HorarioQr.maxCaracteres));
      final leido = HorarioQr.leer(qr) as QrHorarioEscomeet;
      expect(leido.horario.autor, 'Anita'); // apodo de Ana (nombreMostrar)
      expect(leido.horario.grupos.map((g) => g.grupoId).toSet(), {'G1', 'G3', 'G4', 'G6'});
      final calculo = leido.horario.grupos.firstWhere((g) => g.grupoId == 'G1');
      expect(calculo.sesiones.map((s) => (s.dia, s.inicio, s.salon)), [(1, '07:00', '1001'), (4, '07:00', '1001')]);
      expect(calculo.profesorId, 'P1');

      expect(HorarioQr.leer('https://www.saes.escom.ipn.mx/comprobante?x=1'), isA<QrEnlaceExterno>());
      expect(HorarioQr.leer('escomeet:amigo:K00001'), isA<QrDesconocido>());
      expect(() => HorarioQr.leer('${HorarioQr.prefijo}no-es-base64!'), throwsA(isA<AppException>()));
    });

    test('Sofía importa el horario de Ana: agrega lo nuevo y omite lo que ya tiene', () async {
      await entrarComo('2023630001'); // Ana: G1, G3, G4, G6
      final qr = await c.read(horarioViewModelProvider).qrDeMiHorario();
      await entrarComo('2024630003'); // Sofía: G1, G4, G5, G6
      final horario = (HorarioQr.leer(qr) as QrHorarioEscomeet).horario;
      final vm = c.read(horarioViewModelProvider);
      final revision = vm.revisarCompartido(await c.read(catalogoProvider.future), horario);
      final porGrupo = {for (final r in revision) r.grupo.grupoId: r.estado};
      expect(porGrupo['G1'], EstadoGrupoCompartido.yaLoTienes);
      expect(porGrupo['G3'], EstadoGrupoCompartido.nuevo); // POO, lunes y jueves 08:30

      final nuevos = [for (final r in revision) if (r.estado == EstadoGrupoCompartido.nuevo) r.grupo];
      expect(await vm.importarCompartido(nuevos), nuevos.length);
      final cat = await c.read(catalogoProvider.future);
      expect(cat.gruposDeAlumno('A3').map((g) => g.id), contains('G3'));
    });

    test('un grupo desconocido se registra con sus sesiones y profesor', () async {
      await entrarComo('2022630005'); // Diego
      const horario = HorarioCompartido(autor: 'Alguien', grupos: [
        GrupoCompartido(
          grupoId: 'G-de-otro-telefono',
          clave: '5CV1',
          materia: 'Compiladores',
          periodo: '2027-1',
          profesorId: 'P2',
          sesiones: [(dia: 3, inicio: '18:30', fin: '20:00', salon: '3114', laboratorio: false)],
        ),
      ]);
      final vm = c.read(horarioViewModelProvider);
      expect(await vm.importarCompartido(horario.grupos), 1);
      final cat = await c.read(catalogoProvider.future);
      final nuevo = cat.gruposDeAlumno('A5').firstWhere((g) => g.clave == '5CV1');
      expect(nuevo.profesorId, 'P2');
      expect(cat.clasesDeGrupo(nuevo.id).single.salon, '3114');
      // Importarlo otra vez no lo duplica.
      final otraVez = vm.revisarCompartido(cat, horario).single;
      expect(otraVez.estado, isNot(EstadoGrupoCompartido.nuevo));
    });
  });
}
