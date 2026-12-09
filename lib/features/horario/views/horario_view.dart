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
import '../viewmodels/horario_viewmodel.dart';
import '../widgets/horario_semanal.dart';
import 'clase_form_view.dart';

/// Horario semanal del usuario con CRUD de clases (RF-07, RF-27).
class HorarioView extends ConsumerWidget {
  const HorarioView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final yo = ref.watch(usuarioActualProvider);
    final clases = ref.watch(misClasesProvider);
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
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ClaseFormView())),
        icon: const Icon(Icons.add),
        label: const Text('Agregar clase'),
      ),
      body: AsyncVista(
        valor: clases,
        datos: (lista) => HorarioSemanal(
          clases: lista,
          mostrarProfesor: yo.esAlumno,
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
      ),
    );
  }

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
