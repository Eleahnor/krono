# Estado de ESCOMeet frente a `Requerimientos.pdf`

Rama: `feature/requerimientos-mvvm` · Fecha: 8 de diciembre de 2026

Leyenda: ✅ implementado y probado (pruebas automáticas o análisis estático) ·
🟡 implementado parcialmente o sin probar contra el backend real · ⬜ pendiente.

**Verificación realizada:** `flutter analyze` sin errores ni warnings, 41 pruebas
automáticas en verde, APK de debug compilado y recorrido manual en el emulador
(API 37): login, Inicio de alumno y profesor, solicitud de cita, detalle,
encuesta de cierre, croquis, horario en cuadrícula, perfil y modo oscuro. El
esquema de Supabase se probó con PostgreSQL 15/16 + PostgREST locales (115
pruebas, incluida la de 12 reservas simultáneas de la misma franja: solo una
se guarda). No se probó contra un proyecto Supabase real.

**Nombre:** la app se llama **ESCOMeet** (antes Krono): nombre visible, paquete
Dart `escomeet`, `applicationId` `mx.ipn.escom.escomeet`, ícono adaptable con
versión monocromática (Android 13+) y logotipo en `assets/branding/`.

## 1. Punto de partida (rama `main`)

| Aspecto | Antes | Problema frente a los requerimientos |
|---|---|---|
| Gestión de estado | `provider` + `ChangeNotifier` "services" | RNF-15 pide Riverpod o Bloc/Cubit; los services mezclaban estado, reglas y persistencia (RNF-12). |
| Datos | Listas fijas en `seed_data.dart` + JSON en SharedPreferences | Sin backend (RNF-15), sin caché SQLite/Hive (RF-22); amistades y perfil no persistían. |
| Autenticación | Contraseña fija `escomeet123`, sin registro ni recuperación | RF-01, RF-05, RNF-07. El login mostraba una cuenta demo (`P001`) que no existía. |
| Navegación | Grid de accesos con `Navigator.push` | Faltaba la barra inferior de 4 destinos (RF-29). |
| Citas | Fecha/hora libre, motivo libre, sin franjas | Sin franjas por día ni anticipación (RF-16, RN-08), sin propósito ni contexto (RF-17, RF-18), sin estados Reagendada/Finalizada, encuesta ni QR (RF-20, RF-24, RF-25), sin búsqueda ni filtros (RF-28). |
| Validaciones | Boleta de 10 dígitos genérica | RN-01 a RN-05 no se validaban (las boletas demo tenían clave `00`). |
| Tema | Colores fijos en las vistas, `withOpacity` deprecado | Lineamiento "tema único sin colores fijos". |
| Módulos ausentes | — | TT y CATT, buscador de profesores, croquis, moderación, perfil con foto. |
| Pruebas | 2 de 3 archivos comentados (fallaban al cargar) | — |

## 2. Reglas de negocio

| Regla | Estado | Dónde |
|---|---|---|
| RN-01 Boleta regular | ✅ | `core/utils/validadores.dart`, `test/validadores_test.dart` |
| RN-02 Boleta de movilidad | ✅ | Formato supuesto `DAE63` + 1 carácter + 4 dígitos hasta tener muestras reales |
| RN-03 No. de empleado | ✅ | |
| RN-04 Correos | ✅ | Formato y dominio; unicidad en perfil/registro y en BD (índices únicos). Verificación por enlace obligatoria: el perfil se crea hasta confirmar el correo. Profesor solo con `@ipn.mx`, validado en la app y en el servidor |
| RN-05 Grupos | ✅ | Validación + coherencia letra/carrera en datos demo |
| RN-06 Integración de TT | ✅ | `domain/rules/reglas_tt.dart` (completo para CATT, parcial para alta manual) |
| RN-07 Cuotas por semestre | ✅ | Avance en detalle de TT; se bloquea la 6.ª cita de seguimiento |
| RN-08 Anticipación y 180 días | ✅ | Configurable por profesor; aplica a solicitar, cancelar y reagendar |
| RN-09 Cierre mutuo | ✅ | Finalizada solo con encuesta de ambas partes |
| RN-10 Sin calificaciones | ✅ | No existe ningún dato de calificaciones |

## 3. Requerimientos funcionales

