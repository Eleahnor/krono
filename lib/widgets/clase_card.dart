import 'package:flutter/material.dart';
import '../core/constants/colors.dart';
import '../core/utils/campus.dart';
import '../models/clase_horario.dart';
import '../models/usuario.dart';
import '../services/horario_service.dart';

class ClaseCard extends StatelessWidget {
  final ClaseHorario clase;
  final HorarioService horario;
  final bool resaltarActiva;
  final Color? color; // Aquí SIEMPRE debe llegar el color pastel puro
  final VoidCallback? onTap;

  const ClaseCard({
    super.key,
    required this.clase,
    required this.horario,
    this.resaltarActiva = false,
    this.color,
    this.onTap,
  });

  bool get _activaAhora {
    if (!resaltarActiva) return false;
    final now = TimeOfDay.now();
    int toMin(String s) {
      final p = s.split(':');
      return int.parse(p[0]) * 60 + int.parse(p[1]);
    }

    final m = now.hour * 60 + now.minute;
    return m >= toMin(clase.horaInicio) && m <= toMin(clase.horaFin);
  }

  @override
  Widget build(BuildContext context) {
    final grupo = horario.grupoDe(clase.grupoId);
    final materia = horario.materiaDeGrupo(clase.grupoId);
    final profe = horario.profesorDeGrupo(clase.grupoId);
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // 1. El color que llega por parámetro es el PASTEL PURO
    final pastelColor = color ?? cs.surfaceContainerHighest;

    // 2. Calculamos el fondo real de la tarjeta
    final Color bgColor;
    final Color textColor;
    final Color subTextColor;

    if (isDark) {
      // En oscuro: Fondo oscuro con un toque del pastel (15%)
      bgColor = Color.lerp(Colors.grey[900], pastelColor, 0.15)!;
      // Letras y detalles con el pastel puro para que resalten
      textColor = pastelColor;
      subTextColor = pastelColor.withOpacity(0.8);
    } else {
      // En claro: Fondo pastel puro, letras oscuras
      bgColor = pastelColor;
      textColor = Colors.black87;
      subTextColor = Colors.black54;
    }

    return Card(
      color: bgColor,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: _activaAhora
            ? const BorderSide(color: KronoColors.info, width: 2)
            : isDark
            ? BorderSide(color: pastelColor.withOpacity(0.5), width: 1.5)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      materia.nombre,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: textColor, // <-- Resalta en ambos modos
                      ),
                    ),
                  ),
                  if (clase.esLaboratorio)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? pastelColor.withOpacity(.2)
                            : KronoColors.info.withOpacity(.25),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Lab',
                        style: TextStyle(fontSize: 12, color: textColor),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${profe.nombre} · ${materia.clave}',
                style: TextStyle(color: subTextColor),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.schedule, size: 16, color: subTextColor),
                  const SizedBox(width: 4),
                  Text(
                    '${clase.horaInicio} – ${clase.horaFin}',
                    style: TextStyle(color: subTextColor),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${descripcionSalon(clase.salon)} · ${grupo.carrera.codigo} '
                '${grupo.semestre}º · ${grupo.periodo}',
                style: TextStyle(color: subTextColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
