import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/models/social.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';

/// Bandeja interna de notificaciones del usuario actual.
final notificacionesProvider =
    AsyncNotifierProvider<NotificacionesViewModel, List<Notificacion>>(NotificacionesViewModel.new);

final noLeidasProvider = Provider<int>(
  (ref) => ref.watch(notificacionesProvider).value?.where((n) => !n.leida).length ?? 0,
);

class NotificacionesViewModel extends AsyncNotifier<List<Notificacion>> {
  @override
  Future<List<Notificacion>> build() async {
    ref.watch(versionDatosProvider);
    final yo = ref.watch(sesionProvider).value;
    if (yo == null) return [];
    return (await ref.read(notificacionRepoProvider).todos())
        .where((n) => n.usuarioId == yo.id)
        .toList()
      ..sort((a, b) => b.creadaEn.compareTo(a.creadaEn));
  }

  Future<void> marcarLeida(Notificacion n) async {
    if (n.leida) return;
    await ref.read(notificacionRepoProvider).guardar(n.marcarLeida());
    ref.read(versionDatosProvider.notifier).incrementar();
  }

  Future<void> marcarTodas() async {
    final pendientes = (state.value ?? []).where((n) => !n.leida).map((n) => n.marcarLeida()).toList();
    if (pendientes.isEmpty) return;
    await ref.read(notificacionRepoProvider).guardarVarios(pendientes);
    ref.read(versionDatosProvider.notifier).incrementar();
  }
}
