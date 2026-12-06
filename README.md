# Krono

Planificador escolar en Flutter con perfiles de alumno y profesor, horarios y citas.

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
