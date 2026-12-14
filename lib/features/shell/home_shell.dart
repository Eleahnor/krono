import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/usuario.dart';
import '../auth/viewmodels/sesion_viewmodel.dart';
import '../citas/views/citas_view.dart';
import '../croquis/views/croquis_view.dart';
import '../horario/views/horario_view.dart';
import '../inicio/inicio_view.dart';
import '../moderacion/views/moderacion_view.dart';
import '../perfil/views/perfil_view.dart';
import '../profesores/views/buscador_profesores_view.dart';
import '../tt/views/tt_list_view.dart';

/// Pestaña activa del shell (permite saltar a Citas desde Inicio).
final pestanaProvider = NotifierProvider<PestanaNotifier, int>(PestanaNotifier.new);

class PestanaNotifier extends Notifier<int> {
  @override
  int build() {
    ref.watch(sesionProvider); // al cambiar de usuario vuelve a Inicio
    return 0;
  }

  void ir(int indice) => state = indice;
}

/// Índices de las pestañas para alumnos y profesores.
class Pestanas {
  const Pestanas._();
  static const inicio = 0;
  static const citas = 1;
  static const horario = 2;
  static const perfil = 3;
}

typedef _Destino = ({String etiqueta, IconData icono, IconData iconoActivo, Widget vista});

/// Navegación principal con barra inferior (RF-29) y vistas por rol (RF-06).
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key});

  static List<_Destino> _destinos(Rol rol) => switch (rol) {
        Rol.alumno || Rol.profesor || Rol.directorExterno => const [
            (etiqueta: 'Inicio', icono: Icons.home_outlined, iconoActivo: Icons.home, vista: InicioView()),
            (etiqueta: 'Citas', icono: Icons.event_note_outlined, iconoActivo: Icons.event_note, vista: CitasView()),
            (etiqueta: 'Horario', icono: Icons.calendar_view_week_outlined, iconoActivo: Icons.calendar_view_week, vista: HorarioView()),
            (etiqueta: 'Perfil', icono: Icons.person_outline, iconoActivo: Icons.person, vista: PerfilView()),
          ],
        Rol.catt => const [
            (etiqueta: 'Trabajos TT', icono: Icons.workspaces_outline, iconoActivo: Icons.workspaces, vista: TTListView()),
            (etiqueta: 'Profesores', icono: Icons.person_search_outlined, iconoActivo: Icons.person_search, vista: BuscadorProfesoresView()),
            (etiqueta: 'Perfil', icono: Icons.person_outline, iconoActivo: Icons.person, vista: PerfilView()),
          ],
        Rol.moderador => const [
            (etiqueta: 'Salones', icono: Icons.meeting_room_outlined, iconoActivo: Icons.meeting_room, vista: ModeracionView()),
            (etiqueta: 'Croquis', icono: Icons.map_outlined, iconoActivo: Icons.map, vista: CroquisView()),
            (etiqueta: 'Perfil', icono: Icons.person_outline, iconoActivo: Icons.person, vista: PerfilView()),
          ],
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final yo = ref.watch(usuarioActualProvider);
    final destinos = _destinos(yo.rol);
    final indice = ref.watch(pestanaProvider).clamp(0, destinos.length - 1);
    return PopScope(
      // Gesto "atrás" de Android: primero regresa a Inicio, luego sale.
      canPop: indice == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ref.read(pestanaProvider.notifier).ir(0);
      },
      child: Scaffold(
        body: IndexedStack(index: indice, children: [for (final d in destinos) d.vista]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: indice,
          onDestinationSelected: ref.read(pestanaProvider.notifier).ir,
          destinations: [
            for (final d in destinos)
              NavigationDestination(icon: Icon(d.icono), selectedIcon: Icon(d.iconoActivo), label: d.etiqueta),
          ],
        ),
      ),
    );
  }
}
