import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthChangeEvent;

import '../../../data/providers.dart';
import '../../../domain/models/usuario.dart';
import '../../../domain/repositories/repositorios.dart';

/// Usuario autenticado (o `null`). Es el estado global de sesión (RF-05).
final sesionProvider = AsyncNotifierProvider<SesionViewModel, Usuario?>(SesionViewModel.new);

/// Usuario actual cuando ya se sabe que hay sesión.
final usuarioActualProvider = Provider<Usuario>((ref) {
  final u = ref.watch(sesionProvider).value;
  if (u == null) throw StateError('No hay sesión activa');
  return u;
});

class SesionViewModel extends AsyncNotifier<Usuario?> {
  AuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  Future<Usuario?> build() async {
    _escucharOAuth();
    final usuario = await ref.read(authRepositoryProvider).restaurarSesion();
    if (usuario != null) _alIniciar();
    return usuario;
  }

  /// Los errores se propagan a la vista de login, que los muestra; el estado
  /// global solo cambia cuando el inicio de sesión fue exitoso.
  Future<void> iniciarSesion(String identificador, String password) async {
    final usuario = await _repo.iniciarSesion(identificador, password);
    state = AsyncData(usuario);
    _alIniciar();
  }

  Future<void> registrar(DatosRegistro datos) async {
    final usuario = await _repo.registrar(datos);
    state = AsyncData(usuario);
    _alIniciar();
  }

  Future<void> recuperarPassword(String correo) => _repo.recuperarPassword(correo);

  Future<void> reenviarConfirmacion(String correo) => _repo.reenviarConfirmacion(correo);

  Future<void> iniciarConGoogle() => _repo.iniciarConGoogle();

  Future<void> cerrarSesion() async {
    await ref.read(recordatoriosProvider).cancelarTodo();
    await ref.read(syncServiceProvider)?.detener();
    await _repo.cerrarSesion();
    state = const AsyncData(null);
  }

  /// RF-04: guarda los cambios del perfil del usuario actual.
  Future<void> actualizarPerfil(Usuario usuario) async {
    await ref.read(usuarioRepoProvider).guardar(usuario);
    state = AsyncData(usuario);
    ref.read(versionDatosProvider.notifier).incrementar();
  }

  void _alIniciar() => ref.read(syncServiceProvider)?.iniciar();

  /// Con Supabase, el inicio con Google regresa por deep link: al detectar la
  /// nueva sesión se carga el perfil.
  void _escucharOAuth() {
    final client = ref.read(supabaseClientProvider);
    if (client == null) return;
    final sub = client.auth.onAuthStateChange.listen((evento) async {
      if (evento.event == AuthChangeEvent.signedIn && state.value == null) {
        final usuario = await _repo.restaurarSesion();
        if (usuario != null && ref.mounted) {
          state = AsyncData(usuario);
          _alIniciar();
        }
      }
    });
    ref.onDispose(sub.cancel);
  }
}

/// Modo de tema claro/oscuro persistente (RF-04, RNF-05).
final temaProvider = NotifierProvider<TemaViewModel, ThemeMode>(TemaViewModel.new);

class TemaViewModel extends Notifier<ThemeMode> {
  static const _clave = 'escomeet_theme_mode';

  @override
  ThemeMode build() {
    final guardado = ref.read(sharedPrefsProvider).getString(_clave);
    return ThemeMode.values.where((m) => m.name == guardado).firstOrNull ?? ThemeMode.system;
  }

  Future<void> cambiar(ThemeMode modo) async {
    state = modo;
    await ref.read(sharedPrefsProvider).setString(_clave, modo.name);
  }
}
