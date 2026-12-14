import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:escomeet/core/errors/app_exception.dart';
import 'package:escomeet/data/providers.dart';
import 'package:escomeet/domain/models/cita.dart';
import 'package:escomeet/features/auth/viewmodels/sesion_viewmodel.dart';
import 'package:escomeet/features/citas/viewmodels/citas_viewmodel.dart';
import 'package:escomeet/features/notificaciones/viewmodels/notificaciones_viewmodel.dart';

import 'helpers.dart';

/// Flujo completo MVVM con repositorios reales sobre la caché en memoria.
void main() {
  // Martes 8 de diciembre de 2026, 09:00.
  final ahora = DateTime(2026, 12, 8, 9);
  late ProviderContainer c;

  setUp(() async {
    c = ProviderContainer.test(overrides: await overridesDePrueba(ahora: ahora), retry: (_, _) => null);
    await c.read(sesionProvider.future);
  });

  Future<void> entrarComo(String identificador) async {
    if (c.read(sesionProvider).value != null) await c.read(sesionProvider.notifier).cerrarSesion();
    await c.read(sesionProvider.notifier).iniciarSesion(identificador, 'escomeet123');
  }

  Future<List<Cita>> citas() => c.read(citasProvider.future);

  test('credenciales incorrectas no inician sesión', () async {
    expect(
      () => c.read(sesionProvider.notifier).iniciarSesion('2023630001', 'otra'),
      throwsA(isA<AppException>()),
    );
    expect(c.read(sesionProvider).value, isNull);
  });

  test('solicitar, evitar doble reserva, aceptar y notificar', () async {
    await entrarComo('2023630001'); // Ana (A1)
    final cat = await c.read(catalogoProvider.future);
    final profesor = cat.usuario('P1')!;
    final huecos = await c.read(citasProvider.notifier).huecos(profesor);
    expect(huecos, isNotEmpty);
    for (final h in huecos) {
      expect([1, 3], contains(h.weekday)); // franjas de lunes y miércoles
      expect(h.isAfter(ahora.add(const Duration(hours: 24))), isTrue);
    }

    final r = await c.read(citasProvider.notifier).solicitar(SolicitudCita(
          profesor: profesor,
          fecha: huecos.first,
          proposito: PropositoCita.asesoriaPersonal,
          motivo: 'Dudas de límites',
          alumnoIds: const ['A1'],
          grupoId: 'G1',
        ));
    expect(r.creadas, 1);
    final nueva = (await citas()).firstWhere((x) => x.motivo == 'Dudas de límites');
    expect(nueva.estado, EstadoCita.pendiente);
    expect(nueva.contexto, ContextoCita.clase);

    // Sofía (A3) intenta la misma franja: el horario ya está ocupado (RNF-09).
    await entrarComo('2024630003');
    await expectLater(
      c.read(citasProvider.notifier).solicitar(SolicitudCita(
            profesor: profesor,
            fecha: huecos.first,
            proposito: PropositoCita.asesoriaPersonal,
            motivo: 'Otra solicitud',
            alumnoIds: const ['A3'],
          )),
      throwsA(isA<ConflictoException>()),
    );
    expect((await c.read(citasProvider.notifier).huecos(profesor)), isNot(contains(huecos.first)));

    // El profesor recibe la notificación y acepta.
    await entrarComo('10001');
    final notifs = await c.read(notificacionesProvider.future);
    expect(notifs.any((n) => n.citaId == nueva.id), isTrue);
    await c.read(citasProvider.notifier).aceptar(nueva, mensaje: 'Te espero');
    final aceptada = (await citas()).firstWhere((x) => x.id == nueva.id);
    expect(aceptada.estado, EstadoCita.aceptada);

    // Responder con una versión vieja falla (concurrencia optimista).
    final repo = c.read(citaRepositoryProvider);
    await expectLater(
      repo.actualizarSi(nueva.copyWith(estado: EstadoCita.rechazada), nueva),
      throwsA(isA<ConflictoException>()),
    );

    await entrarComo('2023630001');
    final paraAna = await c.read(notificacionesProvider.future);
    expect(paraAna.any((n) => n.citaId == nueva.id && n.titulo == 'Cita aceptada'), isTrue);
  });

  test('cierre mutuo con encuesta pasa la cita a Finalizada (RN-09)', () async {
    await entrarComo('10001');
    final c7 = (await citas()).firstWhere((x) => x.id == 'C7');
    await c.read(citasProvider.notifier).cerrar(c7, lugarRespetado: true, duracionAdecuada: true);
    expect((await citas()).firstWhere((x) => x.id == 'C7').estado, EstadoCita.aceptada);

    await entrarComo('2023630001');
    final pendiente = (await citas()).firstWhere((x) => x.id == 'C7');
    await c.read(citasProvider.notifier).cerrar(pendiente,
        lugarRespetado: false, duracionAdecuada: true, observaciones: 'Cambió de salón');
    final final_ = (await citas()).firstWhere((x) => x.id == 'C7');
    expect(final_.estado, EstadoCita.finalizada);
    expect(final_.cierres, hasLength(2));
  });

  test('reagenda propuesta por el profesor y aceptada por la alumna', () async {
    await entrarComo('2024630003'); // Sofía, cita C8 reagendada por P2
    final c8 = (await citas()).firstWhere((x) => x.id == 'C8');
    expect(c8.estado, EstadoCita.reagendada);
    await c.read(citasProvider.notifier).responderReagenda(c8, aceptar: true);
    final r = (await citas()).firstWhere((x) => x.id == 'C8');
    expect(r.estado, EstadoCita.aceptada);
    expect(r.fechaHora, c8.propuestaFecha);
  });

  test('el responsable del TT agenda para todo el equipo (RF-19)', () async {
    await entrarComo('2023630001');
    final cat = await c.read(catalogoProvider.future);
    final seguimiento = cat.usuario('P4')!;
    final huecos = await c.read(citasProvider.notifier).huecos(seguimiento, dias: 28);
    await c.read(citasProvider.notifier).solicitar(SolicitudCita(
          profesor: seguimiento,
          fecha: huecos.first,
          proposito: PropositoCita.revisionTT,
          motivo: 'Revisión del protocolo',
          alumnoIds: cat.tt('TT1')!.alumnoIds,
          ttId: 'TT1',
        ));
    final nueva = (await citas()).firstWhere((x) => x.motivo == 'Revisión del protocolo');
    expect(nueva.contexto, ContextoCita.equipoTT);
    expect(nueva.alumnoIds, containsAll(['A1', 'A2']));

    // Luis (A2) es integrante pero no responsable: no puede agendar por el TT.
    await entrarComo('2023630002');
    await expectLater(
      c.read(citasProvider.notifier).solicitar(SolicitudCita(
            profesor: seguimiento,
            fecha: huecos.last,
            proposito: PropositoCita.revisionTT,
            motivo: 'Otra revisión',
            alumnoIds: const ['A1', 'A2'],
            ttId: 'TT1',
          )),
      throwsA(isA<AppException>()),
    );
  });
}
