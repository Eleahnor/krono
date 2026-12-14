# Krono — Modelo entidad-relación
Modelo lógico sincronizado con el esquema exportado basado en el diccionario corregido (52 tablas). Los diagramas muestran cardinalidades estructurales de las FK; los mínimos de negocio y límites de registros activos se validan aparte.
## 1. Vista general
```mermaid
flowchart TD
    CUR[Curricular] --> ACA[Gestión académica]
    CUR --> USR[Usuarios y autenticación]
    USR --> ACA
    ACA --> CIT[Disponibilidad y citas]
    USR --> AMI[Amistades y equipos]
    ACA --> AMI
    AMI --> CIT
    USR --> TT[Trabajo Terminal]
    ACA --> TT
    TT --> CIT
    ACA --> VIR[Clases virtuales y materiales]
    VIR --> CIT
    CIT --> NOT[Notificaciones]
    USR --> NOT
    TT --> NOT
    AMI --> NOT
    VIR --> NOT
```
La vista general representa dependencias funcionales, no llaves foráneas.
## 2. Diagramas por módulo
Las entidades externas se muestran sin atributos. `||` significa exactamente uno; `o|` cero o uno; `o{` cero o muchos.
### 2.1. Curricular
```mermaid
erDiagram
    carreras {
        uuid id PK
        varchar clave UK
        varchar nombre
        boolean activo
    }
    planes_estudio {
        uuid id PK
        uuid carrera_id FK
        smallint anio
        varchar organizacion
        smallint cantidad_etapas
        numeric creditos_totales
        boolean activo
    }
    materias {
        uuid id PK
        varchar nombre
        text descripcion
        boolean activo
    }
    plan_materias {
        uuid id PK
        uuid plan_estudio_id FK
        uuid materia_id FK
        varchar clave_institucional
        smallint etapa_curricular
        numeric creditos
        numeric horas_teoria
        numeric horas_practica
        varchar tipo
    }
    trayectorias_optativas {
        uuid id PK
        uuid plan_estudio_id FK
        varchar nombre
        text descripcion
    }
    trayectoria_materias {
        uuid trayectoria_id PK, FK
        uuid plan_materia_id PK, FK
        smallint orden
    }
    seriaciones {
        uuid materia_previa_id PK, FK
        uuid materia_posterior_id PK, FK
    }
    carreras ||--o{ planes_estudio : carrera_id
    planes_estudio ||--o{ plan_materias : plan_estudio_id
    materias ||--o{ plan_materias : materia_id
    planes_estudio ||--o{ trayectorias_optativas : plan_estudio_id
    trayectorias_optativas ||--o{ trayectoria_materias : trayectoria_id
    plan_materias ||--o{ trayectoria_materias : plan_materia_id
    plan_materias ||--o{ seriaciones : materia_previa_id
    plan_materias ||--o{ seriaciones : materia_posterior_id
```

### 2.2. Usuarios y autenticación
```mermaid
erDiagram
    usuarios {
        uuid id PK
        varchar nombre_completo
        varchar apodo
        varchar correo_institucional UK
        text password_hash
        varchar telefono
        text foto_url
        varchar genero
        varchar rol
        boolean correo_verificado
        boolean activo
        timestamptz creado_en
        timestamptz actualizado_en
    }
    alumnos {
        uuid usuario_id PK, FK
        varchar boleta UK
        uuid plan_estudio_id FK
        smallint etapa_actual
        varchar turno
        boolean trabaja
        text horario_laboral
    }
    profesores {
        uuid usuario_id PK, FK
        varchar numero_empleado UK
        uuid espacio_atencion_id FK
        varchar ubicacion_atencion
    }
    sesiones {
        uuid id PK
        uuid usuario_id FK
        text refresh_token_hash UK
        timestamptz creado_en
        timestamptz expira_en
        timestamptz revocado_en
    }
    verificaciones_institucionales {
        uuid id PK
        uuid usuario_id FK
        uuid periodo_id FK
        varchar tipo
        varchar estado
        varchar metodo
        timestamptz creado_en
        timestamptz verificado_en
        timestamptz vigente_hasta
    }
    tokens_accion {
        uuid id PK
        uuid usuario_id FK
        text token_hash UK
        varchar tipo
        timestamptz creado_en
        timestamptz expira_en
        timestamptz utilizado_en
        timestamptz revocado_en
    }
    usuarios ||--o| alumnos : usuario_id
    planes_estudio ||--o{ alumnos : plan_estudio_id
    usuarios ||--o| profesores : usuario_id
    espacios o|--o{ profesores : espacio_atencion_id
    usuarios ||--o{ sesiones : usuario_id
    usuarios ||--o{ verificaciones_institucionales : usuario_id
    periodos_escolares o|--o{ verificaciones_institucionales : periodo_id
    usuarios ||--o{ tokens_accion : usuario_id
```

