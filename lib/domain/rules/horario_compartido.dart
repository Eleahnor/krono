import 'dart:convert';

import 'package:archive/archive.dart';

import '../../core/errors/app_exception.dart';
import '../models/catalogo.dart';

/// Sesión semanal dentro de un horario compartido.
typedef SesionCompartida = ({int dia, String inicio, String fin, String salon, bool laboratorio});

/// Grupo (materia + clave) de un horario compartido por QR (RF-08).
class GrupoCompartido {
  final String grupoId;
  final String clave;
  final String materia;
  final String periodo;
  final String? profesorId;
  final String? profesorNombre;
  final List<SesionCompartida> sesiones;

  const GrupoCompartido({
    required this.grupoId,
    required this.clave,
    required this.materia,
    required this.periodo,
    required this.sesiones,
    this.profesorId,
    this.profesorNombre,
  });
}

/// Horario que un usuario comparte con un QR para que otro lo precargue.
class HorarioCompartido {
  final String autor;
  final List<GrupoCompartido> grupos;

  const HorarioCompartido({required this.autor, required this.grupos});
}

/// Resultado de leer un QR desde "Importar horario".
sealed class LecturaQrHorario {
  const LecturaQrHorario();
}

class QrHorarioEscomeet extends LecturaQrHorario {
  final HorarioCompartido horario;
  const QrHorarioEscomeet(this.horario);
}

/// Un enlace (p. ej. el QR del comprobante del SAES).
class QrEnlaceExterno extends LecturaQrHorario {
  final String url;
  const QrEnlaceExterno(this.url);
}

class QrDesconocido extends LecturaQrHorario {
  const QrDesconocido();
}

/// Formato del QR de horario (RF-08):
/// `escomeet:horario:1:` + JSON comprimido con zlib en base64url.
///
/// Lleva lo necesario para reconstruir el horario aunque el grupo no esté en
/// la caché de quien escanea (sin conexión o modo demostración): clave,
/// materia, periodo, profesor y sesiones. No lleva datos de contacto.
class HorarioQr {
  const HorarioQr._();

  static const prefijo = 'escomeet:horario:1:';

  /// Límite práctico para que un teléfono lea el QR en pantalla.
  static const maxCaracteres = 1800;

  static HorarioCompartido desdeClases(String autor, List<ClaseVista> clases) {
    final porGrupo = <String, List<ClaseVista>>{};
    for (final c in clases) {
      porGrupo.putIfAbsent(c.grupo.id, () => []).add(c);
    }
    return HorarioCompartido(
      autor: autor,
      grupos: [
        for (final sesiones in porGrupo.values)
          GrupoCompartido(
            grupoId: sesiones.first.grupo.id,
            clave: sesiones.first.grupo.clave,
            materia: sesiones.first.materia.nombre,
            periodo: sesiones.first.grupo.periodo,
            profesorId: sesiones.first.profesor?.id,
            profesorNombre: sesiones.first.profesor?.nombreMostrar,
            sesiones: [
              for (final s in sesiones)
                (
                  dia: s.clase.diaSemana,
                  inicio: s.clase.horaInicio,
                  fin: s.clase.horaFin,
                  salon: s.clase.salon,
                  laboratorio: s.clase.esLaboratorio,
                ),
            ],
          ),
      ],
    );
  }

  static String codificar(HorarioCompartido h) {
    final json = {
      'a': h.autor,
      'g': [
        for (final g in h.grupos)
          {
            'i': g.grupoId,
            'c': g.clave,
            'm': g.materia,
            'p': g.periodo,
            if (g.profesorId != null) 'r': g.profesorId,
            if (g.profesorNombre != null) 'n': g.profesorNombre,
            's': [
              for (final s in g.sesiones) [s.dia, s.inicio, s.fin, s.salon, if (s.laboratorio) 1],
            ],
          },
      ],
    };
    final comprimido = const ZLibEncoder().encodeBytes(utf8.encode(jsonEncode(json)), level: 9);
    return '$prefijo${base64Url.encode(comprimido).replaceAll('=', '')}';
  }

  static LecturaQrHorario leer(String contenido) {
    final texto = contenido.trim();
    if (texto.startsWith(prefijo)) return QrHorarioEscomeet(_decodificar(texto.substring(prefijo.length)));
    if (RegExp(r'^https?://', caseSensitive: false).hasMatch(texto)) return QrEnlaceExterno(texto);
    return const QrDesconocido();
  }

  static HorarioCompartido _decodificar(String datos) {
    try {
      final relleno = datos.padRight((datos.length + 3) ~/ 4 * 4, '=');
      final json = jsonDecode(utf8.decode(const ZLibDecoder().decodeBytes(base64Url.decode(relleno))))
          as Map<String, dynamic>;
      return HorarioCompartido(
        autor: (json['a'] as String?) ?? 'Un compañero',
        grupos: [
          for (final g in (json['g'] as List).cast<Map<String, dynamic>>())
            GrupoCompartido(
              grupoId: g['i'] as String,
              clave: (g['c'] as String).toUpperCase(),
              materia: g['m'] as String,
              periodo: (g['p'] as String?) ?? '',
              profesorId: g['r'] as String?,
              profesorNombre: g['n'] as String?,
              sesiones: [
                for (final s in (g['s'] as List).cast<List<dynamic>>())
                  (
                    dia: (s[0] as num).toInt(),
                    inicio: s[1] as String,
                    fin: s[2] as String,
                    salon: s[3] as String,
                    laboratorio: s.length > 4,
                  ),
              ],
            ),
        ],
      );
    } catch (_) {
      throw const AppException('El QR de horario está incompleto o dañado. Pide que lo vuelvan a mostrar.');
    }
  }
}
