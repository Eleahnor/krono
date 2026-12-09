import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/env.dart';
import 'core/errors/error_handler.dart';
import 'data/local/local_store.dart';
import 'data/local/secure_store.dart';
import 'data/providers.dart';
import 'data/seed/seed_data.dart';
import 'domain/models/social.dart';
import 'features/auth/viewmodels/sesion_viewmodel.dart';
import 'services/recordatorio_service.dart';

/// Punto de entrada: ensambla la infraestructura (capa Data) y la inyecta en
/// Riverpod antes de mostrar la UI (sesiones F21 y F17).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorHandler.registrar();

  Intl.defaultLocale = 'es_MX';
  await initializeDateFormatting('es_MX');

  const secure = FlutterSecureStore();
  final local = await SqliteLocalStore.abrir();
  final prefs = await SharedPreferences.getInstance();

  // Backend opcional: sin llaves la app funciona en modo demostración.
  SupabaseClient? cliente;
  if (Env.backendConfigurado) {
    await Supabase.initialize(
      url: Env.supabaseUrl,
      publishableKey: Env.supabaseKey,
      authOptions: const FlutterAuthClientOptions(
        localStorage: SupabaseSecureLocalStorage(secure),
      ),
    );
    cliente = Supabase.instance.client;
  } else {
    await SeedData.cargarSiHaceFalta(local);
  }

  final recordatorios = RecordatorioService();
  Recordatorios servicioRecordatorios = recordatorios;
  try {
    await recordatorios.init();
  } catch (e) {
    debugPrint('Notificaciones locales no disponibles: $e');
    servicioRecordatorios = const RecordatoriosNoop();
  }

  final container = ProviderContainer(
    overrides: [
      localStoreProvider.overrideWithValue(local),
      sharedPrefsProvider.overrideWithValue(prefs),
      secureStoreProvider.overrideWithValue(secure),
      supabaseClientProvider.overrideWithValue(cliente),
      recordatoriosProvider.overrideWithValue(servicioRecordatorios),
    ],
    // Evita reintentos automáticos silenciosos: los errores se muestran.
    retry: (_, _) => null,
  );

  // Un recordatorio que se dispara con la app abierta también queda en la
  // bandeja interna de notificaciones.
  recordatorios.alDisparar = (cita, detalle, minutos) {
    final yo = container.read(sesionProvider).value;
    if (yo == null) return;
    unawaited(Future(() async {
      await container.read(notificacionRepoProvider).guardar(Notificacion(
            id: 'REC_${cita.id}_${minutos}_${yo.id}',
            usuarioId: yo.id,
            citaId: cita.id,
            titulo: 'Recordatorio de cita',
            mensaje: detalle,
            creadaEn: DateTime.now(),
          ));
      container.read(versionDatosProvider.notifier).incrementar();
    }));
  };

  runApp(UncontrolledProviderScope(container: container, child: const EscomeetApp()));
}