### 2.3. Gestión académica e importación
```mermaid
erDiagram
    periodos_escolares {
        uuid id PK
        varchar codigo UK
        date fecha_inicio
        date fecha_fin
        varchar estado
    }
    edificios {
        uuid id PK
        varchar codigo UK
        varchar nombre
        text descripcion
        boolean activo
    }
    espacios {
        uuid id PK
        uuid edificio_id FK
        varchar codigo UK
        varchar nombre
        smallint piso
        varchar tipo
        text descripcion
        boolean activo
    }
    grupos {
        uuid id PK
        uuid periodo_id FK
        uuid carrera_id FK
        varchar codigo
        varchar turno
        boolean activo
    }
    docentes_pendientes_vinculacion {
        uuid id PK
        varchar nombre_reportado
        uuid profesor_id FK
        varchar estado
        timestamptz creado_en
        timestamptz vinculado_en
    }
    grupo_materia {
        uuid id PK
        uuid grupo_id FK
        uuid plan_materia_id FK
        uuid profesor_id FK
        uuid docente_pendiente_id FK
        boolean activo
    }
    inscripciones {
        uuid id PK
        uuid alumno_id FK
        uuid grupo_materia_id FK
        varchar estado
        varchar origen
        timestamptz creado_en
        timestamptz verificado_en
    }
    horarios_clase {
        uuid id PK
        uuid grupo_materia_id FK
        smallint dia_semana
        time hora_inicio
        time hora_fin
        uuid espacio_id FK
        varchar ubicacion_reportada
    }
    importaciones_horario {
        uuid id PK
        uuid alumno_id FK
        uuid periodo_id FK
        varchar metodo
        varchar estado
        boolean fuente_verificada
        integer materias_detectadas
        integer inscripciones_procesadas
        text detalle_resultado
        timestamptz creado_en
        timestamptz finalizado_en
    }
    cargas_listas_alumnos {
        uuid id PK
        uuid profesor_id FK
        uuid grupo_materia_id FK
        varchar estado
        integer alumnos_detectados
        integer alumnos_vinculados
        timestamptz creado_en
        timestamptz finalizado_en
    }
    alumnos_pendientes_vinculacion {
        uuid id PK
        uuid carga_id FK
        uuid grupo_materia_id FK
        varchar boleta
        uuid alumno_id FK
        timestamptz creado_en
        timestamptz vinculado_en
    }
    edificios o|--o{ espacios : edificio_id
    periodos_escolares ||--o{ grupos : periodo_id
    carreras ||--o{ grupos : carrera_id
    profesores o|--o{ docentes_pendientes_vinculacion : profesor_id
    grupos ||--o{ grupo_materia : grupo_id
    plan_materias ||--o{ grupo_materia : plan_materia_id
    profesores o|--o{ grupo_materia : profesor_id
    docentes_pendientes_vinculacion o|--o{ grupo_materia : docente_pendiente_id
    alumnos ||--o{ inscripciones : alumno_id
    grupo_materia ||--o{ inscripciones : grupo_materia_id
    grupo_materia ||--o{ horarios_clase : grupo_materia_id
    espacios o|--o{ horarios_clase : espacio_id
    alumnos ||--o{ importaciones_horario : alumno_id
    periodos_escolares o|--o{ importaciones_horario : periodo_id
    profesores ||--o{ cargas_listas_alumnos : profesor_id
    grupo_materia ||--o{ cargas_listas_alumnos : grupo_materia_id
    cargas_listas_alumnos ||--o{ alumnos_pendientes_vinculacion : carga_id
    grupo_materia ||--o{ alumnos_pendientes_vinculacion : grupo_materia_id
    alumnos o|--o{ alumnos_pendientes_vinculacion : alumno_id
```

