// lib/main.dart
import 'package:flutter/material.dart';
  
import 'package:provider/provider.dart';

import 'app.dart';
import 'core/theme/theme_controller.dart';
import 'data/seed_data.dart';
import 'services/amistad_service.dart';
import 'services/auth_service.dart';
import 'services/cita_service.dart';
import 'services/disponibilidad_service.dart'; // ← faltaba
import 'services/equipo_service.dart';
import 'services/horario_service.dart';
import 'services/notificacion_service.dart';
import 'services/recordatorio_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Validación temprana de invariantes del seed (boletas de 10 dígitos, etc.)
  SeedData.validarTodo();

  final themeCtrl = ThemeController();
  final auth = AuthService();
  final disp = DisponibilidadService(); // ← instancia única
  final notificaciones = NotificacionService();
  final equipos = EquipoService();
  final recordatorios = RecordatorioService();

  await Future.wait([
    themeCtrl.init(),
    auth.init(),
    disp.init(), // ← carga persistencia del profesor
    notificaciones.init(),
    equipos.init(),
    recordatorios.init(),
  ]);
  final citas = CitaService(
    notificaciones: notificaciones,
    equipos: equipos,
    recordatorios: recordatorios,
  );
  await citas.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: themeCtrl),
        ChangeNotifierProvider.value(value: auth),
        ChangeNotifierProvider.value(value: disp), // ← registrado con init()
        ChangeNotifierProvider.value(value: notificaciones),
        ChangeNotifierProvider.value(value: equipos),
        Provider.value(value: recordatorios),
        ChangeNotifierProvider.value(value: citas),
        ChangeNotifierProvider(create: (_) => AmistadService()),
        Provider(create: (_) => HorarioService()),
      ],
      child: const KronoApp(),
    ),
  );
}
