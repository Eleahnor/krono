// // lib/screens/profesor_horario_screen.dart
// import 'package:flutter/material.dart';
// import 'package:provider/provider.dart';

// import '../core/utils/snack.dart';
// import '../services/amistad_service.dart';
// import '../services/auth_service.dart';
// import '../services/horario_service.dart';
// import '../widgets/profesor_clase_card.dart';

// class ProfesorHorarioScreen extends StatelessWidget {
//   const ProfesorHorarioScreen({super.key});

//   static const List<Tab> _tabs = [
//     Tab(text: 'Lun'),
//     Tab(text: 'Mar'),
//     Tab(text: 'Mié'),
//     Tab(text: 'Jue'),
//     Tab(text: 'Vie'),
//     Tab(text: 'Sáb'),
//     Tab(text: 'Dom'),
//   ];

//   @override
//   Widget build(BuildContext context) {
//     final profe = context.watch<AuthService>().actual!;
//     final horario = context.read<HorarioService>();

//     return DefaultTabController(
//       length: _tabs.length,
//       child: Scaffold(
//         appBar: AppBar(
//           title: const Text('Mi horario'),
//           actions: [
//             IconButton(
//               icon: const Icon(Icons.share),
//               tooltip: 'Compartir mi horario',
//               onPressed: () {
//                 final codigo =
//                     context.read<AmistadService>().generarCodigo(profe.id);
//                 Snack.ok(context, 'Código de mi horario: $codigo');
//               },
//             ),
//           ],
//           bottom: const TabBar(
//             isScrollable: true,
//             tabs: _tabs, // ← lista const precalculada
//           ),
//         ),
//         body: TabBarView(
//           children: List.generate(_tabs.length, (i) {
//             final dia = i + 1; // 1 = lunes … 7 = domingo
//             final clases = horario
//                 .clasesDeProfesor(profe.id)
//                 .where((c) => c.diaSemana == dia)
//                 .toList()
//               ..sort((a, b) => a.horaInicio.compareTo(b.horaInicio));
//             if (clases.isEmpty) {
//               return const Center(child: Text('Sin clases'));
//             }
//             return ListView(
//               padding: const EdgeInsets.symmetric(vertical: 8),
//               children: clases
//                   .map((c) => ProfesorClaseCard(clase: c, horario: horario))
//                   .toList(),
//             );
//           }),
//         ),
//       ),
//     );
//   }
// }

// lib/screens/profesor_horario_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/utils/campus.dart';
import '../core/utils/snack.dart';
import '../models/usuario.dart';
import '../services/amistad_service.dart';
import '../services/auth_service.dart';
import '../services/horario_service.dart';
import '../widgets/profesor_clase_card.dart';

enum VistaHorario { lista, lotes, horizontal }

class ProfesorHorarioScreen extends StatefulWidget {
  const ProfesorHorarioScreen({super.key});

  @override
  State<ProfesorHorarioScreen> createState() => _ProfesorHorarioScreenState();
}

class _ProfesorHorarioScreenState extends State<ProfesorHorarioScreen> {
  static const String _prefKey = 'vista_horario_profesor';
  VistaHorario _vistaActual = VistaHorario.lista;

