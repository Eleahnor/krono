import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:intl/date_symbol_data_local.dart';
import 'package:escomeet/data/local/local_store.dart';
import 'package:escomeet/data/local/secure_store.dart';
import 'package:escomeet/data/providers.dart';
import 'package:escomeet/data/seed/seed_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Overrides de infraestructura en memoria para pruebas (sin SQLite, sin
/// almacenamiento seguro ni notificaciones reales).
Future<List<Override>> overridesDePrueba({DateTime? ahora}) async {
  await initializeDateFormatting('es_MX');
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final local = MemoryLocalStore();
  await SeedData.cargarSiHaceFalta(local, ahora: ahora);
  return [
    localStoreProvider.overrideWithValue(local),
    sharedPrefsProvider.overrideWithValue(prefs),
    secureStoreProvider.overrideWithValue(MemorySecureStore()),
    if (ahora != null) relojProvider.overrideWithValue(() => ahora),
  ];
}
