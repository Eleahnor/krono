import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/fechas.dart';
import '../../core/widgets/comunes.dart';
import '../../core/widgets/vistas_estado.dart';
import '../../data/providers.dart';
import '../../domain/models/catalogo.dart';
import '../../domain/models/cita.dart';
import '../../domain/models/usuario.dart';
import '../auth/viewmodels/sesion_viewmodel.dart';
import '../citas/viewmodels/citas_viewmodel.dart';
import '../citas/views/cita_detalle_view.dart';
import '../citas/views/solicitar_cita_view.dart';
import '../citas/widgets/cita_widgets.dart';
import '../comunidad/views/amigos_view.dart';
import '../comunidad/views/equipos_view.dart';
import '../croquis/views/croquis_view.dart';
import '../disponibilidad/views/disponibilidad_view.dart';
import '../horario/widgets/horario_semanal.dart';
import '../profesores/views/buscador_profesores_view.dart';
import '../shell/home_shell.dart';
import '../tt/views/tt_list_view.dart';

/// Pantalla de Inicio: resumen del día y accesos rápidos (RF-29, RNF-03).
class InicioView extends ConsumerWidget {
  const InicioView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final yo = ref.watch(usuarioActualProvider);
    final cat = ref.watch(catalogoProvider);
    final citas = ref.watch(citasProvider);
    return Scaffold(
      appBar: AppBar(
        title: Row(mainAxisSize: MainAxisSize.min, children: [
          Image.asset('assets/branding/escomeet_logo.png', width: 32, height: 32, excludeFromSemantics: true),
          const SizedBox(width: 10),
          const Text('ESCOMeet'),
        ]),
        actions: const [CampanaNotificaciones()],
      ),
      body: AsyncVista(
        valor: cat,
        reintentar: () => ref.invalidate(catalogoProvider),
        datos: (catalogo) => RefreshIndicator(
          onRefresh: () async {
            await ref.read(syncServiceProvider)?.sincronizar();
            ref.read(versionDatosProvider.notifier).incrementar();
          },
          child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
            _Encabezado(usuario: yo),
            _Pendientes(citas: citas.value ?? const [], yo: yo),
            _ProximaCita(citas: citas.value ?? const [], cat: catalogo, yo: yo),
            const TituloSeccion('Hoy'),
            ..._clasesDeHoy(context, catalogo, yo),
            const TituloSeccion('Accesos rápidos'),
            _Accesos(yo: yo),
          ]),
        ),
      ),
    );
  }

  List<Widget> _clasesDeHoy(BuildContext context, Catalogo cat, Usuario yo) {
    final hoy = cat.clasesDelDia(yo, DateTime.now().weekday);
    if (hoy.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            yo.atiendeCitas ? 'Hoy no impartes clases.' : 'No tienes clases hoy. ¡Disfruta!',
            style: context.textos.bodyMedium,
          ),
        ),
      ];
    }
    return [for (final c in hoy) ClaseTile(vista: c, mostrarProfesor: yo.esAlumno, resaltarActiva: true)];
  }
}

class _Encabezado extends StatelessWidget {
  final Usuario usuario;
  const _Encabezado({required this.usuario});

  String _saludo() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Buenos días';
    if (h < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final sobre = p.sobreEncabezado;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [p.encabezadoInicio, p.encabezadoFin]),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(children: [
        AvatarUsuario(usuario: usuario, radio: 28),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${_saludo()},', style: context.textos.bodyMedium?.copyWith(color: sobre)),
            Text(usuario.nombreMostrar,
                style: context.textos.titleLarge?.copyWith(color: sobre, fontWeight: FontWeight.bold)),
            Text(
              usuario.esAlumno
                  ? '${usuario.carrera?.codigo ?? ''}${usuario.semestre == null ? '' : ' · ${usuario.semestre}° semestre'}'
                  : usuario.rol.etiqueta,
              style: context.textos.bodySmall?.copyWith(color: sobre),
            ),
          ]),
        ),
        if (usuario.atiendeCitas) EstadoProfesorChip(usuario.estadoProfesor),
      ]),
    );
  }
}

