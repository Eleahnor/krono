import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/campus.dart';
import '../../../core/utils/fechas.dart';
import '../../../core/widgets/vistas_estado.dart';
import '../../../data/providers.dart';
import '../../../domain/models/catalogo.dart';
import '../../../domain/models/usuario.dart';
import '../../auth/viewmodels/sesion_viewmodel.dart';
import '../../horario/widgets/horario_semanal.dart';

/// Horario de un amigo (RF-26).
///
/// RNF-08: antes de mostrar cualquier dato se verifica que la amistad esté
/// aceptada; si no, solo se muestra un aviso con candado. La situación laboral
/// del amigo aparece únicamente si él decidió hacerla visible (RF-04).
class HorarioAmigoView extends ConsumerWidget {
  final String amigoId;
  const HorarioAmigoView({super.key, required this.amigoId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final yo = ref.watch(usuarioActualProvider);
    final valor = ref.watch(catalogoProvider);

    final cat = valor.value;
    final amigo = cat?.usuario(amigoId);
    final permitido = cat != null && amigo != null && cat.sonAmigos(yo.id, amigoId);

    return Scaffold(
      appBar: AppBar(
        title: Text(permitido ? amigo.nombreMostrar : 'Horario de amigo'),
        actions: [if (permitido) const SelectorVistaHorario()],
      ),
      body: AsyncVista<Catalogo>(
        valor: valor,
        reintentar: () => ref.invalidate(catalogoProvider),
        datos: (cat) {
          final amigo = cat.usuario(amigoId);
          if (amigo == null || !cat.sonAmigos(yo.id, amigoId)) {
            return const VistaVacia(
              icono: Icons.lock_outline,
              titulo: 'Horario privado',
              mensaje:
                  'Solo puedes ver el horario de tus amigos aceptados. '
                  'Envía una solicitud con su código y espera a que la acepte.',
            );
          }
          final clases = cat.clasesDe(amigo);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _EstadoAhora(clases: clases),
              if (amigo.mostrarSituacionLaboral && amigo.trabaja) _SituacionLaboral(amigo),
              Expanded(
                child: HorarioSemanal(
                  clases: clases,
                  vacio: VistaVacia(
                    icono: Icons.event_busy_outlined,
                    titulo: '${amigo.nombreMostrar} no tiene clases registradas',
                    mensaje: 'Cuando agregue sus materias verás aquí su horario.',
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// "Ahora: en clase de X" o "Ahora: libre", calculado con la hora actual y
/// actualizado cada minuto.
class _EstadoAhora extends ConsumerStatefulWidget {
  final List<ClaseVista> clases;
  const _EstadoAhora({required this.clases});

  @override
  ConsumerState<_EstadoAhora> createState() => _EstadoAhoraState();
}

class _EstadoAhoraState extends ConsumerState<_EstadoAhora> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ahora = ref.watch(relojProvider)();
    final minuto = ahora.hour * 60 + ahora.minute;
    final hoy = widget.clases.where((c) => c.clase.diaSemana == ahora.weekday).toList()
      ..sort((a, b) => a.clase.horaInicio.compareTo(b.clase.horaInicio));

    final actual = hoy
        .where(
          (c) =>
              Fechas.minutos(c.clase.horaInicio) <= minuto &&
              minuto < Fechas.minutos(c.clase.horaFin),
        )
        .firstOrNull;
    final siguiente = hoy.where((c) => Fechas.minutos(c.clase.horaInicio) > minuto).firstOrNull;

    final IconData icono;
    final Color color;
    final String titulo;
    final String detalle;
    if (actual != null) {
      icono = Icons.school;
      color = context.palette.info;
      titulo = 'Ahora: en clase de ${actual.materia.nombre}';
      detalle = '${etiquetaSalon(actual.clase.salon, esLaboratorio: actual.clase.esLaboratorio)}'
          ' · termina a las ${actual.clase.horaFin}';
    } else {
      icono = Icons.free_breakfast_outlined;
      color = context.palette.exito;
      titulo = 'Ahora: libre';
      detalle = siguiente != null
          ? 'Siguiente clase: ${siguiente.materia.nombre} a las ${siguiente.clase.horaInicio}'
          : 'No tiene más clases hoy';
    }

    return Semantics(
      liveRegion: true,
      child: Card(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: color.withValues(alpha: .15),
            foregroundColor: color,
            child: Icon(icono),
          ),
          title: Text(titulo, style: context.textos.titleSmall),
          subtitle: Text(detalle),
        ),
      ),
    );
  }
}

/// Situación laboral visible por decisión del amigo (RF-04).
class _SituacionLaboral extends StatelessWidget {
  final Usuario amigo;
  const _SituacionLaboral(this.amigo);

  @override
  Widget build(BuildContext context) {
    final horario = amigo.horarioLaboral?.trim();
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: ListTile(
        leading: const Icon(Icons.work_outline),
        title: const Text('Trabaja'),
        subtitle: Text(
          (horario == null || horario.isEmpty)
              ? 'Horario laboral no especificado'
              : 'Horario laboral: $horario',
        ),
      ),
    );
  }
}