| RF | Prioridad | Estado | Notas |
|---|---|---|---|
| RF-01 Registro e inicio de sesión | E | ✅ | Boleta, No. de empleado o correo; validación en tiempo real |
| RF-02 Google (OAuth) | I | 🟡 | Código y deep link listos; requiere habilitar Google en Supabase y probar |
| RF-03 Registro por QR de credencial | I | 🟡 | Escanea y extrae la boleta si viene en el QR; no guarda la URL. El nombre e inscripción requieren consultar la página del QR (fuera de alcance) |
| RF-04 Perfil y preferencias | E | ✅ | Foto (cámara/galería), situación laboral ocultable, tema persistente, cubículo y estado del profesor. Con backend la foto queda solo en el dispositivo (falta Supabase Storage) |
| RF-05 Sesión y recuperación | E | ✅ | Token en `flutter_secure_storage`; JWT real con Supabase; cierre con confirmación; recuperación por correo (en demo no se envía) |
| RF-06 Multi-rol | E | ✅ | Alumno, Profesor, Director externo, CATT y Moderador; funciones del profesor derivadas (docente, tutor, director, sinodal, seguimiento) |
| RF-07 Captura de horario | E | ✅ | CRUD; autocompleta salón y profesor si existe Grupo + Materia |
| RF-08 QR de horario | O | 🟡 | QR propio: un usuario comparte su horario y un alumno lo precarga (materias, grupos, salones y profesores) con vista previa, choques detectados y captura manual como alternativa. El QR del comprobante del SAES solo trae un enlace; leerlo requiere muestras reales |
| RF-09 Listas de grupo por PDF | I | ✅ | PDF con texto, Excel (.xlsx) o CSV, pegar celdas o captura manual, siempre con vista previa editable. El alumno de la lista cuenta como "de clase" (RF-18) y la app le sugiere agregar el grupo. Los PDF escaneados (imagen) no se leen |
| RF-10 Moderación de salones | I | ✅ | Cambia el salón de todas las sesiones del grupo |
| RF-11 Croquis | I | ✅ | Plano vectorial propio (CustomPainter) con zoom, edificios tocables, pin y planta del piso con el salón resaltado (`3114` → Edificio 3, 1er piso, salón 14). La distribución interior es ilustrativa. El moderador ajusta el pin de cada edificio |
| RF-12 Salones de presentación TT | O | ⬜ | |
| RF-13 Carga masiva de TT | I | ✅ | `.xlsx` (primera hoja) o `.csv`, o celdas pegadas de Excel; encabezado flexible y vista previa editable |
| RF-14 Alta manual de TT | I | ✅ | |
| RF-15 Buscador de profesores | E | ✅ | Filtros por nombre, turno y función |
| RF-16 Franjas de disponibilidad | E | ✅ | Sin traslapes ni choques con clases; anticipación mínima |
| RF-17 Solicitud de cita | E | ✅ | Mis profesores (horario, TT, tutor) + buscador; propósitos; huecos libres |
| RF-18 Contexto y prioridad | E | ✅ | Equipo TT > clase > tutorado > otro; orden por prioridad en la lista |
| RF-19 Citas grupales y de TT | I | ✅ | Responsable de TT, equipo de clase, asesoría grupal del grupo y convocatoria del profesor. No existe el rol "jefe de grupo": cualquier alumno puede pedir asesoría grupal |
| RF-20 Ciclo de vida | E | ✅ | 6 estados, contrapropuesta, reagenda, recurrentes, bloqueo de pasado y de horarios ocupados |
| RF-21 Recordatorios | E | ✅ | 1 semana y 1 día por defecto + alertas personalizadas por cita |
| RF-22 Offline | E | ✅ | Caché SQLite; sincronización con Supabase probada en el emulador (descarga al iniciar sesión, escritura de citas). Falta probar Realtime con dos dispositivos |
| RF-23 GPS | O | ⬜ | |
| RF-24 Asistencia por QR | I | ✅ | QR dinámico (se renueva cada 35 s) + reporte de cita no realizada |
| RF-25 Cierre y encuesta | E | ✅ | |
| RF-26 Red de compañeros | O | ✅ | Código o QR personal; horario solo visible para amigos aceptados |
| RF-27 CRUD con validación | E | ✅ | Citas, franjas, horario y TT; confirmación antes de borrar |
| RF-28 Búsqueda, filtros y detalle | E | ✅ | Texto, estado, fecha, propósito, 4 órdenes y vista de detalle |
| RF-29 Navegación | E | ✅ | Barra inferior Inicio/Citas/Horario/Perfil y accesos rápidos |

## 4. Requerimientos no funcionales

