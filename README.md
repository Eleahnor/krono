# Krono

Planificador escolar en Flutter con perfiles de alumno y profesor, horarios y citas.

## Datos académicos de demostración

- Incluye alumnos de Ingeniería en Sistemas Computacionales (ISC), Licenciatura en Ciencia de Datos (LCD) e Ingeniería en Inteligencia Artificial (IIA), además de tres profesores con grupos en distintas carreras.
- Hay seis cuentas de alumno y tres de profesor en los datos de demostración. La contraseña de prueba es `krono123`; por ejemplo, `2023000004` inicia como alumna LCD y `2023000005` como alumno IIA.
- Cada alumno tiene carrera y semestre asignados. Los perfiles permiten seleccionar de 1 a 12 semestres; el plan formal está pensado para 8.
- Las clases usan bloques de 90 minutos entre 07:00 y 21:30, con descansos de 10:00 a 10:30 y de 18:00 a 18:30.
- Los códigos de salón siguen el formato edificio+piso+salón: edificio 1–4, piso 0–2 (0 es planta baja) y salón 01–20. Por ejemplo, `1001` es edificio 1, planta baja, salón 01.
- La pantalla de horarios muestra la ubicación desglosada, junto con carrera y semestre del grupo.

## Citas y equipos

- Los alumnos pueden crear equipos con al menos dos integrantes, elegir una materia compartida e invitar amigos o alumnos registrados con su código.
- El líder agenda citas solo en grupos que todos los integrantes comparten. Los profesores las consultan en la pestaña **Por equipos**, organizadas por grupo.
- Las citas aceptadas generan recordatorios locales una semana, un día y 30 minutos antes. Android e iOS requieren permiso para mostrar notificaciones; dentro de la app también se guardan en la bandeja de cada participante.
- Citas, equipos y notificaciones se guardan localmente en el dispositivo. La app no tiene backend; por ello los códigos solo identifican alumnos registrados en los datos disponibles y las notificaciones no se envían a dispositivos remotos.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
