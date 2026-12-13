# Krono — Reglas de negocio

## RN01. Usuarios

- Cada usuario tendrá un identificador único.
- Existirán dos roles principales: alumno y profesor.
- El correo institucional deberá ser único y verificado.
- El número telefónico será opcional.
- Las contraseñas se almacenarán mediante mecanismos seguros de hash.

## RN02. Alumnos

- Cada alumno tendrá una boleta única de diez dígitos.
- La identidad se validará mediante la credencial institucional.
- La inscripción deberá verificarse cada periodo escolar.
- Todos los alumnos pertenecen a la modalidad escolarizada.
- El alumno seleccionará su carrera y plan de estudios durante el registro.

## RN03. Carreras y planes de estudios

- ISC admite los planes 2009 y 2020.
- IIA admite únicamente el plan 2020.
- LCD admite únicamente el plan 2020.
- El plan ISC 2009 se organiza curricularmente por niveles.
- Los planes 2020 se organizan por semestres.
- Las materias podrán tener diferentes créditos y características según el plan.
- Se contemplarán materias obligatorias, optativas y electivas.

## RN04. Profesores

- Cada profesor tendrá un número de empleado único.
- Un profesor podrá impartir materias, participar en Trabajos Terminales o realizar ambas actividades.
- Cada profesor tendrá una agenda unificada.
- El profesor podrá configurar su disponibilidad y lugar de atención.

## RN05. Grupos académicos

- Cada grupo pertenece a un periodo escolar.
- Un grupo puede contener varias materias.
- Cada materia impartida dentro de un grupo tendrá un profesor asignado.
- Un profesor podrá impartir varias materias dentro del mismo grupo.
- Un alumno podrá cursar materias de diferentes grupos.
- Las inscripciones se registrarán por materia impartida y no únicamente por grupo.

## RN06. Horarios académicos

- La jornada académica comprende de 07:00 a 21:30.
- Los bloques ordinarios de clase tienen una duración de 90 minutos.
- Los descansos establecidos son de 10:00 a 10:30 y de 18:00 a 18:30.
- Una materia podrá tener varias sesiones durante la semana.
- Cada sesión tendrá un horario y una ubicación asignada cuando corresponda.

## RN07. Importación del SAES

- El alumno podrá importar su comprobante de inscripción mediante PDF o código QR.
- La información importada deberá corresponder al alumno autenticado.
- Se identificarán el periodo, las materias, los grupos, los profesores y los horarios.
- Se evitará la duplicación de registros académicos.
- No se almacenarán las credenciales de acceso al SAES.
- La coincidencia de nombres no será suficiente para verificar la identidad de un profesor.

## RN08. Disponibilidad

- El profesor podrá establecer múltiples franjas de disponibilidad.
- La disponibilidad podrá modificarse según el día de la semana.
- Los horarios de clases y las citas confirmadas deberán considerarse al calcular la disponibilidad.
- Los horarios ocupados no mostrarán información privada de otros alumnos.

## RN09. Citas

- Los alumnos podrán solicitar citas con profesores académicamente vinculados y autorizados.
- Las citas podrán ser individuales o grupales.
- Las citas podrán ser presenciales o virtuales.
- La duración de las citas será personalizada.
- El profesor podrá aceptar, rechazar o proponer una reagendación.
- No se permitirán citas confirmadas simultáneas para un mismo profesor.
- Se conservará el historial de reagendaciones.

## RN10. Equipos académicos

- Los equipos académicos estarán asociados a una materia impartida.
- Cada equipo tendrá un líder que deberá pertenecer al mismo.
- Los integrantes deberán compartir la asignación académica correspondiente.
- Los equipos académicos serán independientes de los equipos de Trabajo Terminal.

## RN11. Trabajo Terminal

- Cada TT tendrá entre uno y cuatro alumnos.
- Cada TT tendrá uno o dos directores.
- Cada TT tendrá tres sinodales.
- Cada TT tendrá un profesor de seguimiento.
- Un profesor únicamente podrá desempeñar una función dentro del mismo TT.
- Un profesor podrá participar en diferentes Trabajos Terminales.
- Podrá designarse como máximo un líder entre los integrantes.
- Se podrán registrar reuniones, acuerdos, bitácoras y asistencias.

