import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../domain/models/trabajo_terminal.dart';
import '../../../domain/models/usuario.dart';

/// Normaliza un texto para búsquedas: minúsculas y sin acentos.
String normalizarBusqueda(String texto) {
  const conAcento = 'áàäâéèëêíìïîóòöôúùüûñ';
  const sinAcento = 'aaaaeeeeiiiioooouuuun';
  final buffer = StringBuffer();
  for (final c in texto.toLowerCase().trim().split('')) {
    final i = conAcento.indexOf(c);
    buffer.write(i == -1 ? c : sinAcento[i]);
  }
  return buffer.toString();
}

/// `true` si el usuario coincide con la búsqueda por nombre, apodo,
/// boleta / número de empleado o correo.
bool usuarioCoincide(Usuario u, String consulta) {
  final q = normalizarBusqueda(consulta);
  if (q.isEmpty) return true;
  return [
    u.nombre,
    u.apodo ?? '',
    u.identificador,
    u.correo ?? '',
    u.correoInstitucional ?? '',
  ].any((campo) => normalizarBusqueda(campo).contains(q));
}

/// Etiqueta compacta con la etapa del TT (TT1, TT2 o TTR).
class EtapaTTChip extends StatelessWidget {
  final EtapaTT etapa;
  const EtapaTTChip(this.etapa, {super.key});

  @override
  Widget build(BuildContext context) {
    final (fondo, texto) = switch (etapa) {
      EtapaTT.tt1 => (context.colors.primaryContainer, context.colors.onPrimaryContainer),
      EtapaTT.tt2 => (context.colors.secondaryContainer, context.colors.onSecondaryContainer),
      EtapaTT.ttr => (context.colors.tertiaryContainer, context.colors.onTertiaryContainer),
    };
    return Semantics(
      label: 'Etapa ${etapa.etiqueta}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(8)),
        child: Text(
          etapa.etiqueta,
          style: context.textos.labelLarge?.copyWith(color: texto, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// Aviso de integración incompleta del TT (RN-06): icono, texto y color.
class AvisoFaltantesTT extends StatelessWidget {
  final List<String> faltantes;
  const AvisoFaltantesTT(this.faltantes, {super.key});

  @override
  Widget build(BuildContext context) {
    final color = context.palette.advertencia;
    return Semantics(
      container: true,
      label: 'Aviso: integración incompleta. ${faltantes.join(' ')}',
      excludeSemantics: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .10),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: .6)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.warning_amber_rounded, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                'Integración incompleta',
                style: context.textos.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              for (final f in faltantes) Text(f, style: context.textos.bodyMedium),
            ]),
          ),
        ]),
      ),
    );
  }
}
