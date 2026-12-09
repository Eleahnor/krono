import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/fechas.dart';
import '../../../domain/models/catalogo.dart';
import '../../../domain/models/cita.dart';

/// Color e icono por estado: cada estado se distingue por color, icono y
/// texto (lineamientos de diseño y RNF-06).
(Color, IconData) estiloEstado(BuildContext context, EstadoCita estado) {
  final p = context.palette;
  return switch (estado) {
    EstadoCita.pendiente => (p.pendiente, Icons.hourglass_top),
    EstadoCita.aceptada => (p.aceptada, Icons.check_circle),
    EstadoCita.rechazada => (p.rechazada, Icons.cancel),
    EstadoCita.reagendada => (p.reagendada, Icons.event_repeat),
    EstadoCita.cancelada => (p.cancelada, Icons.event_busy),
    EstadoCita.finalizada => (p.finalizada, Icons.task_alt),
  };
}

class EstadoChip extends StatelessWidget {
  final EstadoCita estado;
  const EstadoChip(this.estado, {super.key});

  @override
  Widget build(BuildContext context) {
    final (color, icono) = estiloEstado(context, estado);
    return Semantics(
      label: 'Estado: ${estado.etiqueta}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: .6)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icono, size: 16, color: color),
          const SizedBox(width: 6),
          Text(estado.etiqueta,
              style: context.textos.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}

/// Tarjeta resumida de una cita para listas.
class CitaTile extends StatelessWidget {
  final Cita cita;
  final Catalogo catalogo;
  final String usuarioId;
  final VoidCallback onTap;

  const CitaTile({
    super.key,
    required this.cita,
    required this.catalogo,
    required this.usuarioId,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final soyProfesor = cita.profesorId == usuarioId;
    final contraparte = soyProfesor
        ? (cita.esGrupal
            ? '${catalogo.nombreDe(cita.solicitanteId)} y ${cita.alumnoIds.length - 1} más'
            : catalogo.nombreDe(cita.solicitanteId))
        : catalogo.nombreDe(cita.profesorId);
    final materia = catalogo.materia(catalogo.grupo(cita.grupoId)?.materiaId)?.nombre;
    final tt = catalogo.tt(cita.ttId);
    final requiereAccion = _requiereAccion();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Text(cita.propositoTexto, style: context.textos.titleMedium),
              ),
              const SizedBox(width: 8),
              EstadoChip(cita.estado),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              Icon(soyProfesor ? Icons.person_outline : Icons.school_outlined, size: 18),
              const SizedBox(width: 6),
              Expanded(child: Text(contraparte, overflow: TextOverflow.ellipsis)),
            ]),
            const SizedBox(height: 4),
            Row(children: [
              const Icon(Icons.schedule, size: 18),
              const SizedBox(width: 6),
              Text(Fechas.corta(cita.fechaHora)),
              const SizedBox(width: 8),
              Text('(${Fechas.relativa(cita.fechaHora)})', style: context.textos.bodySmall),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              _Etiqueta(icono: Icons.label_outline, texto: cita.contexto.etiqueta),
              if (materia != null) _Etiqueta(icono: Icons.menu_book_outlined, texto: materia),
              if (tt != null) _Etiqueta(icono: Icons.workspaces_outline, texto: 'TT ${tt.folio}'),
              if (cita.esGrupal) _Etiqueta(icono: Icons.groups_outlined, texto: '${cita.alumnoIds.length} asistentes'),
              if (cita.serieId != null) const _Etiqueta(icono: Icons.repeat, texto: 'Recurrente'),
              if (requiereAccion != null)
                _Etiqueta(icono: Icons.priority_high, texto: requiereAccion, destacada: true),
            ]),
          ]),
        ),
      ),
    );
  }

  String? _requiereAccion() {
    final soyProfesor = cita.profesorId == usuarioId;
    switch (cita.estado) {
      case EstadoCita.pendiente when soyProfesor:
        return 'Por responder';
      case EstadoCita.reagendada when cita.propuestaDeId != usuarioId &&
            (soyProfesor || cita.solicitanteId == usuarioId):
        return 'Responder propuesta';
      case EstadoCita.rechazada when cita.propuestaFecha != null && cita.solicitanteId == usuarioId:
        return 'Contrapropuesta';
      case EstadoCita.aceptada when cita.fechaHora.isBefore(DateTime.now()) &&
            cita.cierreDe(usuarioId) == null &&
            (soyProfesor || cita.solicitanteId == usuarioId):
        return 'Encuesta pendiente';
      default:
        return null;
    }
  }
}

class _Etiqueta extends StatelessWidget {
  final IconData icono;
  final String texto;
  final bool destacada;

  const _Etiqueta({required this.icono, required this.texto, this.destacada = false});

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final fondo = destacada ? cs.tertiaryContainer : cs.surfaceContainerHighest;
    final frente = destacada ? cs.onTertiaryContainer : cs.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(8)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icono, size: 14, color: frente),
        const SizedBox(width: 4),
        Text(texto, style: context.textos.labelSmall?.copyWith(color: frente)),
      ]),
    );
  }
}