| RNF | Estado | Notas |
|---|---|---|
| RNF-01 < 2 s y 60 fps | 🟡 | Sin medir; perfilar con DevTools en dispositivo (sesión F30) |
| RNF-02 Adaptativa | 🟡 | Cuadrículas y paneles se ajustan al ancho; falta probar en teléfono pequeño y grande |
| RNF-03 Máximo 3 toques | ✅ | Pedir cita, ver horario y responder solicitudes están a 1 toque de Inicio |
| RNF-04 Estados de carga/vacío/error | ✅ | `VistaCargando`, `VistaVacia`, `VistaError`, mensajes orientados al usuario |
| RNF-05 Material 3 | ✅ | Tema único, 48 dp, texto escalable, áreas seguras, gesto atrás predictivo. Falta medir contraste 4.5:1 |
| RNF-06 Accesibilidad | ✅ | `Semantics`, tooltips, estados con icono + texto + color |
| RNF-07 Seguridad | ✅ | Secure storage, llaves por `--dart-define-from-file`, `env.json` ignorado. En modo demo las credenciales nuevas se guardan cifradas en el dispositivo (simula al proveedor) |
| RNF-08 RLS | ✅ | 53 políticas en 14 tablas del proyecto `escomeet`; sin sesión la API rechaza leer citas. El aislamiento entre usuarios se probó con PostgREST local (115 pruebas) y en la nube para `listas_grupo` (cada profesor solo sus grupos, cada alumno solo su renglón); falta repetirlo con dos cuentas en la app |
| RNF-09 Concurrencia | ✅ | Índice único por franja + versión optimista; probado en modo local |
| RNF-10 Confiabilidad | ✅ | Manejo global de errores (`ErrorHandler`), ningún error de red cierra la app |
| RNF-11 Eficiencia | 🟡 | Se liberan cámara, timers, animaciones y suscripciones; RAM sin medir |
| RNF-12 Mantenibilidad | ✅ | MVVM por capas y carpetas por módulo; falta que cada integrante haga commits |
| RNF-13 Importación segura | ✅ | PDF, Excel y CSV con vista previa editable antes de escribir (TT, listas de grupo y horario por QR) |
| RNF-14 Recursos gráficos | ✅ | El croquis se dibuja en vectores: no hay imagen que descargar ni cachear y no se pixela al acercar |
| RNF-15 Plataforma | ✅ | Flutter + Riverpod + Supabase (proyecto `escomeet`, esquema por migraciones). Falta probar Realtime con dos dispositivos |

## 5. Notas de seguridad del backend (decisiones pendientes del equipo)

- Cualquier usuario autenticado puede leer `perfiles` completo (correo, boleta, situación laboral). Existe la vista `perfiles_publicos`; para usarla hay que cambiar la consulta del catálogo.
- `correo_por_identificador` es pública: con una boleta se obtiene el correo. Alternativa: iniciar sesión con una Edge Function.
- El `qr_token` de asistencia lo puede leer cualquier participante; para endurecerlo hace falta una función `registrar_asistencia` en el servidor.
- Las reglas que dependen de la hora (anticipación, 180 días, vigencia del QR) solo se validan en la app.
- Las cuentas de Google entran como alumno sin boleta; falta una pantalla para completarla.
- ~~Cualquiera puede registrarse como profesor~~ Resuelto (migración 2, 9/12/2026): profesor solo con correo `@ipn.mx` (o autorizado por un administrador en `app_metadata`), el perfil se crea al confirmar el correo y nadie puede darse de alta como profesor insertando su propio perfil por la API. Probado en la nube.
- La boleta no se verifica contra el SAES: quien se registre con la boleta de otra persona vería sus renglones de las listas de grupo (nombre y grupo).

## 6. Pendientes recomendados (en orden)

1. ~~Crear el proyecto Supabase~~ (hecho el 9/12/2026: esquema, SMTP de Gmail y datos demo). Falta probar Realtime con dos dispositivos y Google (RF-02).
2. Probar en dispositivo: permisos de cámara y notificaciones, foto de perfil, QR de asistencia, recordatorios.
3. Medir RNF-01, RNF-02 y RNF-11 con DevTools y anotar resultados para la defensa.
4. ~~RF-09 y `.xlsx` en RF-13~~ (hecho el 10/12/2026). Falta subir las fotos de perfil a Supabase Storage.
5. Diagramas UML para la rúbrica: hay borradores en `docs/ARQUITECTURA.md` (capas, secuencia de cita y ER).
6. Firmar el APK de release con una llave propia (hoy usa la de debug).
