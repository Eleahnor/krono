import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../../core/errors/app_exception.dart';
import '../local/local_store.dart';
import '../remote/remote_data_source.dart';
import '../repositories/repositorios_impl.dart';
import '../../domain/models/curricular.dart';

/// Sincroniza la caché local con el backend (RF-22, RNF-15).
///
/// 1. Al iniciar sesión y al recuperar la conexión sube los cambios
///    pendientes y descarga lo más reciente (RLS filtra lo permitido).
/// 2. Escucha Supabase Realtime para refrescar citas y notificaciones en
///    cuanto cambian.
class SyncService {
  final LocalStore _local;
  final RemoteDataSource _remote;
  final VoidCallback _alCambiar;
  final Stream<List<ConnectivityResult>> _conectividad;

  StreamSubscription<List<ConnectivityResult>>? _subConexion;
  StreamSubscription<String>? _subRealtime;
  bool _enCurso = false;

  SyncService(
    this._local,
    this._remote,
    this._alCambiar, {
    Stream<List<ConnectivityResult>>? conectividad,
  }) : _conectividad = conectividad ?? Connectivity().onConnectivityChanged;

  static const tablasRealtime = [
    Tablas.citas,
    Tablas.notificaciones,
    Tablas.franjas,
    Tablas.perfiles,
  ];

  void iniciar() {
    _subConexion ??= _conectividad.listen((r) {
      if (!r.contains(ConnectivityResult.none)) unawaited(sincronizar());
    });
    _subRealtime ??= _remote
        .cambios(tablasRealtime)
        .listen(
          (tabla) => unawaited(_descargar([tabla])),
          onError: (Object e) => debugPrint('Realtime: $e'),
        );
    unawaited(sincronizar());
  }

  Future<void> sincronizar() async {
    if (_enCurso) return;
    _enCurso = true;
    try {
      await _subirPendientes();
      await _descargar(Tablas.todas);
    } catch (e) {
      debugPrint('Sincronización pospuesta: $e');
    } finally {
      _enCurso = false;
    }
  }

  Future<void> _subirPendientes() async {
    for (final cambio in await _local.pendientes()) {
      try {
        if (cambio.eliminado) {
          await _remote.eliminar(cambio.coleccion, cambio.id);
        } else {
          await _remote.upsert(cambio.coleccion, cambio.datos!);
        }
        await _local.marcarSincronizado(cambio.coleccion, cambio.id);
      } on AppException catch (e) {
        // El servidor lo rechazó (p. ej. RLS): se descarta para no reintentar
        // indefinidamente; la descarga posterior restaura el valor real.
        debugPrint('Cambio rechazado ${cambio.coleccion}/${cambio.id}: $e');
        await _local.marcarSincronizado(cambio.coleccion, cambio.id);
      }
    }
  }

  /// Una tabla que falla (p. ej. aún no existe en el servidor) no impide
  /// descargar las demás (RNF-10).
  Future<void> _descargar(List<String> tablas) async {
    try {
      for (final tabla in tablas) {
        try {
          final filas = await _remote.obtener(tabla);

          final registros = <String, Map<String, dynamic>>{};

          for (final fila in filas) {
            final String id;

            if (tabla == Tablas.trayectoriaMaterias) {
              id = TrayectoriaMateria.fromJson(fila).id;
            } else {
              id = fila['id'] as String;
            }

            registros[id] = fila;
          }

          await _local.reemplazarDesdeServidor(tabla, registros);
        } on AppException catch (e) {
          debugPrint('No se descargó $tabla: $e');
        }
      }
    } finally {
      _alCambiar();
    }
  }

  /// RNF-11: liberar suscripciones al cerrar sesión.
  Future<void> detener() async {
    await _subConexion?.cancel();
    await _subRealtime?.cancel();
    _subConexion = null;
    _subRealtime = null;
  }
}
