import 'package:flutter_test/flutter_test.dart';
import 'package:escomeet/core/utils/campus.dart';
import 'package:escomeet/core/utils/validadores.dart';

void main() {
  final hoy = DateTime(2026, 12, 8);

  group('RN-01 boleta regular', () {
    test('acepta boletas de ESCOM y de otras unidades', () {
      expect(Validadores.boleta('2023630001', hoy: hoy), isNull);
      expect(Validadores.boleta('2019120345', hoy: hoy), isNull);
      expect(Validadores.esBoletaEscom('2023630001'), isTrue);
      expect(Validadores.esBoletaEscom('2019120345'), isFalse);
    });

    test('rechaza longitud, años fuera de rango y clave 00', () {
      expect(Validadores.boleta('202363000', hoy: hoy), isNotNull);
      expect(Validadores.boleta('1992630001', hoy: hoy), isNotNull);
      expect(Validadores.boleta('2028630001', hoy: hoy), isNotNull); // > ciclo siguiente
      expect(Validadores.boleta('2027630001', hoy: hoy), isNull); // ciclo siguiente
      expect(Validadores.boleta('2023000001', hoy: hoy), isNotNull);
      expect(Validadores.boleta('', hoy: hoy), isNotNull);
    });
  });

  test('RN-02 boleta de movilidad', () {
    expect(Validadores.boleta('DAE63A0042'), isNull);
    expect(Validadores.boleta('dae63a0042'), isNull);
    expect(Validadores.boleta('DAE64A0042'), isNotNull);
    expect(Validadores.boleta('DAE63A004'), isNotNull);
    expect(Validadores.esBoletaMovilidad('DAE63A0042'), isTrue);
  });

  test('RN-03 número de empleado de 5 a 10 dígitos', () {
    expect(Validadores.numeroEmpleado('10001'), isNull);
    expect(Validadores.numeroEmpleado('1234567890'), isNull);
    expect(Validadores.numeroEmpleado('1234'), isNotNull);
    expect(Validadores.numeroEmpleado('12345678901'), isNotNull);
    expect(Validadores.numeroEmpleado('12a45'), isNotNull);
  });

  test('RN-04 correo personal e institucional', () {
    expect(Validadores.correo('ana@gmail.com'), isNull);
    expect(Validadores.correo('ana@'), isNotNull);
    expect(Validadores.correo('', requerido: false), isNull);
    expect(Validadores.correoInstitucional('agarcia@alumno.ipn.mx', esAlumno: true), isNull);
    expect(Validadores.correoInstitucional('agarcia@ipn.mx', esAlumno: true), isNotNull);
    expect(Validadores.correoInstitucional('jramirez@ipn.mx', esAlumno: false), isNull);
    expect(Validadores.correoInstitucional('', esAlumno: true), isNull);
  });

  test('RN-05 grupos', () {
    for (final g in ['1CM1', '3AV2', '9BM12', '4bv1']) {
      expect(Validadores.grupo(g), isNull, reason: g);
    }
    for (final g in ['0CM1', '1DM1', '1CX1', '1CM', '1CM123', 'CM11']) {
      expect(Validadores.grupo(g), isNotNull, reason: g);
    }
  });

  test('identificador de inicio de sesión', () {
    expect(Validadores.identificador('2023630001'), isNull);
    expect(Validadores.identificador('10001'), isNull);
    expect(Validadores.identificador('DAE63A0042'), isNull);
    expect(Validadores.identificador('ana@gmail.com'), isNull);
    expect(Validadores.identificador('abc'), isNotNull);
  });

  test('contraseña y salón', () {
    expect(Validadores.password('escomeet123'), isNull);
    expect(Validadores.password('corta1'), isNotNull);
    expect(Validadores.password('sinnumeros'), isNotNull);
    expect(Validadores.salon('1203'), isNull);
    expect(Validadores.salon('Lab 2'), isNull);
    expect(Validadores.salon('1230'), isNotNull);
  });

  test('ubicación en ESCOM', () {
    final u = UbicacionEscom.desde('1001')!;
    expect(u.edificioId, 'E1');
    expect(u.nombrePiso, 'Planta baja');
    expect(UbicacionEscom.desde('Lab 3')!.edificioId, 'LAB');
    expect(UbicacionEscom.desde('Edificio de Gobierno, 1er piso')!.edificioId, 'GOB');
    expect(UbicacionEscom.desde('Videollamada'), isNull);
    expect(descripcionSalon('2110'), 'Edificio 2 · 1er piso · Salón 10');
    // Ejemplos del equipo: 1.er dígito edificio, 2.º piso/nivel, resto salón.
    expect(descripcionSalon('3114'), 'Edificio 3 · 1er piso · Salón 14');
    expect(descripcionSalon('2010'), 'Edificio 2 · Planta baja · Salón 10');
    expect(descripcionSalon('1205'), 'Edificio 1 · 2.º piso · Salón 05');
    final u3114 = UbicacionEscom.desde('3114')!;
    expect((u3114.edificioId, u3114.piso, u3114.salon), ('E3', 1, '14'));
  });
}
