import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/horario_academico.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/campus.dart';
import '../../../core/widgets/comunes.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../data/providers.dart';
import '../../../domain/models/catalogo.dart';
import '../../../domain/models/usuario.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';
import '../../citas/views/solicitar_cita_view.dart';
import '../../croquis/views/croquis_view.dart';

/// Buscador de profesores con filtros por nombre, turno y función (RF-15).
///
/// Con [seleccionar] = true devuelve el id del profesor elegido con
/// `Navigator.pop` (se usa al solicitar una cita).
class BuscadorProfesoresView extends ConsumerStatefulWidget {
  final bool seleccionar;
  const BuscadorProfesoresView({super.key, this.seleccionar = false});

  @override
  ConsumerState<BuscadorProfesoresView> createState() => _BuscadorProfesoresViewState();
}

class _BuscadorProfesoresViewState extends ConsumerState<BuscadorProfesoresView> {
  String _texto = '';
  Turno? _turno;
  final Set<FuncionProfesor> _funciones = {};

  @override
  Widget build(BuildContext context) {
    final cat = ref.watch(catalogoProvider);
    return Scaffold(
      appBar: AppBar(title: Text(widget.seleccionar ? 'Elegir profesor' : 'Buscar profesores')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: SearchBar(
            hintText: 'Nombre, correo o cubículo',
            leading: const Icon(Icons.search),
            onChanged: (t) => setState(() => _texto = t.trim().toLowerCase()),
          ),
        ),
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final t in Turno.values)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FilterChip(
                    label: Text(t.etiqueta),
                    selected: _turno == t,
                    onSelected: (s) => setState(() => _turno = s ? t : null),
                  ),
                ),
              const VerticalDivider(),
              for (final f in FuncionProfesor.values)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FilterChip(
                    label: Text(f.etiqueta),
                    selected: _funciones.contains(f),
                    onSelected: (s) => setState(() => s ? _funciones.add(f) : _funciones.remove(f)),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: AsyncVista(
            valor: cat,
            datos: (catalogo) {
              final lista = catalogo.profesores.where((p) {
                if (_turno != null && p.turno != _turno) return false;
                final funciones = catalogo.funcionesDe(p);
                if (_funciones.isNotEmpty && !_funciones.any(funciones.contains)) return false;
                if (_texto.isEmpty) return true;
                return [p.nombre, p.correo ?? '', p.correoInstitucional ?? '', p.cubiculo ?? '']
                    .any((c) => c.toLowerCase().contains(_texto));
              }).toList();
              if (lista.isEmpty) {
                return const VistaVacia(
                  icono: Icons.person_search,
                  titulo: 'Sin resultados',
                  mensaje: 'Prueba con otro nombre o quita filtros.',
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.only(bottom: 24),
                itemCount: lista.length,
                itemBuilder: (context, i) {
                  final p = lista[i];
                  final funciones = catalogo.funcionesDe(p).map((f) => f.etiqueta).join(' · ');
                  return ListTile(
                    leading: AvatarUsuario(usuario: p),
                    title: Text(p.nombreMostrar),
                    subtitle: Text('${p.turno.etiqueta}${funciones.isEmpty ? '' : ' · $funciones'}'),
                    trailing: EstadoProfesorChip(p.estadoProfesor),
                    onTap: () => widget.seleccionar
                        ? Navigator.pop(context, p.id)
                        : Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => ProfesorDetalleView(profesorId: p.id)),
                          ),
                  );
                },
              );
            },
          ),
        ),
      ]),
    );
  }
}

/// Ficha pública del profesor: estado, cubículo, franjas y acceso a cita.
class ProfesorDetalleView extends ConsumerWidget {
  final String profesorId;
  const ProfesorDetalleView({super.key, required this.profesorId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final yo = ref.watch(usuarioActualProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Profesor')),
      body: AsyncVista(
        valor: ref.watch(catalogoProvider),
        datos: (cat) {
          final p = cat.usuario(profesorId);
          if (p == null) return const VistaVacia(icono: Icons.person_off, titulo: 'Profesor no encontrado');
          final franjas = cat.franjasDe(p.id);
          return ListView(padding: const EdgeInsets.only(bottom: 32), children: [
            const SizedBox(height: 16),
            Center(child: AvatarUsuario(usuario: p, radio: 44)),
            const SizedBox(height: 8),
            Text(p.nombreMostrar, style: context.textos.headlineSmall, textAlign: TextAlign.center),
            Text(cat.funcionesDe(p).map((f) => f.etiqueta).join(' · '), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Center(child: EstadoProfesorChip(p.estadoProfesor)),
            if (p.cubiculo != null)
              ListTile(
                leading: const Icon(Icons.meeting_room_outlined),
                title: Text('Cubículo: ${descripcionSalon(p.cubiculo!)}'),
                trailing: UbicacionEscom.desde(p.cubiculo) == null
                    ? null
                    : IconButton(
                        tooltip: 'Ver en el croquis',
                        icon: const Icon(Icons.map_outlined),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CroquisView(ubicacion: p.cubiculo, titulo: 'Cubículo de ${p.nombreMostrar}'),
                          ),
                        ),
                      ),
              ),
            if (p.correoInstitucional ?? p.correo case final correo?)
              ListTile(leading: const Icon(Icons.email_outlined), title: Text(correo)),
            ListTile(
              leading: const Icon(Icons.timer_outlined),
              title: Text('Pide ${p.anticipacionHoras} h de anticipación'),
            ),
            const TituloSeccion('Horario de atención'),
            if (franjas.isEmpty)
              const ListTile(title: Text('Aún no registra franjas de disponibilidad.'))
            else
              for (final f in franjas)
                ListTile(
                  leading: const Icon(Icons.schedule),
                  title: Text('${HorarioAcademico.nombreDia(f.diaSemana)} ${f.horaInicio} – ${f.horaFin}'),
                  subtitle: f.lugar == null ? null : Text(f.lugar!),
                ),
            if (yo.esAlumno)
              Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton.icon(
                  icon: const Icon(Icons.event_available),
                  label: const Text('Solicitar cita'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => SolicitarCitaView(profesorId: p.id)),
                  ),
                ),
              ),
          ]);
        },
      ),
    );
  }
}
