import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/config/env.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validadores.dart';
import '../../../core/widgets/comunes.dart';
import '../../../core/widgets/feedback.dart';
import '../../../data/providers.dart';
import '../../../domain/models/usuario.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';
import '../../comunidad/views/amigos_view.dart';
import '../../comunidad/views/equipos_view.dart';
import '../../disponibilidad/views/disponibilidad_view.dart';
import '../../notificaciones/views/notificaciones_view.dart';
import '../../tt/views/tt_list_view.dart';
import '../viewmodels/perfil_viewmodel.dart';

/// Perfil y preferencias (RF-04, RF-05).
class PerfilView extends ConsumerStatefulWidget {
  const PerfilView({super.key});

  @override
  ConsumerState<PerfilView> createState() => _PerfilViewState();
}

class _PerfilViewState extends ConsumerState<PerfilView> {
  final _formKey = GlobalKey<FormState>();
  late Usuario _base;
  late final TextEditingController _nombre;
  late final TextEditingController _apodo;
  late final TextEditingController _correo;
  late final TextEditingController _institucional;
  late final TextEditingController _laboral;
  late final TextEditingController _cubiculo;
  late Turno _turno;
  late bool _trabaja;
  late bool _mostrarLaboral;
  late bool _esTutor;
  Carrera? _carrera;
  int? _semestre;
  String? _tutorId;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _base = ref.read(usuarioActualProvider);
    _nombre = TextEditingController(text: _base.nombre);
    _apodo = TextEditingController(text: _base.apodo ?? '');
    _correo = TextEditingController(text: _base.correo ?? '');
    _institucional = TextEditingController(text: _base.correoInstitucional ?? '');
    _laboral = TextEditingController(text: _base.horarioLaboral ?? '');
    _cubiculo = TextEditingController(text: _base.cubiculo ?? '');
    _turno = _base.turno;
    _trabaja = _base.trabaja;
    _mostrarLaboral = _base.mostrarSituacionLaboral;
    _esTutor = _base.esTutor;
    _carrera = _base.carrera;
    _semestre = _base.semestre;
    _tutorId = _base.tutorId;
  }

  @override
  void dispose() {
    for (final c in [_nombre, _apodo, _correo, _institucional, _laboral, _cubiculo]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _vacioANull(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    final actual = ref.read(usuarioActualProvider);
    final cambios = actual.copyWith(
      nombre: _nombre.text.trim(),
      apodo: _vacioANull(_apodo),
      correo: _vacioANull(_correo),
      correoInstitucional: _vacioANull(_institucional),
      turno: _turno,
      trabaja: _trabaja,
      horarioLaboral: _trabaja ? _vacioANull(_laboral) : null,
      mostrarSituacionLaboral: _mostrarLaboral,
      carrera: _carrera,
      semestre: _semestre,
      tutorId: _tutorId,
      cubiculo: _vacioANull(_cubiculo),
      esTutor: _esTutor,
    );
    setState(() => _guardando = true);
    await Avisos.ejecutar(context, () => ref.read(perfilViewModelProvider).guardar(cambios), exito: 'Perfil actualizado');
    if (mounted) setState(() => _guardando = false);
  }

  Future<void> _foto() async {
    final opcion = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('Tomar foto'), onTap: () => Navigator.pop(ctx, 'camara')),
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Elegir de la galería'), onTap: () => Navigator.pop(ctx, 'galeria')),
          if (ref.read(usuarioActualProvider).fotoPath != null)
            ListTile(leading: const Icon(Icons.delete_outline), title: const Text('Quitar foto'), onTap: () => Navigator.pop(ctx, 'quitar')),
        ]),
      ),
    );
    if (opcion == null || !mounted) return;
    final vm = ref.read(perfilViewModelProvider);
    await Avisos.ejecutar(
      context,
      () => switch (opcion) {
        'camara' => vm.cambiarFoto(ImageSource.camera),
        'galeria' => vm.cambiarFoto(ImageSource.gallery),
        _ => vm.quitarFoto(),
      },
    );
  }

  Future<void> _cerrarSesion() async {
    final ok = await Avisos.confirmar(
      context,
      titulo: '¿Cerrar sesión?',
      mensaje: 'Tendrás que volver a ingresar tus datos para entrar.',
      confirmar: 'Cerrar sesión',
    );
    if (ok && mounted) await ref.read(sesionProvider.notifier).cerrarSesion();
  }

  @override
  Widget build(BuildContext context) {
    final yo = ref.watch(usuarioActualProvider);
    final tema = ref.watch(temaProvider);
    final cat = ref.watch(catalogoProvider).value;
    final tutores = cat?.profesores.where((p) => p.esTutor).toList() ?? const [];
    void ir(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

    return Scaffold(
      appBar: AppBar(title: const Text('Perfil'), actions: const [CampanaNotificaciones()]),
      body: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
          const SizedBox(height: 16),
          Center(
            child: Stack(children: [
              AvatarUsuario(usuario: yo, radio: 48),
              Positioned(
                right: 0,
                bottom: 0,
                child: IconButton.filled(
                  tooltip: 'Cambiar foto de perfil',
                  icon: const Icon(Icons.photo_camera_outlined),
                  onPressed: _foto,
                ),
              ),
            ]),
          ),
          const SizedBox(height: 8),
          Text(yo.nombreMostrar, style: context.textos.titleLarge, textAlign: TextAlign.center),
          Text(
            [yo.rol.etiqueta, if (yo.identificador.isNotEmpty) yo.identificador].join(' · '),
            textAlign: TextAlign.center,
          ),
          if (yo.esAlumno && Validadores.esBoletaMovilidad(yo.identificador))
            const Center(child: Chip(label: Text('Alumno de movilidad'))),
          const _Titulo('Datos personales'),
          _campo(TextFormField(
            controller: _nombre,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Nombre completo'),
            validator: (v) => Validadores.requerido(v, 'El nombre'),
          )),
          if (yo.esAlumno)
            _campo(TextFormField(controller: _apodo, decoration: const InputDecoration(labelText: 'Apodo (opcional)'))),
          _campo(TextFormField(
            controller: _correo,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Correo personal'),
            validator: (v) => Validadores.correo(v, requerido: false),
          )),
          _campo(TextFormField(
            controller: _institucional,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
              labelText: 'Correo institucional',
              helperText: yo.esAlumno ? '@alumno.ipn.mx' : '@ipn.mx',
            ),
            validator: (v) => Validadores.correoInstitucional(v, esAlumno: yo.esAlumno),
          )),
          _campo(DropdownButtonFormField<Turno>(
            initialValue: _turno,
            decoration: const InputDecoration(labelText: 'Turno'),
            items: [for (final t in Turno.values) DropdownMenuItem(value: t, child: Text(t.etiqueta))],
            onChanged: (v) => setState(() => _turno = v!),
          )),
          if (yo.esAlumno) ...[
            _campo(DropdownButtonFormField<Carrera>(
              initialValue: _carrera,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Carrera'),
              items: [for (final c in Carrera.values) DropdownMenuItem(value: c, child: Text(c.nombre))],
              onChanged: (v) => setState(() => _carrera = v),
            )),
            _campo(DropdownButtonFormField<int>(
              initialValue: _semestre,
              decoration: const InputDecoration(labelText: 'Semestre', helperText: 'El plan contempla 8; puedes registrar hasta 12'),
              items: [for (var s = 1; s <= 12; s++) DropdownMenuItem(value: s, child: Text('$s'))],
              onChanged: (v) => setState(() => _semestre = v),
            )),
            _campo(DropdownButtonFormField<String?>(
              initialValue: tutores.any((t) => t.id == _tutorId) ? _tutorId : null,
              decoration: const InputDecoration(labelText: 'Mi tutor (opcional)'),
              items: [
                const DropdownMenuItem(value: null, child: Text('Sin tutor')),
                for (final t in tutores) DropdownMenuItem(value: t.id, child: Text(t.nombreMostrar)),
              ],
              onChanged: (v) => setState(() => _tutorId = v),
            )),
          ],
          if (yo.atiendeCitas) ...[
            const _Titulo('Profesor'),
            _campo(TextFormField(
              controller: _cubiculo,
              decoration: const InputDecoration(labelText: 'Cubículo', hintText: 'Ej. 1215 o Edificio de Gobierno'),
            )),
            SwitchListTile(
              title: const Text('Doy tutorías'),
              value: _esTutor,
              onChanged: (v) => setState(() => _esTutor = v),
            ),
            ListTile(
              leading: const Icon(Icons.access_time),
              title: const Text('Estado, franjas y anticipación'),
              subtitle: Row(children: [EstadoProfesorChip(yo.estadoProfesor)]),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => ir(const DisponibilidadView()),
            ),
          ],
          const _Titulo('Situación laboral'),
          SwitchListTile(
            title: const Text('Trabajo actualmente'),
            value: _trabaja,
            onChanged: (v) => setState(() => _trabaja = v),
          ),
          if (_trabaja) ...[
            _campo(TextFormField(
              controller: _laboral,
              decoration: const InputDecoration(labelText: 'Horario laboral', hintText: 'Ej. L-V 18:00-22:00'),
            )),
            SwitchListTile(
              title: const Text('Mostrar a mis amigos'),
              subtitle: const Text('Si lo desactivas, nadie más verá esta información'),
              value: _mostrarLaboral,
              onChanged: (v) => setState(() => _mostrarLaboral = v),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: FilledButton.icon(
              onPressed: _guardando ? null : _guardar,
              icon: const Icon(Icons.save_outlined),
              label: const Text('Guardar cambios'),
            ),
          ),
          const _Titulo('Preferencias'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('Sistema'), icon: Icon(Icons.brightness_auto)),
                ButtonSegment(value: ThemeMode.light, label: Text('Claro'), icon: Icon(Icons.light_mode)),
                ButtonSegment(value: ThemeMode.dark, label: Text('Oscuro'), icon: Icon(Icons.dark_mode)),
              ],
              selected: {tema},
              onSelectionChanged: (s) => ref.read(temaProvider.notifier).cambiar(s.first),
            ),
          ),
          const _Titulo('Más'),
          ListTile(
            leading: const Icon(Icons.notifications_outlined),
            title: const Text('Notificaciones'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => ir(const NotificacionesView()),
          ),
          ListTile(
            leading: const Icon(Icons.workspaces_outline),
            title: const Text('Trabajo Terminal'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => ir(const TTListView()),
          ),
          if (yo.esAlumno) ...[
            ListTile(
              leading: const Icon(Icons.people_alt_outlined),
              title: const Text('Amigos y mi código'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => ir(const AmigosView()),
            ),
            ListTile(
              leading: const Icon(Icons.groups_outlined),
              title: const Text('Equipos de clase'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => ir(const EquiposView()),
            ),
          ],
          ListTile(
            leading: Icon(Env.backendConfigurado ? Icons.cloud_done_outlined : Icons.phone_android),
            title: Text(Env.backendConfigurado ? 'Sincronizado con la nube' : 'Modo demostración (sin servidor)'),
            subtitle: const Text('Tus datos se guardan en el dispositivo y funcionan sin internet'),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: context.colors.error),
              onPressed: _cerrarSesion,
              icon: const Icon(Icons.logout),
              label: const Text('Cerrar sesión'),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _campo(Widget hijo) => Padding(padding: const EdgeInsets.fromLTRB(16, 6, 16, 6), child: hijo);
}

class _Titulo extends StatelessWidget {
  final String texto;
  const _Titulo(this.texto);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
        child: Semantics(
          header: true,
          child: Text(texto, style: context.textos.titleSmall?.copyWith(color: context.colors.primary)),
        ),
      );
}
