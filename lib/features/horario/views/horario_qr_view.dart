import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/constants/horario_academico.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/campus.dart';
import '../../../core/widgets/comunes.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../data/providers.dart';
import '../../../domain/models/catalogo.dart';
import '../../../domain/rules/horario_compartido.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';
import '../viewmodels/horario_viewmodel.dart';

/// Contenido del QR con el horario del usuario actual (RF-08).
final qrMiHorarioProvider = FutureProvider<String>((ref) async {
  await ref.watch(catalogoProvider.future);
  ref.watch(usuarioActualProvider);
  return ref.read(horarioViewModelProvider).qrDeMiHorario();
});

/// Muestra el QR para que un compañero precargue el mismo horario.
class CompartirHorarioView extends ConsumerWidget {
  const CompartirHorarioView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final qr = ref.watch(qrMiHorarioProvider);
    final yo = ref.watch(usuarioActualProvider);
    final claro = AppTheme.light.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Compartir horario')),
      body: AsyncVista<String>(
        valor: qr,
        reintentar: () => ref.invalidate(qrMiHorarioProvider),
        datos: (contenido) => LayoutBuilder(
          builder: (context, restricciones) {
            final lado = (restricciones.maxWidth - 32).clamp(200.0, 440.0);
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                Text(
                  'Pide a tu compañero que abra Horario › Importar de un QR y escanee este código. '
                  'Podrá elegir qué materias agregar.',
                  style: context.textos.bodyLarge,
                ),
                const SizedBox(height: 16),
                Center(
                  // Siempre oscuro sobre claro: muchos escáneres no leen QR
                  // invertidos en modo oscuro.
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: claro.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: context.colors.outlineVariant),
                    ),
                    child: SizedBox.square(
                      dimension: lado,
                      child: QrImageView(
                        data: contenido,
                        size: lado,
                        padding: const EdgeInsets.all(16),
                        backgroundColor: claro.surface,
                        errorCorrectionLevel: QrErrorCorrectLevel.L,
                        semanticsLabel: 'Código QR con el horario de ${yo.nombreMostrar}',
                        eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: claro.onSurface),
                        dataModuleStyle: QrDataModuleStyle(
                          dataModuleShape: QrDataModuleShape.square,
                          color: claro.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.privacy_tip_outlined, size: 20, color: context.colors.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'El código incluye tu nombre y tus clases (materia, grupo, horario, salón y profesor). '
                      'No incluye tu boleta ni tu correo.',
                      style: context.textos.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                  ),
                ]),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Escanea un QR de horario y abre la vista previa (RF-08).
Future<void> importarHorarioDesdeQr(BuildContext context) async {
  final contenido = await EscanerQrView.abrir(
    context,
    titulo: 'Importar horario',
    instrucciones: 'Escanea el QR de horario que te muestra tu compañero en ESCOMeet.',
  );
  if (contenido == null || !context.mounted) return;
  try {
    switch (HorarioQr.leer(contenido)) {
      case QrHorarioEscomeet(:final horario):
        await Navigator.push(context, MaterialPageRoute(builder: (_) => ImportarHorarioView(horario: horario)));
      case QrEnlaceExterno():
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            icon: const Icon(Icons.link),
            title: const Text('QR de otro sistema'),
            content: const Text(
              'Parece el QR de un comprobante o credencial: solo contiene un enlace a la página del '
              'IPN, así que ESCOMeet no puede leer tus materias desde ahí. Escanea el QR de horario '
              'de un compañero de tu grupo o captura tus clases a mano.',
            ),
            actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Entendido'))],
          ),
        );
      case QrDesconocido():
        Avisos.info(context, 'Ese QR no es un horario de ESCOMeet.');
    }
  } on AppException catch (e) {
    if (context.mounted) Avisos.error(context, e);
  }
}

/// Vista previa editable de un horario compartido: el alumno elige qué
/// materias agregar; las que ya tiene, chocan o son de otro periodo no se
/// pueden marcar. Después puede ajustar cada clase en su horario.
class ImportarHorarioView extends ConsumerStatefulWidget {
  final HorarioCompartido horario;
  const ImportarHorarioView({super.key, required this.horario});

  @override
  ConsumerState<ImportarHorarioView> createState() => _ImportarHorarioViewState();
}

class _ImportarHorarioViewState extends ConsumerState<ImportarHorarioView> {
  Set<String>? _elegidos;
  bool _guardando = false;