/// Aviso de solicitudes y propuestas que requieren respuesta.
class _Pendientes extends ConsumerWidget {
  final List<Cita> citas;
  final Usuario yo;
  const _Pendientes({required this.citas, required this.yo});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ahora = DateTime.now();
    final n = citas.where((c) {
      if (c.estado == EstadoCita.pendiente && c.profesorId == yo.id) return true;
      if (c.estado == EstadoCita.reagendada && c.propuestaDeId != yo.id &&
          (c.profesorId == yo.id || c.solicitanteId == yo.id)) {
        return true;
      }
      if (c.estado == EstadoCita.rechazada && c.propuestaFecha != null && c.solicitanteId == yo.id) return true;
      return c.estado == EstadoCita.aceptada && c.fechaHora.isBefore(ahora) &&
          c.cierreDe(yo.id) == null && (c.profesorId == yo.id || c.solicitanteId == yo.id);
    }).length;
    if (n == 0) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      color: context.colors.tertiaryContainer,
      child: ListTile(
        leading: Icon(Icons.notifications_active, color: context.colors.onTertiaryContainer),
        title: Text('Tienes $n cita(s) que requieren tu respuesta',
            style: TextStyle(color: context.colors.onTertiaryContainer)),
        trailing: Icon(Icons.chevron_right, color: context.colors.onTertiaryContainer),
        onTap: () {
          ref.read(filtrosCitasProvider.notifier).actualizar((f) => f.copyWith(
                fecha: FiltroFecha.todas,
                estados: {EstadoCita.pendiente, EstadoCita.reagendada, EstadoCita.rechazada, EstadoCita.aceptada},
                orden: OrdenCitas.prioridad,
              ));
          ref.read(pestanaProvider.notifier).ir(Pestanas.citas);
        },
      ),
    );
  }
}

class _ProximaCita extends StatelessWidget {
  final List<Cita> citas;
  final Catalogo cat;
  final Usuario yo;
  const _ProximaCita({required this.citas, required this.cat, required this.yo});

  @override
  Widget build(BuildContext context) {
    final ahora = DateTime.now();
    final proxima = citas
        .where((c) => c.estado == EstadoCita.aceptada && c.fin.isAfter(ahora))
        .fold<Cita?>(null, (a, c) => a == null || c.fechaHora.isBefore(a.fechaHora) ? c : a);
    if (proxima == null) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TituloSeccion('Próxima cita · ${Fechas.relativa(proxima.fechaHora)}'),
      CitaTile(
        cita: proxima,
        catalogo: cat,
        usuarioId: yo.id,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => CitaDetalleView(citaId: proxima.id)),
        ),
      ),
    ]);
  }
}

class _Accesos extends ConsumerWidget {
  final Usuario yo;
  const _Accesos({required this.yo});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void ir(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    final accesos = <AccesoRapido>[
      if (yo.esAlumno)
        AccesoRapido(icono: Icons.event_available, etiqueta: 'Solicitar cita', onTap: () => ir(const SolicitarCitaView())),
      if (yo.atiendeCitas) ...[
        AccesoRapido(
          icono: Icons.inbox_outlined,
          etiqueta: 'Responder solicitudes',
          onTap: () {
            ref.read(filtrosCitasProvider.notifier).actualizar((f) => f.copyWith(
                  fecha: FiltroFecha.proximas,
                  estados: {EstadoCita.pendiente, EstadoCita.reagendada},
                  orden: OrdenCitas.prioridad,
                ));
            ref.read(pestanaProvider.notifier).ir(Pestanas.citas);
          },
        ),
        AccesoRapido(icono: Icons.access_time, etiqueta: 'Disponibilidad', onTap: () => ir(const DisponibilidadView())),
      ],
      AccesoRapido(
        icono: Icons.calendar_view_week,
        etiqueta: 'Mi horario',
        onTap: () => ref.read(pestanaProvider.notifier).ir(Pestanas.horario),
      ),
      AccesoRapido(icono: Icons.person_search, etiqueta: 'Buscar profesor', onTap: () => ir(const BuscadorProfesoresView())),
      AccesoRapido(icono: Icons.workspaces_outline, etiqueta: 'Trabajo Terminal', onTap: () => ir(const TTListView())),
      AccesoRapido(icono: Icons.map_outlined, etiqueta: 'Croquis ESCOM', onTap: () => ir(const CroquisView())),
      if (yo.esAlumno) ...[
        AccesoRapido(icono: Icons.people_alt_outlined, etiqueta: 'Amigos', onTap: () => ir(const AmigosView())),
        AccesoRapido(icono: Icons.groups_outlined, etiqueta: 'Equipos', onTap: () => ir(const EquiposView())),
      ],
    ];
    return LayoutBuilder(
      builder: (context, c) {
        // RNF-02: más columnas en pantallas anchas.
        final columnas = (c.maxWidth / 170).floor().clamp(2, 4);
        return GridView.count(
          crossAxisCount: columnas,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.35 / MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.5),
          children: accesos,
        );
      },
    );
  }
}