  static const List<String> _dias = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];
  static const List<String> _diasCortos = [
    'Lun',
    'Mar',
    'Mié',
    'Jue',
    'Vie',
    'Sáb',
    'Dom',
  ];

  static const List<Color> _pastelPalette = [
    Color(0xFFFFD6E0),
    Color(0xFFC0E8F9),
    Color(0xFFFFE4C4),
    Color(0xFFD6CCF0),
    Color(0xFFFFF3B0),
    Color(0xFFB8E0D2),
    Color(0xFFF5C6AA),
    Color(0xFFD4F0C0),
    Color(0xFFF0C0E8),
    Color(0xFFE0D4C0),
  ];

  @override
  void initState() {
    super.initState();
    _cargarVistaPreferida();
  }

  Future<void> _cargarVistaPreferida() async {
    final prefs = await SharedPreferences.getInstance();
    final index = prefs.getInt(_prefKey);
    if (index != null && index < VistaHorario.values.length) {
      setState(() => _vistaActual = VistaHorario.values[index]);
    }
  }

  Future<void> _cambiarVista(VistaHorario nuevaVista) async {
    setState(() => _vistaActual = nuevaVista);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefKey, nuevaVista.index);
  }

  static Color _colorDeMateria(String materia) {
    var hash = 0;
    for (var i = 0; i < materia.length; i++) {
      hash = (hash * 31 + materia.codeUnitAt(i)) & 0x7fffffff;
    }
    return _pastelPalette[(hash * 7) % _pastelPalette.length];
  }

  void _mostrarInfoClase(
    BuildContext context,
    dynamic clase,
    HorarioService horario,
  ) {
    final materia = horario.materiaDeGrupo(clase.grupoId);
    final profe = horario.profesorDeGrupo(clase.grupoId);
    final grupo = horario.grupoDe(clase.grupoId);
    final pastelColor = _colorDeMateria(materia.nombre);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: pastelColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(materia.nombre)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Clave: ${materia.clave}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text('Grupo: ${clase.grupoId}'),
            const SizedBox(height: 8),
            Text('Salón: ${descripcionSalon(clase.salon)} (${clase.salon})'),
            const SizedBox(height: 8),
            Text('Carrera: ${grupo.carrera.nombre}'),
            const SizedBox(height: 8),
            Text('Semestre: ${grupo.semestre}º'),
            const SizedBox(height: 8),
            Text('Periodo: ${grupo.periodo}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profe = context.watch<AuthService>().actual!;
    final horario = context.read<HorarioService>();

    final clasesPorDia = <int, List<dynamic>>{};
    for (var dia = 1; dia <= 7; dia++) {
      final clases =
          horario
              .clasesDeProfesor(profe.id) // <-- Usa clasesDeProfesor
              .where((c) => c.diaSemana == dia)
              .toList()
            ..sort((a, b) => a.horaInicio.compareTo(b.horaInicio));
      if (clases.isNotEmpty) clasesPorDia[dia] = clases;
    }

    if (_vistaActual == VistaHorario.lotes) {
      return DefaultTabController(
        length: 7,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Mi horario'),
            actions: _buildAppBarActions(profe),
            bottom: TabBar(
              isScrollable: true,
              tabs: _diasCortos.map((d) => Tab(text: d)).toList(),
            ),
          ),
          body: clasesPorDia.isEmpty
              ? const Center(child: Text('Sin clases'))
              : _VistaLotes(
                  horario: horario,
                  clasesPorDia: clasesPorDia,
                  onTapClase: (c) => _mostrarInfoClase(context, c, horario),
                ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi horario'),
        actions: _buildAppBarActions(profe),
      ),
      body: clasesPorDia.isEmpty
          ? const Center(child: Text('Sin clases'))
          : _buildVistaActual(horario, clasesPorDia),
    );
  }

  List<Widget> _buildAppBarActions(dynamic profe) {
    return [
      PopupMenuButton<VistaHorario>(
        icon: const Icon(Icons.view_agenda),
        onSelected: _cambiarVista,
        itemBuilder: (context) => [
          const PopupMenuItem(
            value: VistaHorario.lista,
            child: Text('Vista en Lista'),
          ),
          const PopupMenuItem(
            value: VistaHorario.lotes,
            child: Text('Vista por Lotes'),
          ),
          const PopupMenuItem(
            value: VistaHorario.horizontal,
            child: Text('Vista Horizontal'),
          ),
        ],
      ),
      IconButton(
        icon: const Icon(Icons.share),
        tooltip: 'Compartir mi horario',
        onPressed: () {
          final codigo = context.read<AmistadService>().generarCodigo(profe.id);
          Snack.ok(context, 'Código de mi horario: $codigo');
        },
      ),
    ];
  }

  Widget _buildVistaActual(
    HorarioService horario,
    Map<int, List<dynamic>> clasesPorDia,
  ) {
    switch (_vistaActual) {
      case VistaHorario.lista:
        return _VistaLista(
          horario: horario,
          clasesPorDia: clasesPorDia,
          onTapClase: (c) => _mostrarInfoClase(context, c, horario),
        );
      case VistaHorario.horizontal:
        return _VistaHorizontal(
          horario: horario,
          clasesPorDia: clasesPorDia,
          onTapClase: (c) => _mostrarInfoClase(context, c, horario),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// VISTA 1: EN LISTA
// ─────────────────────────────────────────────────────────────────────────────
class _VistaLista extends StatelessWidget {
  final HorarioService horario;
  final Map<int, List<dynamic>> clasesPorDia;
  final Function(dynamic) onTapClase;

  const _VistaLista({
    required this.horario,
    required this.clasesPorDia,
    required this.onTapClase,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        for (var dia = 1; dia <= 7; dia++)
          if (clasesPorDia.containsKey(dia)) ...[
            _EncabezadoDia(texto: _ProfesorHorarioScreenState._dias[dia - 1]),
            for (final clase in clasesPorDia[dia]!)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                child: ProfesorClaseCard(
                  clase: clase,
                  horario: horario,
                  // Si tu ProfesorClaseCard no tiene onTap o color, puedes quitarlos.
                  // El original no los tenía, así que los dejo por si acaso.
                  // onTap: () => onTapClase(clase),
                  // color: _ProfesorHorarioScreenState._colorDeMateria(horario.materiaDeGrupo(clase.grupoId).nombre),
                ),
              ),
          ],
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// VISTA 2: POR LOTES
// ─────────────────────────────────────────────────────────────────────────────
class _VistaLotes extends StatelessWidget {
  final HorarioService horario;
  final Map<int, List<dynamic>> clasesPorDia;
  final Function(dynamic) onTapClase;

  const _VistaLotes({
    required this.horario,
    required this.clasesPorDia,
    required this.onTapClase,
  });

  @override
  Widget build(BuildContext context) {
    return TabBarView(
      children: List.generate(7, (i) {
        final dia = i + 1;
        final clases = clasesPorDia[dia] ?? [];
        if (clases.isEmpty) return const Center(child: Text('Sin clases'));

        return ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: clases.map((c) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: ProfesorClaseCard(
                clase: c,
                horario: horario,
                // onTap: () => onTapClase(c),
              ),
            );
          }).toList(),
        );
      }),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// VISTA 3: HORIZONTAL
// ─────────────────────────────────────────────────────────────────────────────
class _VistaHorizontal extends StatelessWidget {
  final HorarioService horario;
  final Map<int, List<dynamic>> clasesPorDia;
  final Function(dynamic) onTapClase;

  const _VistaHorizontal({
    required this.horario,
    required this.clasesPorDia,
    required this.onTapClase,
  });

  int _toMin(String s) {
    final p = s.split(':');
    return int.parse(p[0]) * 60 + int.parse(p[1]);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark ? Colors.grey[900]! : Colors.white;
    final headerColor = isDark ? Colors.grey[850]! : Colors.grey[200]!;
    final textColor = isDark ? Colors.white : Colors.black87;

    int minHora = 24 * 60;
    int maxHora = 0;
    for (final clases in clasesPorDia.values) {
      for (final c in clases) {
        final inicio = _toMin(c.horaInicio);
        final fin = _toMin(c.horaFin);
        if (inicio < minHora) minHora = inicio;
        if (fin > maxHora) maxHora = fin;
      }
    }
    if (minHora == 24 * 60 || maxHora == 0) {
      return const Center(child: Text('Sin clases'));
    }

    minHora = (minHora ~/ 60) * 60;
    maxHora = ((maxHora + 59) ~/ 60) * 60;

    final List<int> bloquesTiempo = [];
    for (int t = minHora; t < maxHora; t += 30) {
      bloquesTiempo.add(t);
    }

    const double anchoHora = 60;
    const double anchoDia = 140;
    const double altoBloque = 40;

    return SingleChildScrollView(
      scrollDirection: Axis.vertical,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(width: anchoHora, height: 40, color: headerColor),
                for (var i = 0; i < 7; i++)
                  Container(
                    width: anchoDia,
                    height: 40,
                    color: headerColor,
                    alignment: Alignment.center,
                    child: Text(
                      _ProfesorHorarioScreenState._diasCortos[i],
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                  ),
              ],
            ),
            Stack(
              children: [
                Column(
                  children: bloquesTiempo.map((t) {
                    final horaStr =
                        '${(t ~/ 60).toString().padLeft(2, '0')}:${(t % 60).toString().padLeft(2, '0')}';
                    return Row(
                      children: [
                        Container(
                          width: anchoHora,
                          height: altoBloque,
                          color: baseColor,
                          alignment: Alignment.center,
                          child: Text(
                            horaStr,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: t % 60 == 0
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: t % 60 == 0
                                  ? textColor
                                  : textColor.withOpacity(0.5),
                            ),
                          ),
                        ),
                        for (var i = 0; i < 7; i++)
                          Container(
                            width: anchoDia,
                            height: altoBloque,
                            color: baseColor,
                          ),
                      ],
                    );
                  }).toList(),
                ),
                for (var dia = 1; dia <= 7; dia++)
                  if (clasesPorDia.containsKey(dia))
                    for (final clase in clasesPorDia[dia]!)
                      _buildTarjeta(
                        context,
                        clase,
                        dia,
                        minHora,
                        anchoHora,
                        anchoDia,
                        altoBloque,
                        isDark,
                      ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTarjeta(
    BuildContext context,
    dynamic clase,
    int dia,
    int minHora,
    double anchoHora,
    double anchoDia,
    double altoBloque,
    bool isDark,
  ) {
    final inicio = _toMin(clase.horaInicio);
    final fin = _toMin(clase.horaFin);
    final duracion = fin - inicio;

    final offsetY = ((inicio - minHora) / 30.0) * altoBloque;
    final altura = (duracion / 30.0) * altoBloque;
    final offsetX = anchoHora + ((dia - 1) * anchoDia);

    final nombre = horario.materiaDeGrupo(clase.grupoId).nombre;
    final pastel = _ProfesorHorarioScreenState._colorDeMateria(nombre);

    final bgColor = isDark ? Color.lerp(Colors.black, pastel, 0.15)! : pastel;
    final txtColor = isDark ? pastel : Colors.black87;

    return Positioned(
      left: offsetX + 2,
      top: offsetY + 2,
      width: anchoDia - 4,
      height: altura - 4,
      child: GestureDetector(
        onTap: () => onTapClase(clase),
        child: Container(
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(8),
            border: isDark
                ? Border.all(color: pastel.withOpacity(0.6), width: 1.5)
                : null,
          ),
          padding: const EdgeInsets.all(6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                nombre,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  height: 1.1,
                  color: txtColor,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (altura > 50) ...[
                const SizedBox(height: 4),
                Text(
                  clase.salon,
                  style: TextStyle(
                    fontSize: 9,
                    color: isDark ? pastel.withOpacity(0.8) : Colors.black54,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EncabezadoDia extends StatelessWidget {
  const _EncabezadoDia({required this.texto});
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        texto,
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
  }
}