### 2.4. Disponibilidad y citas
```mermaid
erDiagram
    disponibilidad_profesor {
        uuid id PK
        uuid profesor_id FK
        uuid periodo_id FK
        boolean acepta_citas
        smallint duracion_preferida_minutos
        timestamptz actualizado_en
    }
    franjas_disponibilidad {
        uuid id PK
        uuid disponibilidad_id FK
        smallint dia_semana
        time hora_inicio
        time hora_fin
        varchar modalidad
        uuid espacio_id FK
        varchar ubicacion_adicional
        boolean activo
    }
    excepciones_disponibilidad {
        uuid id PK
        uuid profesor_id FK
        timestamptz inicio
        timestamptz fin
        varchar tipo
        varchar motivo
        timestamptz creado_en
    }
    citas {
        uuid id PK
        uuid solicitante_id FK
        uuid periodo_id FK
        uuid grupo_materia_id FK
        uuid equipo_id FK
        uuid tt_id FK
        varchar motivo
        text descripcion
        timestamptz inicio
        timestamptz fin
        varchar modalidad
        uuid espacio_id FK
        varchar ubicacion_adicional
        varchar plataforma_virtual
        text enlace_virtual
        varchar estado
        timestamptz creado_en
        timestamptz actualizado_en
        uuid cancelado_por_id FK
        text motivo_cancelacion
    }
    cita_participantes {
        uuid cita_id PK, FK
        uuid usuario_id PK, FK
        boolean obligatorio
        varchar estado_confirmacion
        timestamptz respondido_en
        timestamptz agregado_en
    }
    cita_reagendaciones {
        uuid id PK
        uuid cita_id FK
        uuid propuesto_por_id FK
        timestamptz inicio_anterior
        timestamptz fin_anterior
        timestamptz inicio_propuesto
        timestamptz fin_propuesto
        text motivo
        varchar estado
        timestamptz creado_en
        timestamptz resuelto_en
    }
    reagendacion_respuestas {
        uuid reagendacion_id PK, FK
        uuid usuario_id PK, FK
        varchar estado
        timestamptz respondido_en
    }
    reservas_agenda_profesor {
        uuid id PK
        uuid profesor_id FK
        uuid cita_id FK
        uuid horario_clase_id FK
        uuid clase_virtual_id FK
        timestamptz inicio
        timestamptz fin
        timestamptz liberado_en
    }
    profesores ||--o{ disponibilidad_profesor : profesor_id
    periodos_escolares ||--o{ disponibilidad_profesor : periodo_id
    disponibilidad_profesor ||--o{ franjas_disponibilidad : disponibilidad_id
    espacios o|--o{ franjas_disponibilidad : espacio_id
    profesores ||--o{ excepciones_disponibilidad : profesor_id
    usuarios ||--o{ citas : solicitante_id
    periodos_escolares ||--o{ citas : periodo_id
    grupo_materia o|--o{ citas : grupo_materia_id
    equipos o|--o{ citas : equipo_id
    trabajos_terminales o|--o{ citas : tt_id
    espacios o|--o{ citas : espacio_id
    usuarios o|--o{ citas : cancelado_por_id
    citas ||--o{ cita_participantes : cita_id
    usuarios ||--o{ cita_participantes : usuario_id
    citas ||--o{ cita_reagendaciones : cita_id
    usuarios ||--o{ cita_reagendaciones : propuesto_por_id
    cita_reagendaciones ||--o{ reagendacion_respuestas : reagendacion_id
    usuarios ||--o{ reagendacion_respuestas : usuario_id
    profesores ||--o{ reservas_agenda_profesor : profesor_id
    citas o|--o{ reservas_agenda_profesor : cita_id
    horarios_clase o|--o{ reservas_agenda_profesor : horario_clase_id
    clases_virtuales o|--o{ reservas_agenda_profesor : clase_virtual_id
```

