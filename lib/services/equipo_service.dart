import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/seed_data.dart';
import '../models/equipo.dart';
import '../models/grupo.dart';
import '../models/usuario.dart';

class EquipoService extends ChangeNotifier {
  static const _storageKey = 'krono_equipos_v1';
  final List<Equipo> _equipos = [];

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_storageKey);
    if (stored == null) return;
    final decoded = jsonDecode(stored) as List;
    _equipos
      ..clear()
      ..addAll(
        decoded.map((value) => Equipo.fromMap(value as Map<String, dynamic>)),
      );
  }

  List<Equipo> deAlumno(String alumnoId) =>
      _equipos
          .where((equipo) => equipo.integrantesIds.contains(alumnoId))
          .toList()
        ..sort((a, b) => a.nombre.compareTo(b.nombre));

  Equipo? porId(String id) {
    for (final equipo in _equipos) {
      if (equipo.id == id) return equipo;
    }
    return null;
  }

  List<Grupo> gruposCompartidos(
    Iterable<String> integranteIds,
    String materiaId,
  ) {
    final miembros = integranteIds.toSet();
    if (miembros.isEmpty) return [];
    return SeedData.grupos.where((grupo) {
      if (grupo.materiaId != materiaId) return false;
      return miembros.every(
        (id) => (SeedData.inscripciones[id] ?? const []).contains(grupo.id),
      );
    }).toList();
  }

  List<String> materiasCompartidas(Iterable<String> integranteIds) {
    final integrantes = integranteIds.toSet();
    return SeedData.materias
        .where(
          (materia) => gruposCompartidos(integrantes, materia.id).isNotEmpty,
        )
        .map((materia) => materia.id)
        .toList();
  }

  String? crear({
    required String nombre,
    required String materiaId,
    required String liderId,
    required List<String> integrantesIds,
  }) {
    final miembros = {...integrantesIds, liderId}.toList();
    if (nombre.trim().isEmpty) return 'Escribe un nombre para el equipo.';
    if (miembros.length < 2) {
      return 'Agrega al menos otro alumno para crear el equipo.';
    }
    for (final id in miembros) {
      final usuario = SeedData.usuarios.where((u) => u.id == id);
      if (usuario.isEmpty || usuario.first.rol != Rol.alumno) {
        return 'Todos los integrantes deben ser alumnos registrados.';
      }
    }
    if (gruposCompartidos(miembros, materiaId).isEmpty) {
      return 'El equipo necesita un grupo en común de esa materia.';
    }

    _equipos.add(
      Equipo(
        id: 'EQ${DateTime.now().microsecondsSinceEpoch}',
        nombre: nombre.trim(),
        materiaId: materiaId,
        liderId: liderId,
        integrantesIds: miembros,
      ),
    );
    _guardar();
    notifyListeners();
    return null;
  }

  Future<void> _guardar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(_equipos.map((equipo) => equipo.toMap()).toList()),
      );
    } catch (error, stackTrace) {
      debugPrint('No se pudieron guardar los equipos: $error\n$stackTrace');
    }
  }
}
