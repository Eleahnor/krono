# Krono — Diseño de base de datos

## 1. Introducción

Este directorio contiene la documentación del diseño de la base de datos de Krono, una aplicación móvil orientada a la organización de actividades académicas, gestión de citas entre alumnos y profesores y seguimiento de Trabajos Terminales en ESCOM.

El diseño busca garantizar la integridad, seguridad, disponibilidad y consistencia de la información.

## 2. Tecnologías

| Tecnología | Propósito |
|---|---|
| PostgreSQL 17 | Base de datos relacional central |
| SQLAlchemy | Mapeo objeto-relacional |
| Alembic | Control de migraciones |
| FastAPI | API REST |
| Docker | Entorno de desarrollo |
| SQLite | Persistencia local y consultas sin conexión |
| Flutter | Aplicación móvil |

## 3. Documentación

- [Reglas de negocio](reglas_negocio.md): requisitos y restricciones funcionales del sistema.
- [Diccionario de datos](diccionario_datos.md): definición de tablas, atributos, tipos de datos y restricciones.
- [Modelo entidad-relación](modelo_entidad_relacion.md): representación gráfica de entidades, relaciones y cardinalidades.
- [Modelo relacional](modelo_relacional.md): representación lógica de las relaciones y sus restricciones de integridad.

- [Esquema PostgreSQL exportado](../esquema_postgresql.sql): 52 tablas, 380 columnas, 102 FK, 31 UNIQUE, 95 CHECK, 2 EXCLUDE y 14 índices explícitos. No ejecutado todavía.

## 4. Organización de la base de datos

El diseño contempla 52 tablas distribuidas en ocho módulos funcionales.

| Módulo | Tablas |
|---|---:|
| Curricular | 7 |
| Usuarios y autenticación | 6 |
| Gestión académica e importación | 11 |
| Disponibilidad y citas | 8 |
| Amistades y equipos académicos | 5 |
| Trabajo Terminal | 9 |
| Notificaciones y recordatorios | 4 |
| Clases virtuales y materiales | 2 |
| Total | 52 |

## 5. Principios de diseño

- Separación de responsabilidades entre módulos.
- Normalización de la información.
- Identificadores principales mediante UUID.
- Integridad referencial mediante llaves foráneas.
- Restricciones de unicidad y validación.
- Conservación del historial académico.
- Prevención de conflictos de horarios.
- Protección de información personal e institucional.
- Uso de transacciones para operaciones críticas.
- Control de cambios mediante migraciones.

## 6. Convenciones

- Nombres de tablas y atributos en snake_case.
- Identificadores y atributos en español.
- Codificación UTF-8.
- TIMESTAMPTZ para eventos con fecha y hora.
- TIME para horarios recurrentes.
- America/Mexico_City como zona horaria de presentación.

## 7. Seguridad

Las contraseñas se almacenarán mediante Argon2id. Los tokens de autenticación y recuperación deberán administrarse de forma segura.

El acceso a la información estará condicionado por el rol del usuario, sus permisos y sus vinculaciones académicas.

No se almacenarán credenciales del SAES ni información institucional innecesaria.

## 8. Estado del desarrollo

- [x] Análisis de requerimientos.
- [x] Análisis de la aplicación existente.
- [x] Definición de reglas de negocio.
- [x] Diccionario de datos.
- [x] Auditoría documental.
- [x] Corrección y optimización del diseño.
- [x] Modelo entidad-relación.
- [x] Modelo relacional.
- [x] Implementación de modelos SQLAlchemy.
- [x] Auditoría estructural y exportación SQL.
- [ ] Configuración de migraciones Alembic.
- [ ] Creación de tablas en PostgreSQL.
- [ ] Carga de catálogos iniciales.
- [ ] Pruebas de integridad.
- [ ] Integración con la API REST.
- [ ] Integración con Flutter.

## 9. Consideraciones pendientes

La integración con servicios institucionales estará sujeta a la disponibilidad y autorización de sus mecanismos de consulta.

Las reglas institucionales pendientes deberán validarse antes de habilitar las funcionalidades correspondientes en producción.

El diseño documental constituye la base para la implementación y podrá evolucionar mediante cambios controlados y migraciones de base de datos.