  Future<void> _importar(List<GrupoCompartido> seleccion) async {
    setState(() => _guardando = true);
    final n = seleccion.length;
    final ok = await Avisos.ejecutar(
      context,
      () => ref.read(horarioViewModelProvider).importarCompartido(seleccion),
      exito: n == 1 ? 'Se agregó 1 materia a tu horario' : 'Se agregaron $n materias a tu horario',
    );
    if (!mounted) return;
    setState(() => _guardando = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final yo = ref.watch(usuarioActualProvider);
    final catalogo = ref.watch(catalogoProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Importar horario')),
      body: !yo.esAlumno
          ? const VistaVacia(
              icono: Icons.lock_outline,
              titulo: 'Solo para alumnos',
              mensaje: 'Los profesores capturan sus grupos desde Horario › Agregar clase.',
            )
          : AsyncVista<Catalogo>(valor: catalogo, datos: _contenido),
    );
  }

  Widget _contenido(Catalogo cat) {
    final revision = ref.read(horarioViewModelProvider).revisarCompartido(cat, widget.horario);
    final elegibles = {
      for (final r in revision)
        if (r.estado == EstadoGrupoCompartido.nuevo) r.grupo.grupoId,
    };
    final elegidos = (_elegidos ??= {...elegibles}).intersection(elegibles);
    final seleccion = [
      for (final r in revision)
        if (elegidos.contains(r.grupo.grupoId)) r.grupo,
    ];
    return Column(children: [
      Expanded(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            ListTile(
              leading: const Icon(Icons.qr_code_2),
              title: Text('Horario de ${widget.horario.autor}'),
              subtitle: Text('${revision.length} materia(s). Elige cuáles agregar a tu horario; '
                  'después podrás editarlas o quitarlas.'),
              isThreeLine: true,
            ),
            for (final r in revision)
              _TarjetaGrupo(
                revision: r,
                elegido: elegidos.contains(r.grupo.grupoId),
                habilitada: !_guardando && r.estado == EstadoGrupoCompartido.nuevo,
                onCambio: (v) => setState(() {
                  v ? _elegidos!.add(r.grupo.grupoId) : _elegidos!.remove(r.grupo.grupoId);
                }),
              ),
          ],
        ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: seleccion.isEmpty || _guardando ? null : () => _importar(seleccion),
              icon: _guardando
                  ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
                  : const Icon(Icons.playlist_add),
              label: Text(seleccion.length == 1 ? 'Agregar 1 materia' : 'Agregar ${seleccion.length} materias'),
            ),
          ),
        ),
      ),
    ]);
  }
}

class _TarjetaGrupo extends StatelessWidget {
  final RevisionGrupoCompartido revision;
  final bool elegido;
  final bool habilitada;
  final ValueChanged<bool> onCambio;

  const _TarjetaGrupo({
    required this.revision,
    required this.elegido,
    required this.habilitada,
    required this.onCambio,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final g = revision.grupo;
    final (icono, color) = switch (revision.estado) {
      EstadoGrupoCompartido.nuevo => (Icons.add_circle_outline, p.exito),
      EstadoGrupoCompartido.yaLoTienes => (Icons.check_circle_outline, p.info),
      EstadoGrupoCompartido.choca => (Icons.warning_amber_rounded, context.colors.error),
      EstadoGrupoCompartido.otroPeriodo => (Icons.history, p.advertencia),
    };
    String dia(int d) => HorarioAcademico.nombreDia(d).substring(0, 3);
    return Card(
      child: CheckboxListTile(
        value: elegido,
        onChanged: habilitada ? (v) => onCambio(v ?? false) : null,
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(g.materia),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Grupo ${g.clave}${g.profesorNombre == null ? '' : ' · ${g.profesorNombre}'}'),
          for (final s in g.sesiones)
            Text('${dia(s.dia)} ${s.inicio}–${s.fin} · ${s.salon.isEmpty ? 'sin salón' : etiquetaSalon(s.salon)}'),
          const SizedBox(height: 4),
          Semantics(
            label: 'Estado: ${revision.detalle}',
            excludeSemantics: true,
            child: Row(children: [
              Icon(icono, size: 16, color: color),
              const SizedBox(width: 4),
              Expanded(child: Text(revision.detalle, style: context.textos.labelMedium?.copyWith(color: color))),
            ]),
          ),
        ]),
        isThreeLine: true,
      ),
    );
  }
}
