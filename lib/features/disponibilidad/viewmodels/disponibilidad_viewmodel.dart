import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/horario_academico.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/fechas.dart';
import '../../../data/providers.dart';
import '../../../domain/models/academico.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';

/// Franjas del profesor actual, ordenadas por día y hora.
final misFranjasProvider = FutureProvider<List<Franja>>((ref) async {
  final cat = await ref.watch(catalogoProvider.future);
  return cat.franjasDe(ref.watch(usuarioActualProvider).id);
});

final disponibilidadViewModelProvider = Provider<DisponibilidadViewModel>(DisponibilidadViewModel.new);

/// Franjas de disponibilidad sin duplicados ni traslapes (RF-16) y
/// anticipación mínima (RN-08).
class DisponibilidadViewModel {
  final Ref ref;
  DisponibilidadViewModel(this.ref);

  Future<void> guardar({
    String? id,
    required int dia,
    required String inicio,
    required String fin,
    String? lugar,
  }) async {
    final yo = ref.read(usuarioActualProvider);
    final cat = await ref.read(catalogoProvider.future);
    final i = Fechas.minutos(inicio);
    final f = Fechas.minutos(fin);
    if (f - i < HorarioAcademico.duracionCitaMinutos) {
      throw const AppException('La franja debe durar al menos 30 minutos.');
    }
    if (i < HorarioAcademico.inicioJornada || f > 22 * 60) {
      throw const AppException('Las franjas deben estar entre 07:00 y 22:00.');
    }
    for (final otra in cat.franjasDe(yo.id)) {
      if (otra.id == id || otra.diaSemana != dia) continue;
      if (Fechas.traslapan(i, f, Fechas.minutos(otra.horaInicio), Fechas.minutos(otra.horaFin))) {
        throw AppException('Se traslapa con tu franja de ${otra.horaInicio} a ${otra.horaFin}.');
      }
    }
    for (final c in cat.clasesDe(yo).where((c) => c.clase.diaSemana == dia)) {
      if (Fechas.traslapan(i, f, Fechas.minutos(c.clase.horaInicio), Fechas.minutos(c.clase.horaFin))) {
        throw AppException('Choca con tu clase de ${c.materia.nombre}.');
      }
    }
    await ref.read(franjaRepoProvider).guardar(Franja(
          id: id ?? 'F${DateTime.now().microsecondsSinceEpoch}',
          profesorId: yo.id,
          diaSemana: dia,
          horaInicio: inicio,
          horaFin: fin,
          lugar: (lugar?.trim().isEmpty ?? true) ? yo.cubiculo : lugar!.trim(),
        ));
    ref.read(versionDatosProvider.notifier).incrementar();
  }

  Future<void> eliminar(Franja f) async {
    await ref.read(franjaRepoProvider).eliminar(f.id);
    ref.read(versionDatosProvider.notifier).incrementar();
  }

  Future<void> actualizarAnticipacion(int horas) async {
    if (horas < 0 || horas > 168) {
      throw const AppException('La anticipación debe estar entre 0 y 168 horas.');
    }
    final yo = ref.read(usuarioActualProvider);
    await ref.read(sesionProvider.notifier).actualizarPerfil(yo.copyWith(anticipacionHoras: horas));
  }
}
