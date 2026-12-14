import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/horario_academico.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/campus.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../domain/models/catalogo.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';
import '../../croquis/views/croquis_view.dart';
import '../../disponibilidad/views/disponibilidad_view.dart';
import '../../listas/views/listas_view.dart';
import '../viewmodels/horario_viewmodel.dart';
import '../widgets/horario_semanal.dart';
import 'clase_form_view.dart';
import 'horario_qr_view.dart';

/// Horario semanal del usuario con CRUD de clases (RF-07, RF-27), QR para
/// compartirlo (RF-08) y listas de grupo del profesor (RF-09).
class HorarioView extends ConsumerWidget {
  const HorarioView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final yo = ref.watch(usuarioActualProvider);
    final clases = ref.watch(misClasesProvider);
    final sugeridos = yo.esAlumno ? ref.watch(gruposSugeridosProvider).value ?? const [] : const <ClaseSugerida>[];
    void abrir(Widget vista) => Navigator.push(context, MaterialPageRoute(builder: (_) => vista));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Horario'),
        actions: [
          if (yo.atiendeCitas)
            IconButton(
              tooltip: 'Disponibilidad para citas',
              icon: const Icon(Icons.access_time),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DisponibilidadView()),
              ),
            ),
          const SelectorVistaHorario(),
          PopupMenuButton<void>(
            tooltip: 'Más opciones',
            itemBuilder: (_) => [
              PopupMenuItem(
                onTap: () => abrir(const CompartirHorarioView()),
                child: const ListTile(leading: Icon(Icons.qr_code_2), title: Text('Compartir por QR')),
              ),
              if (yo.esAlumno)
                PopupMenuItem(
                  onTap: () => importarHorarioDesdeQr(context),
                  child: const ListTile(leading: Icon(Icons.qr_code_scanner), title: Text('Importar de un QR')),
                ),
              if (yo.atiendeCitas)
                PopupMenuItem(
                  onTap: () => abrir(const ListasView()),
                  child: const ListTile(leading: Icon(Icons.groups_outlined), title: Text('Listas de grupo')),
                ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null, // varias pestañas del shell tienen FAB a la vez
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ClaseFormView())),
        icon: const Icon(Icons.add),
        label: const Text('Agregar clase'),
      ),
      body: Column(children: [
        for (final s in sugeridos) _SugerenciaLista(sugerencia: s),
        Expanded(child: _horario(context, ref, clases, yo.esAlumno)),
      ]),
    );
  }

  Widget _horario(BuildContext context, WidgetRef ref, AsyncValue<List<ClaseVista>> clases, bool esAlumno) =>
      AsyncVista(
        valor: clases,
        datos: (lista) => HorarioSemanal(
          clases: lista,
          mostrarProfesor: esAlumno,
          onTap: (c) => _detalle(context, ref, c),
          vacio: VistaVacia(
            icono: Icons.event_note_outlined,
            titulo: 'Tu horario está vacío',
            mensaje: 'Captura tus materias: grupo, día, horario y salón.',
            accion: FilledButton.icon(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ClaseFormView())),
              icon: const Icon(Icons.add),
              label: const Text('Agregar clase'),
            ),
          ),
        ),
      );

  void _detalle(BuildContext context, WidgetRef ref, ClaseVista c) {
    final yo = ref.read(usuarioActualProvider);
    final vm = ref.read(horarioViewModelProvider);
    final puedeEditar = vm.puedeEditar(c, yo);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text(c.materia.nombre, style: ctx.textos.titleLarge),
            subtitle: Text('Grupo ${c.grupo.clave} · ${c.grupo.periodo}'
                '${c.grupo.carrera == null ? '' : ' · ${c.grupo.carrera!.name.toUpperCase()}'}'),
          ),
          ListTile(
            leading: const Icon(Icons.schedule),
            title: Text('${HorarioAcademico.nombreDia(c.clase.diaSemana)} ${c.clase.horaInicio} – ${c.clase.horaFin}'),
          ),
          ListTile(
            leading: Icon(c.clase.esLaboratorio ? Icons.science_outlined : Icons.meeting_room_outlined),
            title: Text(descripcionSalon(c.clase.salon)),
            subtitle: Text(c.clase.esLaboratorio ? 'Laboratorio' : 'Salón'),
            trailing: UbicacionEscom.desde(c.clase.salon) == null
                ? null
                : IconButton(
                    tooltip: 'Ver en el croquis',
                    icon: const Icon(Icons.map_outlined),
                    onPressed: () => Navigator.push(
                      ctx,
                      MaterialPageRoute(builder: (_) => CroquisView(ubicacion: c.clase.salon, titulo: c.materia.nombre)),
                    ),
                  ),
          ),
          if (c.profesor != null)
            ListTile(leading: const Icon(Icons.person_outline), title: Text(c.profesor!.nombreMostrar)),
          if (c.grupo.profesorId == yo.id)
            ListTile(
              leading: const Icon(Icons.list_alt_outlined),
              title: const Text('Lista del grupo'),
              subtitle: const Text('Importar del SAES o capturar alumnos'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ListaGrupoView(grupo: c.grupo, materia: c.materia)),
                );
              },
            ),
          OverflowBar(alignment: MainAxisAlignment.end, spacing: 8, children: [
            if (puedeEditar)
              TextButton.icon(
                icon: const Icon(Icons.edit),
                label: const Text('Editar'),
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(context, MaterialPageRoute(builder: (_) => ClaseFormView(editar: c)));
                },
              ),
            TextButton.icon(
              icon: const Icon(Icons.delete_outline),
              style: TextButton.styleFrom(foregroundColor: ctx.colors.error),
              label: Text(yo.esAlumno ? 'Quitar de mi horario' : 'Eliminar sesión'),
              onPressed: () async {
                final ok = await Avisos.confirmar(
                  ctx,
                  titulo: '¿Quitar ${c.materia.nombre}?',
                  mensaje: yo.esAlumno
                      ? 'Dejarás de ver este grupo en tu horario.'
                      : 'Se eliminará esta sesión del grupo ${c.grupo.clave}.',
                  confirmar: 'Quitar',
                );
                if (!ok || !ctx.mounted) return;
                Navigator.pop(ctx);
                await Avisos.ejecutar(context, () => vm.eliminar(c), exito: 'Clase eliminada');
              },
            ),
          ]),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }
}

/// Aviso para el alumno que aparece en la lista de un grupo que aún no tiene
/// en su horario (RF-09).
class _SugerenciaLista extends ConsumerWidget {
  final ClaseSugerida sugerencia;
  const _SugerenciaLista({required this.sugerencia});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = sugerencia.grupo;
    final materia = sugerencia.materia?.nombre ?? 'una materia';
    final profesor = sugerencia.profesor?.nombreMostrar;
    return Card(
      color: context.colors.secondaryContainer,
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.playlist_add_check, color: context.colors.onSecondaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Apareces en la lista de $materia (${g.clave})'
                '${profesor == null ? '' : ' de $profesor'}. ¿Lo agregas a tu horario?',
                style: context.textos.bodyMedium?.copyWith(color: context.colors.onSecondaryContainer),
              ),
            ),
          ]),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: () => Avisos.ejecutar(
                context,
                () => ref.read(horarioViewModelProvider).inscribirse(g),
                exito: '$materia agregada a tu horario',
              ),
              child: const Text('Agregar'),
            ),
          ),
        ]),
      ),
    );
  }
}
