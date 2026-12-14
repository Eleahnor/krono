import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../data/providers.dart';
import '../../../domain/models/catalogo.dart';
import '../../../domain/models/social.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';

final comunidadViewModelProvider = Provider<ComunidadViewModel>(ComunidadViewModel.new);

/// Red de compañeros (RF-26) y equipos de clase.
class ComunidadViewModel {
  final Ref ref;
  ComunidadViewModel(this.ref);

  void _refrescar() => ref.read(versionDatosProvider.notifier).incrementar();

  /// Envía solicitud de amistad por código o QR personal.
  Future<void> invitar(String codigo) async {
    final yo = ref.read(usuarioActualProvider);
    final cat = await ref.read(catalogoProvider.future);
    final limpio = codigo.trim().toUpperCase().replaceFirst('ESCOMEET:AMIGO:', '');
    final otro = cat.usuarioPorCodigo(limpio);
    if (otro == null) throw const AppException('Código no válido.');
    if (otro.id == yo.id) throw const AppException('No puedes agregarte a ti mismo.');
    final existe = cat.amistades.any((a) => a.involucra(yo.id) && a.involucra(otro.id));
    if (existe) throw const AppException('Ya existe una solicitud o amistad con esa persona.');
    await ref.read(amistadRepoProvider).guardar(Amistad(
          id: 'AM${DateTime.now().microsecondsSinceEpoch}',
          deId: yo.id,
          paraId: otro.id,
        ));
    await ref.read(notificacionRepoProvider).guardar(Notificacion(
          id: 'N${DateTime.now().microsecondsSinceEpoch}',
          usuarioId: otro.id,
          titulo: 'Solicitud de amistad',
          mensaje: '${yo.nombreMostrar} quiere compartir horarios contigo.',
          creadaEn: DateTime.now(),
        ));
    _refrescar();
  }

  Future<void> responder(Amistad a, {required bool aceptar}) async {
    await ref.read(amistadRepoProvider).guardar(
          a.conEstado(aceptar ? EstadoAmistad.aceptada : EstadoAmistad.rechazada),
        );
    _refrescar();
  }

  Future<void> eliminarAmistad(Amistad a) async {
    await ref.read(amistadRepoProvider).eliminar(a.id);
    _refrescar();
  }

  /// Crea un equipo de clase: todos deben compartir un grupo de la materia.
  Future<void> crearEquipo({
    required String nombre,
    required String materiaId,
    required List<String> integranteIds,
  }) async {
    final yo = ref.read(usuarioActualProvider);
    final cat = await ref.read(catalogoProvider.future);
    final miembros = {yo.id, ...integranteIds}.toList();
    if (nombre.trim().isEmpty) throw const AppException('Escribe un nombre para el equipo.');
    if (miembros.length < 2) throw const AppException('Agrega al menos a otro alumno.');
    if (cat.gruposCompartidos(miembros, materiaId).isEmpty) {
      throw const AppException('Todos deben cursar la materia en el mismo grupo.');
    }
    await ref.read(equipoRepoProvider).guardar(Equipo(
          id: 'EQ${DateTime.now().microsecondsSinceEpoch}',
          nombre: nombre.trim(),
          materiaId: materiaId,
          liderId: yo.id,
          integranteIds: miembros,
        ));
    _refrescar();
  }

  Future<void> eliminarEquipo(Equipo e) async {
    final yo = ref.read(usuarioActualProvider);
    if (e.liderId != yo.id) throw const AppException('Solo el líder puede eliminar el equipo.');
    await ref.read(equipoRepoProvider).eliminar(e.id);
    _refrescar();
  }

  static String contenidoQr(String usuarioId) => 'escomeet:amigo:${Catalogo.codigoDe(usuarioId)}';
}
