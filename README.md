# ESCOMeet

App Android (Flutter) para que alumnos y profesores de ESCOM-IPN gestionen
asesorías, tutorías y el seguimiento de Trabajo Terminal: horarios,
disponibilidad, solicitud y confirmación de citas, recordatorios y asistencia.

- **Arquitectura:** MVVM por capas (View → ViewModel → Repository → Model) con
  **Riverpod 3** (`Notifier` / `AsyncNotifier`), como en las sesiones F17, F18 y F21.
- **Datos:** offline-first con **SQLite** (sqflite) como caché local y
  **Supabase** (PostgreSQL + RLS + Realtime) como backend opcional.
- **UI:** Material 3, tema único claro/oscuro persistente, español (es-MX).

<p align="center"><img src="assets/branding/escomeet_logo.png" width="120" alt="Logotipo de ESCOMeet"></p>

El estado de cada requerimiento está en [`docs/ESTADO_REQUERIMIENTOS.md`](docs/ESTADO_REQUERIMIENTOS.md)
y la arquitectura, con diagramas de capas, casos de uso, estados de la cita,
secuencia, clases, ER y navegación, en [`docs/ARQUITECTURA.md`](docs/ARQUITECTURA.md).
El ícono de la app se genera desde `assets/branding/escomeet_logo.svg`.

## Ejecutar

```bash
flutter pub get
flutter run                     # modo demostración (sin backend)
flutter test                    # pruebas unitarias, de flujo y de widget
flutter build apk --release     # APK
```

### Modo demostración (sin backend)

Si no se configuran llaves, la app carga datos de ejemplo en SQLite. La
contraseña de todas las cuentas es `escomeet123` (en la pantalla de login hay un
atajo con las cuentas):

| Cuenta | Identificador | Para probar |
|---|---|---|
| Ana (ISC, responsable de TT, tutorada) | `2023630001` | Solicitar cita, TT, encuesta de cierre (cita de ayer) |
| Luis (ISC, integrante de TT) | `2023630002` | Cita aceptada, equipo TT |
| Sofía (ISC) | `2024630003` | Responder una reagenda del profesor |
| Valeria (LCD) | `2023630004` | Otra carrera, TT2 |
| Camila (movilidad) | `DAE63A0042` | Boleta de movilidad (RN-02) |
| Prof. Ramírez | `10001` | Responder solicitudes, franjas, convocar grupo, QR de asistencia |
| Profa. Ortega (tutora, seguimiento TT) | `10004` | Cuotas de TT, tutorados |
| Laura Campos (directora externa) | `laura.campos@empresa.mx` | Rol externo |
| Coordinación CATT | `20001` | Alta e importación CSV de TT |
| Moderación de espacios | `20002` | Corregir salones y coordenadas del croquis |

### Con backend (Supabase)

El proyecto `escomeet` ya está creado y con datos de demostración. Solo necesitas
`env.json` (ignorado por Git; pídelo al equipo) y ejecutar:

```bash
flutter run --dart-define-from-file=env.json
```

En la nube se entra con la misma boleta o número de empleado y la contraseña
`escomeet123`. Los correos de las cuentas demo son `@example.com`
(por ejemplo, la directora externa entra con `laura.campos@example.com`).

Para configurar un proyecto nuevo:

1. Sigue [`supabase/README.md`](supabase/README.md) para crear el proyecto y ejecutar `supabase/schema.sql`.
2. Copia `env.example.json` a `env.json` (ignorado por Git) y llena `SUPABASE_URL` y `SUPABASE_PUBLISHABLE_KEY`.
3. `flutter run --dart-define-from-file=env.json`

Las llaves nunca se escriben en el código (RNF-07). La sesión (JWT) se guarda
en `flutter_secure_storage`.

## Convenciones de datos

- **Boleta (RN-01):** 10 dígitos `AAAA UU CCCC`; `63` = ESCOM. Movilidad (RN-02): `DAE63` + 5 caracteres.
- **No. de empleado (RN-03):** 5 a 10 dígitos.
- **Grupo (RN-05):** `^[1-9][ABC][MV][1-9]\d?$` (A = Ciencia de Datos, B = IA, C = Sistemas; M/V = turno).
- **Salón:** 4 dígitos = edificio + piso + salón. `3114` = Edificio 3, 1er piso, salón 14;
  `2010` = Edificio 2, planta baja (0), salón 10. Los laboratorios se capturan como `Lab N`.
- **Clases:** bloques de 90 min de 07:00 a 21:30, con descansos 10:00–10:30 y 18:00–18:30.
- **Citas:** huecos de 30 min dentro de las franjas del profesor, con su anticipación mínima y hasta 180 días.

## Estructura

```
lib/
  core/        config (Env), errores, tema único, validadores, widgets comunes
  domain/      modelos, reglas de negocio puras (ReglasCita, ReglasTT), contratos de repositorios
  data/        SQLite (LocalStore), Supabase (RemoteDataSource), repositorios, sincronización, datos demo, providers (DI)
  services/    recordatorios con notificaciones locales
  features/    auth, shell, inicio, citas, horario, disponibilidad, profesores, perfil,
               tt, croquis, moderacion, comunidad, notificaciones (views + viewmodels)
supabase/      schema.sql con tablas, RLS y funciones
test/          pruebas de reglas, validadores, datos demo, flujo MVVM y widget
```
