import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/comunes.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../data/providers.dart';
import '../../../domain/models/catalogo.dart';
import '../../../domain/models/trabajo_terminal.dart';
import '../../../domain/models/usuario.dart';
import '../../../domain/rules/reglas_tt.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';
import '../../citas/viewmodels/citas_viewmodel.dart';
import '../../citas/views/solicitar_cita_view.dart';
import '../viewmodels/tt_viewmodel.dart';
import '../widgets/tt_widgets.dart';
import 'tt_form_view.dart';

/// Detalle de un Trabajo Terminal: integración (RN-06), responsable que
/// agenda las citas del equipo (RF-19) y avance de cuotas del semestre
/// (RN-07). La CATT y los profesores participantes pueden editarlo o
/// eliminarlo (RF-14).
class TTDetalleView extends ConsumerWidget {
  final String ttId;
  const TTDetalleView({super.key, required this.ttId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogo = ref.watch(catalogoProvider);
    final yo = ref.watch(usuarioActualProvider);
    final tt = catalogo.value?.tt(ttId);
    final puedeEditar =
        tt != null && (yo.rol == Rol.catt || (yo.atiendeCitas && tt.profesores.contains(yo.id)));

    return Scaffold(
      appBar: AppBar(
        title: Text(tt == null ? 'Trabajo Terminal' : 'TT ${tt.folio}'),
        actions: [
          if (puedeEditar) ...[
            IconButton(
              tooltip: 'Editar TT',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => TTFormView(tt: tt)),
              ),
            ),
            // Solo la CATT elimina TT (misma regla que la política RLS).
            if (yo.rol == Rol.catt)
              IconButton(
                tooltip: 'Eliminar TT',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _eliminar(context, ref, tt),
              ),
          ],
        ],
      ),
      body: AsyncVista<Catalogo>(
        valor: catalogo,
        reintentar: () => ref.invalidate(catalogoProvider),
        datos: (cat) {
          if (tt == null) {
            return VistaVacia(
              icono: Icons.search_off,
              titulo: 'Este TT ya no está disponible',
              mensaje: 'Pudo haber sido eliminado o ya no participas en él.',
              accion: OutlinedButton.icon(
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Volver'),
              ),
            );
          }
          return _Contenido(tt: tt, catalogo: cat, yo: yo);
        },
      ),
    );
  }

  Future<void> _eliminar(BuildContext context, WidgetRef ref, TrabajoTerminal tt) async {
    final confirmado = await Avisos.confirmar(
      context,
      titulo: '¿Eliminar el TT ${tt.folio}?',
      mensaje: 'Se quitará "${tt.titulo}" para todos sus integrantes y profesores. '
          'Las citas ya registradas no se borran. Esta acción no se puede deshacer.',
      confirmar: 'Eliminar',
    );
    if (!confirmado || !context.mounted) return;
    final ok = await Avisos.ejecutar(
      context,
      () => ref.read(ttViewModelProvider).eliminar(tt),
      exito: 'TT ${tt.folio} eliminado',
    );
    if (ok && context.mounted) Navigator.maybePop(context);
  }
}

class _Contenido extends StatelessWidget {
  final TrabajoTerminal tt;
  final Catalogo catalogo;
  final Usuario yo;

  const _Contenido({required this.tt, required this.catalogo, required this.yo});

