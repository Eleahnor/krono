import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SupabaseClient;

import '../domain/models/academico.dart';
import '../domain/models/catalogo.dart';
import '../domain/models/social.dart';
import '../domain/models/trabajo_terminal.dart';
import '../domain/models/usuario.dart';
import '../domain/models/curricular.dart';
import '../domain/repositories/repositorios.dart';
import '../services/recordatorio_service.dart';
import 'local/local_store.dart';
import 'local/secure_store.dart';
import 'remote/remote_data_source.dart';
import 'repositories/auth_repository_impl.dart';
import 'repositories/repositorios_impl.dart';
import 'sync/sync_service.dart';

// =============================================================================
// Inyección de dependencias (sesión F21 + Riverpod F17/F18).
// Los valores de infraestructura se sobrescriben en `main.dart` (y en las
// pruebas con implementaciones en memoria).
// =============================================================================

final localStoreProvider = Provider<LocalStore>(
  (ref) =>
      throw UnimplementedError('localStoreProvider se configura en main()'),
);

final sharedPrefsProvider = Provider<SharedPreferences>(
  (ref) =>
      throw UnimplementedError('sharedPrefsProvider se configura en main()'),
);

final secureStoreProvider = Provider<SecureStore>(
  (ref) => const FlutterSecureStore(),
);

/// Cliente de Supabase; `null` en modo demostración.
final supabaseClientProvider = Provider<SupabaseClient?>((ref) => null);

final remoteProvider = Provider<RemoteDataSource?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client == null ? null : SupabaseRemoteDataSource(client);
});

/// Reloj inyectable para pruebas deterministas.
final relojProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final recordatoriosProvider = Provider<Recordatorios>(
  (ref) => const RecordatoriosNoop(),
);

/// Se incrementa cada vez que cambia la caché (sincronización o escritura);
/// los ViewModels lo observan para recargar.
final versionDatosProvider = NotifierProvider<VersionDatos, int>(
  VersionDatos.new,
);

class VersionDatos extends Notifier<int> {
  @override
  int build() => 0;

  void incrementar() => state++;
}

// ----------------------------------------------------------------- repositorios
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  final local = ref.watch(localStoreProvider);
  return client == null
      ? LocalAuthRepository(local, ref.watch(secureStoreProvider))
      : SupabaseAuthRepository(client, local);
});

Provider<Repositorio<T>> _repo<T>(Coleccion<T> col) => Provider<Repositorio<T>>(
  (ref) => RepositorioOfflineFirst<T>(
    ref.watch(localStoreProvider),
    ref.watch(remoteProvider),
    col,
  ),
);

final usuarioRepoProvider = _repo<Usuario>(Coleccion.perfiles);
final materiaRepoProvider = _repo<Materia>(Coleccion.materias);
final grupoRepoProvider = _repo<Grupo>(Coleccion.grupos);
final claseRepoProvider = _repo<ClaseHorario>(Coleccion.clases);
final inscripcionRepoProvider = _repo<Inscripcion>(Coleccion.inscripciones);
final franjaRepoProvider = _repo<Franja>(Coleccion.franjas);
final notificacionRepoProvider = _repo<Notificacion>(Coleccion.notificaciones);
final amistadRepoProvider = _repo<Amistad>(Coleccion.amistades);
final equipoRepoProvider = _repo<Equipo>(Coleccion.equipos);
final ttRepoProvider = _repo<TrabajoTerminal>(Coleccion.trabajosTerminales);
final edificioRepoProvider = _repo<Edificio>(Coleccion.edificios);
final alertaRepoProvider = _repo<AlertaPersonalizada>(Coleccion.alertas);
final listaGrupoRepoProvider = _repo<AlumnoLista>(Coleccion.listasGrupo);

final citaRepositoryProvider = Provider<CitaRepository>(
  (ref) => CitaRepositoryImpl(
    ref.watch(localStoreProvider),
    ref.watch(remoteProvider),
  ),
);

/// Catálogo público de carreras para el registro.
final carrerasRegistroProvider = FutureProvider<List<CarreraAcademica>>((
  ref,
) async {
  final client = ref.watch(supabaseClientProvider);

  if (client == null) {
    return ref.watch(carrerasProvider.future);
  }

  final filas = await client.from('carreras').select().order('nombre');

  return filas.map(CarreraAcademica.fromJson).toList();
});