### 2.5. Amistades y equipos
```mermaid
erDiagram
    amistades {
        uuid id PK
        uuid solicitante_id FK
        uuid destinatario_id FK
        varchar estado
        timestamptz creado_en
        timestamptz respondido_en
    }
    codigos_amistad {
        uuid id PK
        uuid alumno_id FK
        varchar codigo UK
        boolean activo
        timestamptz creado_en
    }
    permisos_horario {
        uuid id PK
        uuid propietario_id FK
        uuid destinatario_id FK
        boolean compartir_clases
        boolean compartir_disponibilidad
        timestamptz actualizado_en
    }
    equipos {
        uuid id PK
        uuid grupo_materia_id FK
        varchar nombre
        uuid lider_id FK
        text descripcion
        boolean activo
        timestamptz creado_en
        timestamptz actualizado_en
    }
    equipo_integrantes {
        uuid id PK
        uuid equipo_id FK
        uuid alumno_id FK
        timestamptz incorporado_en
        timestamptz retirado_en
    }
    alumnos ||--o{ amistades : solicitante_id
    alumnos ||--o{ amistades : destinatario_id
    alumnos ||--o{ codigos_amistad : alumno_id
    alumnos ||--o{ permisos_horario : propietario_id
    alumnos ||--o{ permisos_horario : destinatario_id
    grupo_materia ||--o{ equipos : grupo_materia_id
    alumnos ||--o{ equipos : lider_id
    equipos ||--o{ equipo_integrantes : equipo_id
    alumnos ||--o{ equipo_integrantes : alumno_id
```

### 2.6. Trabajo Terminal
```mermaid
erDiagram
    trabajos_terminales {
        uuid id PK
        varchar numero_tt UK
        varchar titulo
        text descripcion
        uuid periodo_inicio_id FK
        varchar estado
        timestamptz creado_en
        timestamptz actualizado_en
    }
    tt_integrantes {
        uuid id PK
        uuid tt_id FK
        uuid alumno_id FK
        boolean es_lider
        timestamptz incorporado_en
        timestamptz retirado_en
    }
    tt_profesores {
        uuid id PK
        uuid tt_id FK
        uuid profesor_id FK
        varchar rol
        timestamptz asignado_en
        timestamptz retirado_en
    }
    grupos_seguimiento {
        uuid id PK
        uuid periodo_id FK
        varchar codigo
        smallint etapa
        boolean activo
    }
    grupo_seguimiento_profesores {
        uuid grupo_seguimiento_id PK, FK
        uuid profesor_id PK, FK
        timestamptz asignado_en
    }
    tt_seguimiento {
        uuid id PK
        uuid tt_id FK
        uuid grupo_seguimiento_id FK
        uuid tt_profesor_id FK
        timestamptz asignado_en
        timestamptz finalizado_en
    }
    bitacoras {
        uuid id PK
        uuid tt_id FK
        uuid cita_id FK, UK
        uuid creado_por_id FK
        text resumen
        text observaciones
        timestamptz creado_en
        timestamptz actualizado_en
    }
    acuerdos_tt {
        uuid id PK
        uuid bitacora_id FK
        uuid responsable_id FK
        text descripcion
        date fecha_limite
        varchar estado
        timestamptz creado_en
        timestamptz completado_en
    }
    asistencias {
        uuid cita_id PK, FK
        uuid usuario_id PK, FK
        varchar estado
        varchar metodo
        uuid registrado_por_id FK
        timestamptz registrado_en
    }
    periodos_escolares ||--o{ trabajos_terminales : periodo_inicio_id
    trabajos_terminales ||--o{ tt_integrantes : tt_id
    alumnos ||--o{ tt_integrantes : alumno_id
    trabajos_terminales ||--o{ tt_profesores : tt_id
    profesores ||--o{ tt_profesores : profesor_id
    periodos_escolares ||--o{ grupos_seguimiento : periodo_id
    grupos_seguimiento ||--o{ grupo_seguimiento_profesores : grupo_seguimiento_id
    profesores ||--o{ grupo_seguimiento_profesores : profesor_id
    trabajos_terminales ||--o{ tt_seguimiento : tt_id
    grupos_seguimiento ||--o{ tt_seguimiento : grupo_seguimiento_id
    tt_profesores ||--o{ tt_seguimiento : tt_profesor_id
    trabajos_terminales ||--o{ bitacoras : tt_id
    citas ||--o| bitacoras : cita_id
    usuarios ||--o{ bitacoras : creado_por_id
    bitacoras ||--o{ acuerdos_tt : bitacora_id
    usuarios o|--o{ acuerdos_tt : responsable_id
    citas ||--o{ asistencias : cita_id
    usuarios ||--o{ asistencias : usuario_id
    usuarios ||--o{ asistencias : registrado_por_id
    cita_participantes ||--o| asistencias : participante
```