## RN12. Grupos de seguimiento

- Cada grupo de seguimiento tendrá entre uno y cuatro profesores.
- Cada profesor podrá atender hasta cuatro TT dentro del mismo grupo de seguimiento.
- Un grupo de seguimiento tendrá una capacidad máxima de dieciséis TT.
- Los grupos de seguimiento serán independientes de los grupos académicos ordinarios.

## RN13. Amistades

- No se permitirán solicitudes de amistad consigo mismo.
- No se permitirán solicitudes duplicadas entre los mismos usuarios.
- El acceso a los horarios compartidos estará sujeto a los permisos correspondientes.

## RN14. Notificaciones

- Los usuarios podrán recibir notificaciones relacionadas con sus actividades académicas.
- Las notificaciones podrán marcarse como leídas.
- Se contemplarán recordatorios de citas y reuniones.
- Los destinatarios de una notificación no necesariamente serán todos los participantes de una reunión.

## RN15. Campus

- Las ubicaciones podrán corresponder a edificios, salones, laboratorios, cubículos y otros espacios de ESCOM.
- Las citas presenciales podrán incluir indicaciones adicionales de ubicación.
- No se requerirá el seguimiento permanente de la ubicación del usuario.

## RN16. Seguridad y persistencia

- PostgreSQL será la fuente central de información.
- SQLite permitirá consultar información previamente sincronizada sin conexión.
- La comunicación en producción utilizará HTTPS.
- Los tokens de autenticación se almacenarán de manera segura.
- Las operaciones estarán sujetas a validaciones de identidad, permisos e integridad.

## Aspectos pendientes de validación

- Acceso automatizado autorizado a las páginas de verificación institucional.
- Extracción y validación de comprobantes del SAES.
- Mecanismo de verificación de identidad docente.
- Catálogo completo de claves institucionales de materias.
- Límites mínimos y máximos de duración de citas.
- Reglas detalladas de cancelación y reagendación.
- Equivalencias entre materias de diferentes planes de estudios.
## RN17. Integridad de agenda y concurrencia (propuesta técnica)

- Las reservas confirmadas de un profesor no podrán superponerse, independientemente de su contexto académico.
- Una propuesta de reagendación conservará la reserva previamente confirmada hasta aceptar el cambio o cancelar la cita.
- Las clases recurrentes y virtuales se considerarán por ocurrencia concreta; una sustitución no duplicará la sesión original.
- Las operaciones que afecten la agenda deberán ser atómicas y validar disponibilidad nuevamente.

## RN18. Clases virtuales y materiales (propuesta)

- Los profesores autorizados podrán compartir sesiones virtuales y materiales con alumnos inscritos.
- Los recursos privados estarán sujetos a permisos; los archivos se almacenarán fuera de PostgreSQL.

## RN19. Vinculación e historial (propuesta técnica)

- Las listas autorizadas podrán conservar referencias mínimas a alumnos sin cuenta, sujetas a privacidad y plazo de conservación.
- Las asignaciones de integrantes y profesores conservarán su historial sin duplicar participaciones vigentes.
- Los equipos y TT deberán cumplir sus reglas de integración antes de activarse.
- El seguimiento de TT utilizará la asignación docente vigente como fuente del rol.
- Los recordatorios locales y remotos deberán coordinarse para evitar duplicados.

Las reglas añadidas son propuestas de diseño derivadas de la auditoría; requieren validación antes de su implementación.

## Estado de implementación física

El esquema exportado define exclusiones GiST, unicidad de participaciones vigentes y referencias compuestas. Su ejecución y pruebas en PostgreSQL están pendientes. Las capacidades de TT, permisos, vinculación institucional, transacciones de agenda y coordinación de recordatorios requieren lógica adicional. El estado eliminada de amistad y la reutilización de la relación no conservan todas las solicitudes históricas; la política debe confirmarse. Los avisos de clases virtuales y materiales cuentan con referencias opcionales.