/// Planes activos disponibles antes de iniciar sesión.
final planesRegistroProvider = FutureProvider<List<PlanEstudio>>((ref) async {
  final client = ref.watch(supabaseClientProvider);

  if (client == null) {
    final planes = await ref.watch(planesEstudioProvider.future);
    return planes.where((p) => p.activo).toList();
  }

  final filas = await client
      .from('planes_estudio')
      .select()
      .eq('activo', true)
      .order('anio');

  return filas.map(PlanEstudio.fromJson).toList();
});

final carrerasProvider = FutureProvider<List<CarreraAcademica>>((ref) async {
  ref.watch(versionDatosProvider);

  final filas = await ref.watch(localStoreProvider).todos(Tablas.carreras);

  return filas.map(CarreraAcademica.fromJson).toList();
});

final planesEstudioProvider = FutureProvider<List<PlanEstudio>>((ref) async {
  ref.watch(versionDatosProvider);

  final filas = await ref.watch(localStoreProvider).todos(Tablas.planesEstudio);

  return filas.map(PlanEstudio.fromJson).toList();
});

final planMateriasProvider = FutureProvider<List<PlanMateria>>((ref) async {
  ref.watch(versionDatosProvider);

  final filas = await ref.watch(localStoreProvider).todos(Tablas.planMaterias);

  return filas.map(PlanMateria.fromJson).toList();
});

final trayectoriasOptativasProvider = FutureProvider<List<TrayectoriaOptativa>>(
  (ref) async {
    ref.watch(versionDatosProvider);

    final filas = await ref
        .watch(localStoreProvider)
        .todos(Tablas.trayectoriasOptativas);

    return filas.map(TrayectoriaOptativa.fromJson).toList();
  },
);

final trayectoriaMateriasProvider = FutureProvider<List<TrayectoriaMateria>>((
  ref,
) async {
  ref.watch(versionDatosProvider);

  final filas = await ref
      .watch(localStoreProvider)
      .todos(Tablas.trayectoriaMaterias);

  return filas.map(TrayectoriaMateria.fromJson).toList();
});
final syncServiceProvider = Provider<SyncService?>((ref) {
  final remote = ref.watch(remoteProvider);
  if (remote == null) return null;
  final sync = SyncService(
    ref.watch(localStoreProvider),
    remote,
    () => ref.read(versionDatosProvider.notifier).incrementar(),
  );
  ref.onDispose(sync.detener);
  return sync;
});

// ----------------------------------------------------------------- catálogo
/// Datos académicos y de comunidad ya relacionados (solo lectura).
final catalogoProvider = FutureProvider<Catalogo>((ref) async {
  ref.watch(versionDatosProvider);
  final r = await Future.wait<List<Object>>([
    ref.read(usuarioRepoProvider).todos(),
    ref.read(materiaRepoProvider).todos(),
    ref.read(grupoRepoProvider).todos(),
    ref.read(claseRepoProvider).todos(),
    ref.read(inscripcionRepoProvider).todos(),
    ref.read(franjaRepoProvider).todos(),
    ref.read(ttRepoProvider).todos(),
    ref.read(edificioRepoProvider).todos(),
    ref.read(amistadRepoProvider).todos(),
    ref.read(equipoRepoProvider).todos(),
    ref.read(listaGrupoRepoProvider).todos(),
  ]);
  return Catalogo(
    usuarios: r[0].cast<Usuario>(),
    materias: r[1].cast<Materia>()
      ..sort((a, b) => a.nombre.compareTo(b.nombre)),
    grupos: r[2].cast<Grupo>(),
    clases: r[3].cast<ClaseHorario>(),
    inscripciones: r[4].cast<Inscripcion>(),
    franjas: r[5].cast<Franja>(),
    trabajosTerminales: r[6].cast<TrabajoTerminal>(),
    edificios: r[7].cast<Edificio>(),
    amistades: r[8].cast<Amistad>(),
    equipos: r[9].cast<Equipo>(),
    listas: r[10].cast<AlumnoLista>(),
  );
});