### 2.7. Notificaciones
```mermaid
erDiagram
    notificaciones {
        uuid id PK
        uuid usuario_id FK
        uuid emisor_id FK
        uuid cita_id FK
        uuid tt_id FK
        uuid amistad_id FK
        uuid equipo_id FK
        uuid clase_virtual_id FK
        uuid material_id FK
        varchar tipo
        varchar titulo
        text mensaje
        timestamptz creado_en
        timestamptz leido_en
    }
    dispositivos {
        uuid id PK
        uuid usuario_id FK
        uuid sesion_id FK
        text token_fcm UK
        varchar plataforma
        boolean activo
        timestamptz creado_en
        timestamptz actualizado_en
    }
    preferencias_notificacion {
        uuid usuario_id PK, FK
        boolean notificaciones_push
        boolean recordatorios_citas
        boolean avisos_amistad
        boolean avisos_equipos
        boolean avisos_tt
        boolean avisos_academicos
        timestamptz actualizado_en
    }
    recordatorios {
        uuid id PK
        uuid cita_id FK
        uuid usuario_id FK
        integer anticipacion_minutos
        timestamptz programado_para
        varchar estado
        timestamptz creado_en
        timestamptz enviado_en
    }
    usuarios ||--o{ notificaciones : usuario_id
    usuarios o|--o{ notificaciones : emisor_id
    citas o|--o{ notificaciones : cita_id
    trabajos_terminales o|--o{ notificaciones : tt_id
    amistades o|--o{ notificaciones : amistad_id
    equipos o|--o{ notificaciones : equipo_id
    clases_virtuales o|--o{ notificaciones : clase_virtual_id
    materiales o|--o{ notificaciones : material_id
    usuarios ||--o{ dispositivos : usuario_id
    sesiones ||--o{ dispositivos : sesion_id
    usuarios ||--o| preferencias_notificacion : usuario_id
    citas ||--o{ recordatorios : cita_id
    usuarios ||--o{ recordatorios : usuario_id
    cita_participantes ||--o{ recordatorios : participante
```

### 2.8. Clases virtuales y materiales
```mermaid
erDiagram
    clases_virtuales {
        uuid id PK
        uuid grupo_materia_id FK
        uuid profesor_id FK
        uuid horario_clase_id FK
        date fecha_sesion_original
        varchar titulo
        text descripcion
        timestamptz inicio
        timestamptz fin
        varchar plataforma
        text enlace_virtual
        varchar estado
        timestamptz creado_en
        timestamptz actualizado_en
    }
    materiales {
        uuid id PK
        uuid grupo_materia_id FK
        uuid clase_virtual_id FK
        uuid publicado_por_id FK
        varchar titulo
        text descripcion
        varchar tipo
        varchar nombre_archivo
        text clave_almacenamiento
        text url_externa
        varchar tipo_mime
        bigint tamanio_bytes
        boolean activo
        timestamptz creado_en
        timestamptz actualizado_en
    }
    grupo_materia ||--o{ clases_virtuales : grupo_materia_id
    profesores ||--o{ clases_virtuales : profesor_id
    horarios_clase o|--o{ clases_virtuales : horario_clase_id
    grupo_materia ||--o{ materiales : grupo_materia_id
    clases_virtuales o|--o{ materiales : clase_virtual_id
    profesores ||--o{ materiales : publicado_por_id
```

## 3. Restricciones transversales
- Los perfiles alumno y profesor son excluyentes según el rol de usuario.
- Una materia impartida tiene exactamente una referencia docente: profesor vinculado o pendiente.
- Las citas tienen contexto académico o TT, nunca ambos. Las reservas activas no se superponen por profesor.
- Los límites de integrantes, liderazgo y asignaciones de TT se aplican a registros activos; las cardinalidades del diagrama incluyen el historial.
- Las FK compuestas adicionales de asistencias y recordatorios hacia cita_participantes, y de dispositivos hacia sesiones, deben implementarse según el diccionario.
- Los permisos y las reglas de autorización no se deducen únicamente de las cardinalidades.
- El diccionario de datos conserva las restricciones completas; este modelo no las sustituye.
## 4. Estado
Diseño documental pendiente de validación física y renderizado Mermaid.

## Restricciones físicas compuestas

Las líneas de relación son una representación simplificada; las FK compuestas y los índices parciales se detallan en el [esquema SQL](../esquema_postgresql.sql).