  @override
  Widget build(BuildContext context) {
    final faltantes = ReglasTT.faltantes(tt);
    final responsable = catalogo.usuario(tt.responsable);
    final soyResponsable = tt.responsable == yo.id;

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        // ------------------------------------------------------- encabezado
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              EtapaTTChip(tt.etapa),
              Text(
                'Folio ${tt.folio} · Periodo ${tt.periodo}',
                style: context.textos.labelLarge?.copyWith(color: context.colors.onSurfaceVariant),
              ),
            ]),
            const SizedBox(height: 12),
            Semantics(
              header: true,
              child: Text(tt.titulo, style: context.textos.headlineSmall),
            ),
            if (faltantes.isNotEmpty) ...[
              const SizedBox(height: 16),
              AvisoFaltantesTT(faltantes),
            ],
          ]),
        ),

        // ------------------------------------------------------ integrantes
        TituloSeccion('Integrantes (${tt.alumnoIds.length})'),
        for (final id in tt.alumnoIds) _tileAlumno(context, id),

        // ------------------------------------------------------- profesores
        const TituloSeccion('Profesores'),
        for (final id in tt.directorIds) _tileProfesor(context, id, RolTT.director),
        for (final id in tt.sinodalIds) _tileProfesor(context, id, RolTT.sinodal),
        for (var i = tt.sinodalIds.length; i < 3; i++) _tilePendiente(context, RolTT.sinodal),
        if (tt.seguimientoId != null)
          _tileProfesor(context, tt.seguimientoId!, RolTT.seguimiento)
        else
          _tilePendiente(context, RolTT.seguimiento),

        // ------------------------------------------------------ responsable
        const TituloSeccion('Responsable del equipo'),
        ListTile(
          leading: responsable == null
              ? const CircleAvatar(child: Icon(Icons.person_outline))
              : AvatarUsuario(usuario: responsable),
          title: Text(responsable?.nombre ?? catalogo.nombreDe(tt.responsable)),
          subtitle: const Text('Agenda las citas del equipo con sus profesores'),
          trailing: soyResponsable
              ? Chip(
                  avatar: Icon(Icons.how_to_reg, size: 18, color: context.colors.primary),
                  label: const Text('Tú'),
                )
              : null,
        ),
        if (soyResponsable)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: FilledButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => SolicitarCitaView(ttId: tt.id)),
              ),
              icon: const Icon(Icons.event_available),
              label: const Text('Agendar cita del equipo'),
            ),
          ),

        // ----------------------------------------------------------- cuotas
        const TituloSeccion('Cuotas del semestre'),
        _Cuotas(tt: tt, catalogo: catalogo),
      ],
    );
  }

  Widget _tileAlumno(BuildContext context, String id) {
    final u = catalogo.usuario(id);
    final esResponsable = tt.responsable == id;
    return ListTile(
      leading: u == null ? const CircleAvatar(child: Icon(Icons.person_outline)) : AvatarUsuario(usuario: u),
      title: Text(u?.nombre ?? 'Alumno no registrado'),
      subtitle: Text(u == null ? id : 'Boleta ${u.identificador}'),
      trailing: esResponsable
          ? Tooltip(
              message: 'Responsable del equipo',
              child: Semantics(
                label: 'Responsable del equipo',
                excludeSemantics: true,
                child: Icon(Icons.star, color: context.colors.primary),
              ),
            )
          : null,
    );
  }

  Widget _tileProfesor(BuildContext context, String id, RolTT rol) {
    final u = catalogo.usuario(id);
    final externo = u?.rol == Rol.directorExterno;
    final detalle = [
      rol.etiqueta,
      if (externo) 'Externo',
      if (!externo && u != null && u.identificador.isNotEmpty) 'No. empleado ${u.identificador}',
    ].join(' · ');
    return ListTile(
      leading: u == null ? const CircleAvatar(child: Icon(Icons.person_outline)) : AvatarUsuario(usuario: u),
      title: Text(u?.nombreMostrar ?? 'Profesor no registrado'),
      subtitle: Text(detalle),
      trailing: id == yo.id
          ? Chip(
              avatar: Icon(Icons.person, size: 18, color: context.colors.primary),
              label: const Text('Tú'),
            )
          : null,
    );
  }

  Widget _tilePendiente(BuildContext context, RolTT rol) {
    final color = context.palette.advertencia;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: .12),
        child: Icon(Icons.person_add_alt, color: color),
      ),
      title: const Text('Por asignar'),
      subtitle: Text(rol.etiqueta),
    );
  }
}

/// Avance de citas por sinodal y profesor de seguimiento (RN-07).
class _Cuotas extends ConsumerWidget {
  final TrabajoTerminal tt;
  final Catalogo catalogo;

  const _Cuotas({required this.tt, required this.catalogo});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final citasAsync = ref.watch(citasProvider);
    final citas = citasAsync.value;
    if (citas == null) {
      if (citasAsync.hasError) {
        return const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text('No se pudo calcular el avance de citas por ahora.'),
        );
      }
      return const Padding(
        padding: EdgeInsets.all(16),
        child: LinearProgressIndicator(semanticsLabel: 'Cargando avance de citas'),
      );
    }
    final cuotas = ReglasTT.cuotas(tt, citas);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Text(
          'Mínimo ${ReglasTT.minimoSinodal} cita finalizada con cada sinodal y '
          '${ReglasTT.minimoSeguimiento} a ${ReglasTT.maximoSeguimiento} con el profesor '
          'de seguimiento. Los directores no tienen límite.',
          style: context.textos.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
        ),
      ),
      if (cuotas.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text('Se mostrarán cuando se asignen sinodales y profesor de seguimiento.'),
        )
      else
        for (final c in cuotas) _CuotaTile(cuota: c, nombre: catalogo.nombreDe(c.profesorId)),
    ]);
  }
}

class _CuotaTile extends StatelessWidget {
  final CuotaTT cuota;
  final String nombre;

  const _CuotaTile({required this.cuota, required this.nombre});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (icono, color, estado) = cuota.cumplida
        ? (Icons.check_circle, p.exito, 'Cumplida')
        : cuota.enLimite
            ? (Icons.block, p.advertencia, 'Máximo alcanzado')
            : (Icons.hourglass_top, p.pendiente, 'Pendiente');
    final progreso = cuota.minimo == 0 ? 1.0 : (cuota.finalizadas / cuota.minimo).clamp(0.0, 1.0);
    return Semantics(
      container: true,
      label: '$nombre, ${cuota.rol.etiqueta}. $estado. ${cuota.descripcion}',
      excludeSemantics: true,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(nombre, style: context.textos.titleSmall),
                  Text(
                    cuota.rol.etiqueta,
                    style: context.textos.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                ]),
              ),
              Icon(icono, color: color, size: 20),
              const SizedBox(width: 4),
              Text(
                estado,
                style: context.textos.labelLarge?.copyWith(color: color, fontWeight: FontWeight.w600),
              ),
            ]),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progreso,
                minHeight: 8,
                color: color,
                backgroundColor: context.colors.surfaceContainerHighest,
              ),
            ),
            const SizedBox(height: 6),
            Text(cuota.descripcion, style: context.textos.bodyMedium),
          ]),
        ),
      ),
    );
  }
}
