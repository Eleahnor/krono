# Krono — Modelo relacional

Referencia física: [esquema PostgreSQL](../esquema_postgresql.sql). Las restricciones SQL reproducidas por tabla son fragmentos de referencia, no comandos independientes. Las reglas narrativas incluyen requisitos aún pendientes de servicios o triggers. Los defaults Python y onupdate no se deducen del DDL.

Diseño lógico derivado del diccionario corregido (52 relaciones). PostgreSQL 17. No constituye una migración ejecutada.

## Convenciones

PK: clave primaria; FK: clave foránea; UQ: unicidad; NN: NOT NULL; CK: CHECK. Las PK implican NN. Los atributos opcionales admiten NULL. Las restricciones entre filas requieren mecanismos adicionales a CHECK.

### 3.1. carreras

`carreras(id, clave, nombre, activo)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de la carrera |
| clave | VARCHAR(10) | NN, UQ | ISC, IIA o LCD |
| nombre | VARCHAR(150) | NN | Nombre del programa académico |
| activo | BOOLEAN | NN, DEFAULT TRUE | Disponibilidad del programa |

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_carreras PRIMARY KEY (id)
CONSTRAINT uq_carreras_clave UNIQUE (clave)
```

### 3.2. planes_estudio

`planes_estudio(id, carrera_id, anio, organizacion, cantidad_etapas, creditos_totales, activo)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador del plan |
| carrera_id | UUID | FK, NN | Referencia a carreras.id |
| anio | SMALLINT | NN | Año del plan de estudios |
| organizacion | VARCHAR(10) | NN | Nivel o semestre |
| cantidad_etapas | SMALLINT | NN | Cantidad de niveles o semestres |
| creditos_totales | NUMERIC(6, 2) | Opcional | Créditos totales del plan |
| activo | BOOLEAN | NN, DEFAULT TRUE | Plan disponible para registro |

Restricciones:

- UNIQUE (carrera_id, anio).
- organizacion debe ser nivel o semestre.
- cantidad_etapas debe ser mayor que cero.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_planes_estudio PRIMARY KEY (id)
CONSTRAINT uq_planes_estudio_carrera_anio UNIQUE (carrera_id, anio)
CONSTRAINT ck_planes_estudio_organizacion_valida CHECK (organizacion IN ('nivel', 'semestre'))
CONSTRAINT ck_planes_estudio_cantidad_etapas_positiva CHECK (cantidad_etapas > 0)
CONSTRAINT fk_planes_estudio_carrera_id_carreras FOREIGN KEY(carrera_id) REFERENCES carreras (id)
```

### 3.3. materias

`materias(id, nombre, descripcion, activo)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador interno |
| nombre | VARCHAR(250) | NN | Nombre de la unidad de aprendizaje |
| descripcion | TEXT | Opcional | Información adicional |
| activo | BOOLEAN | NN, DEFAULT TRUE | Estado de la materia |

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_materias PRIMARY KEY (id)
```

### 3.4. plan_materias

`plan_materias(id, plan_estudio_id, materia_id, clave_institucional, etapa_curricular, creditos, horas_teoria, horas_practica, tipo)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de la asignación curricular |
| plan_estudio_id | UUID | FK, NN | Referencia a planes_estudio.id |
| materia_id | UUID | FK, NN | Referencia a materias.id |
| clave_institucional | VARCHAR(30) | Opcional | Clave oficial de la materia |
| etapa_curricular | SMALLINT | NN | Nivel o semestre recomendado |
| creditos | NUMERIC(6, 2) | Opcional | Créditos correspondientes al plan |
| horas_teoria | NUMERIC(5, 2) | Opcional | Horas de teoría |
| horas_practica | NUMERIC(5, 2) | Opcional | Horas de práctica |
| tipo | VARCHAR(20) | NN | Obligatoria, optativa o electiva |

Restricciones:

- UNIQUE (plan_estudio_id, clave_institucional).
- etapa_curricular debe ser mayor que cero.
- La etapa curricular no deberá superar las etapas definidas en el plan.
- Los créditos y las horas no podrán ser negativos.
- No se asignarán claves institucionales ficticias.

- UNIQUE (plan_estudio_id, materia_id, etapa_curricular). La identidad de materia se resolverá mediante catálogo revisado; no se inferirán equivalencias por nombre. Las claves oficiales nulas se permitirán hasta su validación.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_plan_materias PRIMARY KEY (id)
CONSTRAINT uq_plan_materias_plan_clave UNIQUE (plan_estudio_id, clave_institucional)
CONSTRAINT uq_plan_materias_plan_materia_etapa UNIQUE (plan_estudio_id, materia_id, etapa_curricular)
CONSTRAINT ck_plan_materias_etapa_positiva CHECK (etapa_curricular > 0)
CONSTRAINT ck_plan_materias_creditos_no_negativos CHECK (creditos >= 0)
CONSTRAINT ck_plan_materias_horas_teoria_no_negativas CHECK (horas_teoria >= 0)
CONSTRAINT ck_plan_materias_horas_practica_no_negativas CHECK (horas_practica >= 0)
CONSTRAINT ck_plan_materias_tipo_valido CHECK (tipo IN ('obligatoria', 'optativa', 'electiva'))
CONSTRAINT fk_plan_materias_plan_estudio_id_planes_estudio FOREIGN KEY(plan_estudio_id) REFERENCES planes_estudio (id)
CONSTRAINT fk_plan_materias_materia_id_materias FOREIGN KEY(materia_id) REFERENCES materias (id)
```

### 3.5. trayectorias_optativas

`trayectorias_optativas(id, plan_estudio_id, nombre, descripcion)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de la trayectoria |
| plan_estudio_id | UUID | FK, NN | Referencia a planes_estudio.id |
| nombre | VARCHAR(200) | NN | Nombre de la trayectoria |
| descripcion | TEXT | Opcional | Información adicional |

Restricciones:

- UNIQUE (plan_estudio_id, nombre).

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_trayectorias_optativas PRIMARY KEY (id)
CONSTRAINT uq_trayectorias_optativas_plan_nombre UNIQUE (plan_estudio_id, nombre)
CONSTRAINT fk_trayectorias_optativas_plan_estudio_id_planes_estudio FOREIGN KEY(plan_estudio_id) REFERENCES planes_estudio (id)
```

### 3.6. trayectoria_materias

`trayectoria_materias(trayectoria_id, plan_materia_id, orden)`

**PK:** trayectoria_id, plan_materia_id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| trayectoria_id | UUID | PK, FK | Referencia a trayectorias_optativas.id |
| plan_materia_id | UUID | PK, FK | Referencia a plan_materias.id |
| orden | SMALLINT | NN | Posición dentro de la trayectoria |

Restricciones:

- Las materias deberán pertenecer al mismo plan de estudios que la trayectoria.
- Las materias asociadas deberán ser optativas.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_trayectoria_materias PRIMARY KEY (trayectoria_id, plan_materia_id)
CONSTRAINT fk_trayectoria_materias_trayectoria_id_trayectorias_optativas FOREIGN KEY(trayectoria_id) REFERENCES trayectorias_optativas (id)
CONSTRAINT fk_trayectoria_materias_plan_materia_id_plan_materias FOREIGN KEY(plan_materia_id) REFERENCES plan_materias (id)
```

### 3.7. seriaciones

`seriaciones(materia_previa_id, materia_posterior_id)`

**PK:** materia_previa_id, materia_posterior_id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| materia_previa_id | UUID | PK, FK | Referencia a plan_materias.id |
| materia_posterior_id | UUID | PK, FK | Referencia a plan_materias.id |

Restricciones:

- Una materia no podrá ser su propio antecedente.
- Ambas materias deberán pertenecer al mismo plan.
- No se permitirán dependencias circulares.
- Las seriaciones serán informativas y no sustituirán las validaciones oficiales del SAES.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_seriaciones PRIMARY KEY (materia_previa_id, materia_posterior_id)
CONSTRAINT ck_seriaciones_materias_diferentes CHECK (materia_previa_id <> materia_posterior_id)
CONSTRAINT fk_seriaciones_materia_previa_id_plan_materias FOREIGN KEY(materia_previa_id) REFERENCES plan_materias (id)
CONSTRAINT fk_seriaciones_materia_posterior_id_plan_materias FOREIGN KEY(materia_posterior_id) REFERENCES plan_materias (id)
```

### 5.1. usuarios

`usuarios(id, nombre_completo, apodo, correo_institucional, password_hash, telefono, foto_url, genero, rol, correo_verificado, activo, creado_en, actualizado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador del usuario |
| nombre_completo | VARCHAR(200) | NN | Nombre completo |
| apodo | VARCHAR(80) | Opcional | Nombre preferido |
| correo_institucional | VARCHAR(254) | NN | Correo institucional |
| password_hash | TEXT | NN | Hash de la contraseña |
| telefono | VARCHAR(20) | Opcional | Número telefónico |
| foto_url | TEXT | Opcional | Referencia a fotografía de perfil |
| genero | VARCHAR(30) | Opcional | Género indicado por el usuario |
| rol | VARCHAR(20) | NN | Alumno o profesor |
| correo_verificado | BOOLEAN | NN, DEFAULT FALSE | Estado de verificación del correo |
| activo | BOOLEAN | NN, DEFAULT TRUE | Estado de la cuenta |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de registro |
| actualizado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Última actualización |

Restricciones:

- El correo institucional deberá ser único, independientemente del uso de mayúsculas y minúsculas.
- El rol deberá ser alumno o profesor.
- Las contraseñas se almacenarán mediante Argon2id.
- Cada usuario deberá tener un perfil correspondiente a su rol.
- No se almacenarán contraseñas en texto plano.

- Índice único sobre lower(correo_institucional); normalizar espacios antes de guardar. Crear cuenta y perfil en una transacción; validar exclusividad del perfil y rol mediante servicio y trigger diferible. El acceso académico exige correo e identidad verificados, además de inscripción vigente para alumnos.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_usuarios PRIMARY KEY (id)
CONSTRAINT ck_usuarios_rol_valido CHECK (rol IN ('alumno', 'profesor'))
CREATE UNIQUE INDEX uq_usuarios_correo_institucional_lower ON usuarios (lower(correo_institucional))
```

### 5.2. alumnos

`alumnos(usuario_id, boleta, plan_estudio_id, etapa_actual, turno, trabaja, horario_laboral)`

**PK:** usuario_id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| usuario_id | UUID | PK, FK | Referencia a usuarios.id |
| boleta | VARCHAR(10) | NN, UQ | Boleta institucional |
| plan_estudio_id | UUID | FK, NN | Referencia a planes_estudio.id |
| etapa_actual | SMALLINT | Opcional | Nivel o semestre cursado |
| turno | VARCHAR(20) | Opcional | Turno del estudiante |
| trabaja | BOOLEAN | NN, DEFAULT FALSE | Indica si el alumno trabaja |
| horario_laboral | TEXT | Opcional | Información del horario laboral |

Restricciones:

- La boleta deberá contener exactamente diez dígitos.
- El usuario asociado deberá tener el rol alumno.
- El plan de estudios deberá corresponder a una combinación válida de carrera y año.
- La etapa actual deberá estar entre 1 y cantidad_etapas del plan cuando se proporcione.
- La modalidad será escolarizada.
- La carrera se obtendrá mediante el plan de estudios asociado.
- La etapa actual no determinará automáticamente las materias inscritas.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_alumnos PRIMARY KEY (usuario_id)
CONSTRAINT ck_alumnos_boleta_formato CHECK (boleta ~ '^[0-9]{10}$')
CONSTRAINT ck_alumnos_etapa_actual_positiva CHECK (etapa_actual > 0)
CONSTRAINT fk_alumnos_usuario_id_usuarios FOREIGN KEY(usuario_id) REFERENCES usuarios (id)
CONSTRAINT uq_alumnos_boleta UNIQUE (boleta)
CONSTRAINT fk_alumnos_plan_estudio_id_planes_estudio FOREIGN KEY(plan_estudio_id) REFERENCES planes_estudio (id)
```

### 5.3. profesores

`profesores(usuario_id, numero_empleado, espacio_atencion_id, ubicacion_atencion)`

**PK:** usuario_id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| usuario_id | UUID | PK, FK | Referencia a usuarios.id |
| numero_empleado | VARCHAR(10) | NN, UQ | Identificador institucional |
| espacio_atencion_id | UUID | FK, Opcional | Referencia a espacios.id |
| ubicacion_atencion | VARCHAR(250) | Opcional | Indicaciones adicionales de ubicación |

Restricciones:

- El número de empleado deberá contener entre cuatro y diez caracteres alfanuméricos.
- El usuario asociado deberá tener el rol profesor.
- Un profesor podrá impartir diferentes materias y participar en Trabajos Terminales simultáneamente.
- Las funciones de director, sinodal y seguimiento se determinarán mediante las asignaciones de cada TT.
- Cada profesor tendrá una agenda unificada.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_profesores PRIMARY KEY (usuario_id)
CONSTRAINT ck_profesores_numero_empleado_formato CHECK (numero_empleado ~ '^[A-Za-z0-9]{4,10}$')
CONSTRAINT fk_profesores_usuario_id_usuarios FOREIGN KEY(usuario_id) REFERENCES usuarios (id)
CONSTRAINT uq_profesores_numero_empleado UNIQUE (numero_empleado)
CONSTRAINT fk_profesores_espacio_atencion_id_espacios FOREIGN KEY(espacio_atencion_id) REFERENCES espacios (id)
```

### 5.4. sesiones

`sesiones(id, usuario_id, refresh_token_hash, creado_en, expira_en, revocado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de sesión |
| usuario_id | UUID | FK, NN | Referencia a usuarios.id |
| refresh_token_hash | TEXT | NN, UQ | Hash del token de renovación |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Inicio de sesión |
| expira_en | TIMESTAMPTZ | NN | Fecha de expiración |
| revocado_en | TIMESTAMPTZ | Opcional | Fecha de revocación |

Restricciones:

- La fecha de expiración deberá ser posterior a la fecha de creación.
- Las sesiones expiradas o revocadas no podrán renovar tokens.
- Los tokens de renovación no se almacenarán en texto plano.
- Un usuario podrá mantener sesiones en diferentes dispositivos.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_sesiones PRIMARY KEY (id)
CONSTRAINT uq_sesiones_id_usuario UNIQUE (id, usuario_id)
CONSTRAINT ck_sesiones_expiracion_valida CHECK (expira_en > creado_en)
CONSTRAINT ck_sesiones_revocacion_valida CHECK (revocado_en >= creado_en)
CONSTRAINT fk_sesiones_usuario_id_usuarios FOREIGN KEY(usuario_id) REFERENCES usuarios (id)
CONSTRAINT uq_sesiones_refresh_token_hash UNIQUE (refresh_token_hash)
```

### 5.5. verificaciones_institucionales

`verificaciones_institucionales(id, usuario_id, periodo_id, tipo, estado, metodo, creado_en, verificado_en, vigente_hasta)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de verificación |
| usuario_id | UUID | FK, NN | Referencia a usuarios.id |
| periodo_id | UUID | FK, Opcional | Referencia a periodos_escolares.id |
| tipo | VARCHAR(40) | NN | Tipo de verificación |
| estado | VARCHAR(20) | NN | Resultado del proceso |
| metodo | VARCHAR(30) | NN | Método utilizado |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de solicitud |
| verificado_en | TIMESTAMPTZ | Opcional | Fecha de validación exitosa |
| vigente_hasta | TIMESTAMPTZ | Opcional | Fin de vigencia |

Tipos de verificación:

- identidad_alumno
- inscripcion_escolar
- identidad_profesor

Estados:

- pendiente
- aprobada
- rechazada
- expirada

Restricciones:

- Las verificaciones de inscripción deberán asociarse a un periodo escolar.
- La inscripción de los alumnos deberá validarse cada periodo.
- La verificación de identidad docente requerirá un mecanismo institucional autorizado.
- No se almacenarán fotografías institucionales, CURP ni enlaces privados de verificación innecesariamente.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_verificaciones_institucionales PRIMARY KEY (id)
CONSTRAINT ck_verificaciones_institucionales_tipo_valido CHECK (tipo IN ('identidad_alumno', 'inscripcion_escolar', 'identidad_profesor'))
CONSTRAINT ck_verificaciones_institucionales_estado_valido CHECK (estado IN ('pendiente', 'aprobada', 'rechazada', 'expirada'))
CONSTRAINT ck_verificaciones_institucionales_periodo_inscripcion_requerido CHECK (tipo <> 'inscripcion_escolar' OR periodo_id IS NOT NULL)
CONSTRAINT fk_verificaciones_institucionales_usuario_id_usuarios FOREIGN KEY(usuario_id) REFERENCES usuarios (id)
CONSTRAINT fk_verificaciones_institucionales_periodo_id_periodos_escolares FOREIGN KEY(periodo_id) REFERENCES periodos_escolares (id)
```

### 5.6. tokens_accion

`tokens_accion(id, usuario_id, token_hash, tipo, creado_en, expira_en, utilizado_en, revocado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador del registro |
| usuario_id | UUID | FK, NN | Referencia a usuarios.id |
| token_hash | TEXT | NN, UQ | Hash del token temporal |
| tipo | VARCHAR(30) | NN | Propósito del token |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de creación |
| expira_en | TIMESTAMPTZ | NN | Fecha de expiración |
| utilizado_en | TIMESTAMPTZ | Opcional | Fecha de utilización |
| revocado_en | TIMESTAMPTZ | Opcional | Fecha de revocación |

Tipos:

- verificar_correo
- recuperar_password

Restricciones:

- Cada token será de un solo uso.
- Los tokens tendrán una vigencia limitada.
- No se aceptarán tokens utilizados, revocados o expirados.
- La fecha de expiración deberá ser posterior a la fecha de creación.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_tokens_accion PRIMARY KEY (id)
CONSTRAINT ck_tokens_accion_tipo_valido CHECK (tipo IN ('verificar_correo', 'recuperar_password'))
CONSTRAINT ck_tokens_accion_expiracion_valida CHECK (expira_en > creado_en)
CONSTRAINT ck_tokens_accion_utilizacion_valida CHECK (utilizado_en >= creado_en)
CONSTRAINT ck_tokens_accion_revocacion_valida CHECK (revocado_en >= creado_en)
CONSTRAINT fk_tokens_accion_usuario_id_usuarios FOREIGN KEY(usuario_id) REFERENCES usuarios (id)
CONSTRAINT uq_tokens_accion_token_hash UNIQUE (token_hash)
```

### 6.1. periodos_escolares

`periodos_escolares(id, codigo, fecha_inicio, fecha_fin, estado)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador del periodo |
| codigo | VARCHAR(10) | NN, UQ | Código institucional del periodo |
| fecha_inicio | DATE | NN | Inicio del periodo escolar |
| fecha_fin | DATE | NN | Fin del periodo escolar |
| estado | VARCHAR(20) | NN | Programado, vigente o finalizado |

Restricciones:

- La fecha de finalización deberá ser posterior a la fecha de inicio.
- El código del periodo deberá ser único.
- Se conservará el historial de periodos escolares.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_periodos_escolares PRIMARY KEY (id)
CONSTRAINT ck_periodos_escolares_fechas_validas CHECK (fecha_fin > fecha_inicio)
CONSTRAINT ck_periodos_escolares_estado_valido CHECK (estado IN ('programado', 'vigente', 'finalizado'))
CONSTRAINT uq_periodos_escolares_codigo UNIQUE (codigo)
```

### 6.2. edificios

`edificios(id, codigo, nombre, descripcion, activo)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador del edificio |
| codigo | VARCHAR(20) | NN, UQ | Código del edificio |
| nombre | VARCHAR(150) | NN | Nombre del edificio |
| descripcion | TEXT | Opcional | Información adicional |
| activo | BOOLEAN | NN, DEFAULT TRUE | Estado del edificio |

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_edificios PRIMARY KEY (id)
CONSTRAINT uq_edificios_codigo UNIQUE (codigo)
```

### 6.3. espacios

`espacios(id, edificio_id, codigo, nombre, piso, tipo, descripcion, activo)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador del espacio |
| edificio_id | UUID | FK, Opcional | Referencia a edificios.id |
| codigo | VARCHAR(30) | NN, UQ | Identificador del espacio |
| nombre | VARCHAR(150) | NN | Nombre del espacio |
| piso | SMALLINT | Opcional | Nivel del edificio |
| tipo | VARCHAR(30) | NN | Tipo de espacio |
| descripcion | TEXT | Opcional | Indicaciones de ubicación |
| activo | BOOLEAN | NN, DEFAULT TRUE | Estado del espacio |

Tipos de espacio:

- salon
- laboratorio
- cubiculo
- oficina
- auditorio
- punto_encuentro
- otro

Restricciones:

- La planta baja se representará mediante el valor cero.
- Los espacios exteriores podrán existir sin un edificio asociado.
- Las ubicaciones no dependerán exclusivamente de códigos numéricos de salones.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_espacios PRIMARY KEY (id)
CONSTRAINT ck_espacios_tipo_valido CHECK (tipo IN ('salon', 'laboratorio', 'cubiculo', 'oficina', 'auditorio', 'punto_encuentro', 'otro'))
CONSTRAINT fk_espacios_edificio_id_edificios FOREIGN KEY(edificio_id) REFERENCES edificios (id)
CONSTRAINT uq_espacios_codigo UNIQUE (codigo)
```

### 6.4. grupos

`grupos(id, periodo_id, carrera_id, codigo, turno, activo)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador del grupo |
| periodo_id | UUID | FK, NN | Referencia a periodos_escolares.id |
| carrera_id | UUID | FK, NN | Referencia a carreras.id |
| codigo | VARCHAR(20) | NN | Código institucional del grupo |
| turno | VARCHAR(20) | Opcional | Turno del grupo |
| activo | BOOLEAN | NN, DEFAULT TRUE | Estado del grupo |

Restricciones:

- UNIQUE (periodo_id, carrera_id, codigo).
- Un grupo podrá contener varias unidades de aprendizaje.
- Los profesores no se asignarán directamente al grupo.
- Los grupos de seguimiento de TT se administrarán independientemente.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_grupos PRIMARY KEY (id)
CONSTRAINT uq_grupos_periodo_carrera_codigo UNIQUE (periodo_id, carrera_id, codigo)
CONSTRAINT fk_grupos_periodo_id_periodos_escolares FOREIGN KEY(periodo_id) REFERENCES periodos_escolares (id)
CONSTRAINT fk_grupos_carrera_id_carreras FOREIGN KEY(carrera_id) REFERENCES carreras (id)
```

### 6.5. docentes_pendientes_vinculacion

`docentes_pendientes_vinculacion(id, nombre_reportado, profesor_id, estado, creado_en, vinculado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de la referencia |
| nombre_reportado | VARCHAR(250) | NN | Nombre obtenido de la fuente académica |
| profesor_id | UUID | FK, Opcional | Referencia a profesores.usuario_id |
| estado | VARCHAR(20) | NN | Pendiente, vinculado o descartado |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de registro |
| vinculado_en | TIMESTAMPTZ | Opcional | Fecha de vinculación |

Restricciones:

- La coincidencia de nombres no será suficiente para confirmar la identidad.
- La vinculación requerirá evidencia institucional o validación autorizada.
- Una referencia pendiente no permitirá solicitar citas.
- Los nombres de profesores no se considerarán identificadores únicos.

- Consolidar referencias solo con evidencia autorizada; conservar el vínculo histórico y actualizar grupo_materia en la misma transacción.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_docentes_pendientes_vinculacion PRIMARY KEY (id)
CONSTRAINT ck_docentes_pendientes_vinculacion_estado_valido CHECK (estado IN ('pendiente', 'vinculado', 'descartado'))
CONSTRAINT ck_docentes_pendientes_vinculacion_vinculacion_valida CHECK (estado <> 'vinculado' OR (profesor_id IS NOT NULL AND vinculado_en IS NOT NULL))
CONSTRAINT ck_docentes_pendientes_vinculacion_fecha_vinculacion_valida CHECK (vinculado_en >= creado_en)
CONSTRAINT fk_docentes_pendientes_vinculacion_profesor_id_profesores FOREIGN KEY(profesor_id) REFERENCES profesores (usuario_id)
```

### 6.6. grupo_materia

`grupo_materia(id, grupo_id, plan_materia_id, profesor_id, docente_pendiente_id, activo)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de la asignación académica |
| grupo_id | UUID | FK, NN | Referencia a grupos.id |
| plan_materia_id | UUID | FK, NN | Referencia a plan_materias.id |
| profesor_id | UUID | FK, Opcional | Referencia a profesores.usuario_id |
| docente_pendiente_id | UUID | FK, Opcional | Referencia a docentes_pendientes_vinculacion.id |
| activo | BOOLEAN | NN, DEFAULT TRUE | Estado de la asignación |

Restricciones:

- UNIQUE (grupo_id, plan_materia_id).
- Cada asignación tendrá un solo profesor.
- Deberá existir exactamente una referencia docente: profesor vinculado o docente pendiente de vinculación.
- Un profesor podrá impartir varias materias dentro del mismo grupo.
- Una materia podrá impartirse en diferentes grupos.
- Las asignaciones deberán corresponder a combinaciones académicas válidas.
- Las citas únicamente se habilitarán cuando exista un profesor vinculado y autorizado.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_grupo_materia PRIMARY KEY (id)
CONSTRAINT uq_grupo_materia_grupo_plan_materia UNIQUE (grupo_id, plan_materia_id)
CONSTRAINT ck_grupo_materia_referencia_docente_unica CHECK (num_nonnulls(profesor_id, docente_pendiente_id) = 1)
CONSTRAINT fk_grupo_materia_grupo_id_grupos FOREIGN KEY(grupo_id) REFERENCES grupos (id)
CONSTRAINT fk_grupo_materia_plan_materia_id_plan_materias FOREIGN KEY(plan_materia_id) REFERENCES plan_materias (id)
CONSTRAINT fk_grupo_materia_profesor_id_profesores FOREIGN KEY(profesor_id) REFERENCES profesores (usuario_id)
CONSTRAINT fk_grupo_materia_docente_pendiente_id_docentes_pendient_4e85 FOREIGN KEY(docente_pendiente_id) REFERENCES docentes_pendientes_vinculacion (id)
```

### 6.7. inscripciones

`inscripciones(id, alumno_id, grupo_materia_id, estado, origen, creado_en, verificado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de la inscripción |
| alumno_id | UUID | FK, NN | Referencia a alumnos.usuario_id |
| grupo_materia_id | UUID | FK, NN | Referencia a grupo_materia.id |
| estado | VARCHAR(20) | NN | Pendiente, activa, baja o finalizada |
| origen | VARCHAR(30) | NN | Fuente de la inscripción |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de registro |
| verificado_en | TIMESTAMPTZ | Opcional | Fecha de validación |

Orígenes:

- saes_qr
- saes_pdf
- lista_profesor
- registro_autorizado

Restricciones:

- UNIQUE (alumno_id, grupo_materia_id).
- Un alumno podrá cursar materias de diferentes grupos.
- Las inscripciones deberán corresponder a su situación académica real.
- La importación de un PDF sin verificación institucional no habilitará automáticamente permisos de citas.
- Se conservará el historial académico de inscripciones.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_inscripciones PRIMARY KEY (id)
CONSTRAINT uq_inscripciones_alumno_grupo_materia UNIQUE (alumno_id, grupo_materia_id)
CONSTRAINT ck_inscripciones_estado_valido CHECK (estado IN ('pendiente', 'activa', 'baja', 'finalizada'))
CONSTRAINT ck_inscripciones_origen_valido CHECK (origen IN ('saes_qr', 'saes_pdf', 'lista_profesor', 'registro_autorizado'))
CONSTRAINT ck_inscripciones_fecha_verificacion_valida CHECK (verificado_en >= creado_en)
CONSTRAINT fk_inscripciones_alumno_id_alumnos FOREIGN KEY(alumno_id) REFERENCES alumnos (usuario_id)
CONSTRAINT fk_inscripciones_grupo_materia_id_grupo_materia FOREIGN KEY(grupo_materia_id) REFERENCES grupo_materia (id)
```

### 6.8. horarios_clase

`horarios_clase(id, grupo_materia_id, dia_semana, hora_inicio, hora_fin, espacio_id, ubicacion_reportada)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador del horario |
| grupo_materia_id | UUID | FK, NN | Referencia a grupo_materia.id |
| dia_semana | SMALLINT | NN | Día de la semana |
| hora_inicio | TIME | NN | Inicio de la clase |
| hora_fin | TIME | NN | Finalización de la clase |
| espacio_id | UUID | FK, Opcional | Referencia a espacios.id |
| ubicacion_reportada | VARCHAR(150) | Opcional | Ubicación original reportada |

Restricciones:

- Los días se representarán mediante valores ISO: lunes = 1 y domingo = 7.
- La hora de finalización deberá ser posterior a la hora de inicio.
- Los horarios ordinarios deberán respetar los bloques académicos establecidos.
- Una materia podrá tener varias sesiones semanales.
- No se duplicarán sesiones con la misma asignación, día y horario.
- Los horarios se utilizarán para determinar la disponibilidad de los profesores.
- Las excepciones a los bloques ordinarios deberán validarse antes de registrarse.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_horarios_clase PRIMARY KEY (id)
CONSTRAINT uq_horarios_clase_id_grupo_materia UNIQUE (id, grupo_materia_id)
CONSTRAINT uq_horarios_clase_sesion UNIQUE (grupo_materia_id, dia_semana, hora_inicio, hora_fin)
CONSTRAINT ck_horarios_clase_dia_semana_valido CHECK (dia_semana BETWEEN 1 AND 7)
CONSTRAINT ck_horarios_clase_horario_valido CHECK (hora_fin > hora_inicio)
CONSTRAINT fk_horarios_clase_grupo_materia_id_grupo_materia FOREIGN KEY(grupo_materia_id) REFERENCES grupo_materia (id)
CONSTRAINT fk_horarios_clase_espacio_id_espacios FOREIGN KEY(espacio_id) REFERENCES espacios (id)
```

### 7.1. importaciones_horario

`importaciones_horario(id, alumno_id, periodo_id, metodo, estado, fuente_verificada, materias_detectadas, inscripciones_procesadas, detalle_resultado, creado_en, finalizado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de la importación |
| alumno_id | UUID | FK, NN | Referencia a alumnos.usuario_id |
| periodo_id | UUID | FK, Opcional | Referencia a periodos_escolares.id |
| metodo | VARCHAR(30) | NN | Método de importación |
| estado | VARCHAR(20) | NN | Estado del procesamiento |
| fuente_verificada | BOOLEAN | NN, DEFAULT FALSE | Validación de la fuente institucional |
| materias_detectadas | INTEGER | NN, DEFAULT 0 | Cantidad de materias identificadas |
| inscripciones_procesadas | INTEGER | NN, DEFAULT 0 | Cantidad de inscripciones procesadas |
| detalle_resultado | TEXT | Opcional | Resultado sin información sensible |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Inicio de la importación |
| finalizado_en | TIMESTAMPTZ | Opcional | Finalización del procesamiento |

Métodos:

- qr_camara
- qr_pdf
- texto_pdf

Estados:

- pendiente
- procesando
- completada
- revision_requerida
- fallida

Restricciones:

- La boleta del comprobante deberá corresponder al alumno autenticado.
- Se validará el periodo escolar antes de registrar inscripciones.
- La importación repetida no deberá duplicar registros académicos.
- Los cambios académicos deberán procesarse mediante transacciones.
- No se almacenarán credenciales del SAES.
- No se conservarán innecesariamente los documentos originales ni las URL privadas de verificación

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_importaciones_horario PRIMARY KEY (id)
CONSTRAINT ck_importaciones_horario_metodo_valido CHECK (metodo IN ('qr_camara', 'qr_pdf', 'texto_pdf'))
CONSTRAINT ck_importaciones_horario_estado_valido CHECK (estado IN ('pendiente', 'procesando', 'completada', 'revision_requerida', 'fallida'))
CONSTRAINT ck_importaciones_horario_materias_no_negativas CHECK (materias_detectadas >= 0)
CONSTRAINT ck_importaciones_horario_inscripciones_no_negativas CHECK (inscripciones_procesadas >= 0)
CONSTRAINT ck_importaciones_horario_fecha_finalizacion_valida CHECK (finalizado_en >= creado_en)
CONSTRAINT fk_importaciones_horario_alumno_id_alumnos FOREIGN KEY(alumno_id) REFERENCES alumnos (usuario_id)
CONSTRAINT fk_importaciones_horario_periodo_id_periodos_escolares FOREIGN KEY(periodo_id) REFERENCES periodos_escolares (id)
```

### 7.2. cargas_listas_alumnos

`cargas_listas_alumnos(id, profesor_id, grupo_materia_id, estado, alumnos_detectados, alumnos_vinculados, creado_en, finalizado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de la carga |
| profesor_id | UUID | FK, NN | Referencia a profesores.usuario_id |
| grupo_materia_id | UUID | FK, NN | Referencia a grupo_materia.id |
| estado | VARCHAR(20) | NN | Estado del procesamiento |
| alumnos_detectados | INTEGER | NN, DEFAULT 0 | Cantidad de alumnos identificados |
| alumnos_vinculados | INTEGER | NN, DEFAULT 0 | Cantidad de alumnos vinculados |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de carga |
| finalizado_en | TIMESTAMPTZ | Opcional | Fecha de finalización |

Restricciones:

- El profesor deberá estar autorizado para administrar la materia impartida.
- Los alumnos se identificarán mediante su boleta institucional.
- Las cargas repetidas no deberán duplicar inscripciones.
- Se informará al profesor sobre los registros que no pudieron vincularse.
- Los archivos originales no se conservarán innecesariamente.

- Estados: pendiente, procesando, completada, revision_requerida, fallida. Contadores no negativos; vinculados no superior a detectados.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_cargas_listas_alumnos PRIMARY KEY (id)
CONSTRAINT uq_cargas_listas_id_grupo_materia UNIQUE (id, grupo_materia_id)
CONSTRAINT ck_cargas_listas_alumnos_estado_valido CHECK (estado IN ('pendiente', 'procesando', 'completada', 'revision_requerida', 'fallida'))
CONSTRAINT ck_cargas_listas_alumnos_detectados_no_negativos CHECK (alumnos_detectados >= 0)
CONSTRAINT ck_cargas_listas_alumnos_vinculados_no_negativos CHECK (alumnos_vinculados >= 0)
CONSTRAINT ck_cargas_listas_alumnos_cantidad_vinculados_valida CHECK (alumnos_vinculados <= alumnos_detectados)
CONSTRAINT ck_cargas_listas_alumnos_fecha_finalizacion_valida CHECK (finalizado_en >= creado_en)
CONSTRAINT fk_cargas_listas_alumnos_profesor_id_profesores FOREIGN KEY(profesor_id) REFERENCES profesores (usuario_id)
CONSTRAINT fk_cargas_listas_alumnos_grupo_materia_id_grupo_materia FOREIGN KEY(grupo_materia_id) REFERENCES grupo_materia (id)
```

### 7.3. alumnos_pendientes_vinculacion

`alumnos_pendientes_vinculacion(id, carga_id, grupo_materia_id, boleta, alumno_id, creado_en, vinculado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador |
| carga_id | UUID | FK, NN | Referencia a cargas_listas_alumnos.id |
| grupo_materia_id | UUID | FK, NN | Referencia a grupo_materia.id |
| boleta | VARCHAR(10) | NN | Boleta institucional |
| alumno_id | UUID | FK, Opcional | Referencia a alumnos.usuario_id |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Registro |
| vinculado_en | TIMESTAMPTZ | Opcional | Vinculación |

Restricciones:

- UNIQUE (grupo_materia_id, boleta); boleta de diez dígitos.
- La carga debe corresponder a la misma materia impartida.
- Vincular únicamente tras verificar identidad, boleta e inscripción autorizada; crear inscripción sin duplicados en la misma transacción.
- Acceso restringido al profesor autorizado y al proceso de vinculación. Definir plazo de conservación y eliminar datos innecesarios al finalizar el periodo.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_alumnos_pendientes_vinculacion PRIMARY KEY (id)
CONSTRAINT uq_alumnos_pendientes_grupo_boleta UNIQUE (grupo_materia_id, boleta)
CONSTRAINT fk_alumnos_pendientes_carga_grupo FOREIGN KEY(carga_id, grupo_materia_id) REFERENCES cargas_listas_alumnos (id, grupo_materia_id)
CONSTRAINT ck_alumnos_pendientes_vinculacion_boleta_formato CHECK (boleta ~ '^[0-9]{10}$')
CONSTRAINT ck_alumnos_pendientes_vinculacion_vinculacion_valida CHECK ((alumno_id IS NULL AND vinculado_en IS NULL) OR (alumno_id IS NOT NULL AND vinculado_en IS NOT NULL))
CONSTRAINT ck_alumnos_pendientes_vinculacion_fecha_vinculacion_valida CHECK (vinculado_en >= creado_en)
CONSTRAINT fk_alumnos_pendientes_vinculacion_grupo_materia_id_grup_235d FOREIGN KEY(grupo_materia_id) REFERENCES grupo_materia (id)
CONSTRAINT fk_alumnos_pendientes_vinculacion_alumno_id_alumnos FOREIGN KEY(alumno_id) REFERENCES alumnos (usuario_id)
```

### 8.1. disponibilidad_profesor

`disponibilidad_profesor(id, profesor_id, periodo_id, acepta_citas, duracion_preferida_minutos, actualizado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de la configuración |
| profesor_id | UUID | FK, NN | Referencia a profesores.usuario_id |
| periodo_id | UUID | FK, NN | Referencia a periodos_escolares.id |
| acepta_citas | BOOLEAN | NN, DEFAULT TRUE | Permite recibir solicitudes |
| duracion_preferida_minutos | SMALLINT | Opcional | Duración sugerida de las citas |
| actualizado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Última modificación |

Restricciones:

- UNIQUE (profesor_id, periodo_id).
- La duración preferida deberá ser positiva.
- La duración preferida no será obligatoria para todas las citas.
- Cada profesor tendrá una configuración de disponibilidad por periodo escolar.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_disponibilidad_profesor PRIMARY KEY (id)
CONSTRAINT uq_disponibilidad_profesor_periodo UNIQUE (profesor_id, periodo_id)
CONSTRAINT ck_disponibilidad_profesor_duracion_positiva CHECK (duracion_preferida_minutos > 0)
CONSTRAINT fk_disponibilidad_profesor_profesor_id_profesores FOREIGN KEY(profesor_id) REFERENCES profesores (usuario_id)
CONSTRAINT fk_disponibilidad_profesor_periodo_id_periodos_escolares FOREIGN KEY(periodo_id) REFERENCES periodos_escolares (id)
```

### 8.2. franjas_disponibilidad

`franjas_disponibilidad(id, disponibilidad_id, dia_semana, hora_inicio, hora_fin, modalidad, espacio_id, ubicacion_adicional, activo)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de la franja |
| disponibilidad_id | UUID | FK, NN | Referencia a disponibilidad_profesor.id |
| dia_semana | SMALLINT | NN | Día de atención |
| hora_inicio | TIME | NN | Inicio de disponibilidad |
| hora_fin | TIME | NN | Fin de disponibilidad |
| modalidad | VARCHAR(20) | NN | Presencial, virtual o ambas |
| espacio_id | UUID | FK, Opcional | Referencia a espacios.id |
| ubicacion_adicional | VARCHAR(250) | Opcional | Indicaciones adicionales |
| activo | BOOLEAN | NN, DEFAULT TRUE | Estado de la franja |

Restricciones:

- Los días disponibles serán de lunes a viernes.
- La hora de finalización deberá ser posterior a la hora de inicio.
- Se permitirán varias franjas durante un mismo día.
- No se permitirán franjas activas superpuestas dentro de la misma configuración.
- Las clases y citas confirmadas tendrán prioridad sobre la disponibilidad publicada.
- Los horarios podrán seleccionarse mediante intervalos de 30 minutos, sin imponer esa duración a las citas.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_franjas_disponibilidad PRIMARY KEY (id)
CONSTRAINT ck_franjas_disponibilidad_dia_semana_valido CHECK (dia_semana BETWEEN 1 AND 5)
CONSTRAINT ck_franjas_disponibilidad_horario_valido CHECK (hora_fin > hora_inicio)
CONSTRAINT ck_franjas_disponibilidad_modalidad_valida CHECK (modalidad IN ('presencial', 'virtual', 'ambas'))
CONSTRAINT ex_franjas_disponibilidad_superpuestas EXCLUDE USING gist (disponibilidad_id WITH =, dia_semana WITH =, numrange(EXTRACT(EPOCH FROM hora_inicio), EXTRACT(EPOCH FROM hora_fin), '[)') WITH &&) WHERE (activo = true)
CONSTRAINT fk_franjas_disponibilidad_disponibilidad_id_disponibili_42ae FOREIGN KEY(disponibilidad_id) REFERENCES disponibilidad_profesor (id)
CONSTRAINT fk_franjas_disponibilidad_espacio_id_espacios FOREIGN KEY(espacio_id) REFERENCES espacios (id)
```

### 8.3. excepciones_disponibilidad

`excepciones_disponibilidad(id, profesor_id, inicio, fin, tipo, motivo, creado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de la excepción |
| profesor_id | UUID | FK, NN | Referencia a profesores.usuario_id |
| inicio | TIMESTAMPTZ | NN | Inicio de la excepción |
| fin | TIMESTAMPTZ | NN | Fin de la excepción |
| tipo | VARCHAR(30) | NN | Bloqueo o disponibilidad adicional |
| motivo | VARCHAR(250) | Opcional | Motivo privado |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de registro |

Restricciones:

- La fecha y hora de finalización deberán ser posteriores al inicio.
- Los bloqueos impedirán confirmar nuevas citas durante el intervalo correspondiente.
- Los motivos privados no serán visibles para los alumnos.
- Una excepción no cancelará automáticamente las citas previamente confirmadas.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_excepciones_disponibilidad PRIMARY KEY (id)
CONSTRAINT ck_excepciones_disponibilidad_intervalo_valido CHECK (fin > inicio)
CONSTRAINT ck_excepciones_disponibilidad_tipo_valido CHECK (tipo IN ('bloqueo', 'disponibilidad_adicional'))
CONSTRAINT fk_excepciones_disponibilidad_profesor_id_profesores FOREIGN KEY(profesor_id) REFERENCES profesores (usuario_id)
```

### 9.1. citas

`citas(id, solicitante_id, periodo_id, grupo_materia_id, equipo_id, tt_id, motivo, descripcion, inicio, fin, modalidad, espacio_id, ubicacion_adicional, plataforma_virtual, enlace_virtual, estado, creado_en, actualizado_en, cancelado_por_id, motivo_cancelacion)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de la cita |
| solicitante_id | UUID | FK, NN | Referencia a usuarios.id |
| periodo_id | UUID | FK, NN | Referencia a periodos_escolares.id |
| grupo_materia_id | UUID | FK, Opcional | Referencia a grupo_materia.id |
| equipo_id | UUID | FK, Opcional | Referencia a equipos.id |
| tt_id | UUID | FK, Opcional | Referencia a trabajos_terminales.id |
| motivo | VARCHAR(250) | NN | Motivo de la reunión |
| descripcion | TEXT | Opcional | Información adicional |
| inicio | TIMESTAMPTZ | NN | Fecha y hora de inicio |
| fin | TIMESTAMPTZ | NN | Fecha y hora de finalización |
| modalidad | VARCHAR(20) | NN | Presencial o virtual |
| espacio_id | UUID | FK, Opcional | Referencia a espacios.id |
| ubicacion_adicional | VARCHAR(250) | Opcional | Indicaciones de ubicación |
| plataforma_virtual | VARCHAR(30) | Opcional | Plataforma de videoconferencia |
| enlace_virtual | TEXT | Opcional | Enlace de acceso |
| estado | VARCHAR(30) | NN | Estado de la cita |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de solicitud |
| actualizado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Última modificación |
| cancelado_por_id | UUID | FK, Opcional | Referencia a usuarios.id |
| motivo_cancelacion | TEXT | Opcional | Motivo de cancelación |

Estados:

- pendiente
- aceptada
- rechazada
- cancelada
- pendiente_reagendacion_profesor
- pendiente_reagendacion_alumno
- finalizada

Restricciones:

- La fecha y hora de finalización deberán ser posteriores al inicio.
- La duración de la cita será personalizada.
- Cada cita deberá incluir al menos un profesor y un alumno.
- Los participantes deberán contar con una vinculación académica autorizada.
- Una cita académica ordinaria deberá asociarse a una materia impartida.
- Una cita de Trabajo Terminal deberá asociarse al TT correspondiente.
- Una cita no podrá pertenecer simultáneamente a un TT y a una materia académica ordinaria.
- Los equipos académicos deberán corresponder a la materia impartida.
- No se permitirán citas confirmadas simultáneas para un mismo profesor.
- Las citas virtuales podrán incorporar su enlace antes de realizarse.
- La duración se calculará a partir de las fechas de inicio y finalización.

- Exigir exactamente uno de grupo_materia_id y tt_id; equipo_id solo en contexto académico y del mismo grupo_materia. Validar periodo, participantes y modalidad.
- La aceptación definitiva requiere reservar la agenda de cada profesor confirmado en una transacción. Las solicitudes pendientes no reservan. Una propuesta sobre una cita aceptada conserva la reserva original; una propuesta sobre una solicitud no confirmada no crea reserva. Al rechazar una propuesta se conserva el estado previo; al cancelar se liberan las reservas.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_citas PRIMARY KEY (id)
CONSTRAINT uq_citas_id_tt UNIQUE (id, tt_id)
CONSTRAINT ck_citas_intervalo_valido CHECK (fin > inicio)
CONSTRAINT ck_citas_modalidad_valida CHECK (modalidad IN ('presencial', 'virtual'))
CONSTRAINT ck_citas_estado_valido CHECK (estado IN ('pendiente', 'aceptada', 'rechazada', 'cancelada', 'pendiente_reagendacion_profesor', 'pendiente_reagendacion_alumno', 'finalizada'))
CONSTRAINT ck_citas_contexto_academico_unico CHECK (num_nonnulls(grupo_materia_id, tt_id) = 1)
CONSTRAINT ck_citas_equipo_contexto_academico CHECK (equipo_id IS NULL OR grupo_materia_id IS NOT NULL)
CONSTRAINT ck_citas_cancelacion_valida CHECK (estado <> 'cancelada' OR cancelado_por_id IS NOT NULL)
CONSTRAINT fk_citas_solicitante_id_usuarios FOREIGN KEY(solicitante_id) REFERENCES usuarios (id)
CONSTRAINT fk_citas_periodo_id_periodos_escolares FOREIGN KEY(periodo_id) REFERENCES periodos_escolares (id)
CONSTRAINT fk_citas_grupo_materia_id_grupo_materia FOREIGN KEY(grupo_materia_id) REFERENCES grupo_materia (id)
CONSTRAINT fk_citas_equipo_id_equipos FOREIGN KEY(equipo_id) REFERENCES equipos (id)
CONSTRAINT fk_citas_tt_id_trabajos_terminales FOREIGN KEY(tt_id) REFERENCES trabajos_terminales (id)
CONSTRAINT fk_citas_espacio_id_espacios FOREIGN KEY(espacio_id) REFERENCES espacios (id)
CONSTRAINT fk_citas_cancelado_por_id_usuarios FOREIGN KEY(cancelado_por_id) REFERENCES usuarios (id)
```

### 9.2. cita_participantes

`cita_participantes(cita_id, usuario_id, obligatorio, estado_confirmacion, respondido_en, agregado_en)`

**PK:** cita_id, usuario_id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| cita_id | UUID | PK, FK | Referencia a citas.id |
| usuario_id | UUID | PK, FK | Referencia a usuarios.id |
| obligatorio | BOOLEAN | NN, DEFAULT TRUE | Indica si se requiere su participación |
| estado_confirmacion | VARCHAR(20) | NN | Estado de respuesta |
| respondido_en | TIMESTAMPTZ | Opcional | Fecha de respuesta |
| agregado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de incorporación |

Estados de confirmación:

- pendiente
- aceptado
- rechazado

Restricciones:

- Un usuario no podrá aparecer dos veces en una misma cita.
- El solicitante deberá formar parte de los participantes.
- Los participantes deberán pertenecer al contexto académico de la cita.
- Las citas con varios profesores requerirán la aceptación de todos los profesores obligatorios.
- Los participantes serán independientes de los destinatarios de notificaciones.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_cita_participantes PRIMARY KEY (cita_id, usuario_id)
CONSTRAINT ck_cita_participantes_confirmacion_valida CHECK (estado_confirmacion IN ('pendiente', 'aceptado', 'rechazado'))
CONSTRAINT ck_cita_participantes_fecha_respuesta_valida CHECK (respondido_en >= agregado_en)
CONSTRAINT fk_cita_participantes_cita_id_citas FOREIGN KEY(cita_id) REFERENCES citas (id)
CONSTRAINT fk_cita_participantes_usuario_id_usuarios FOREIGN KEY(usuario_id) REFERENCES usuarios (id)
```

### 9.3. cita_reagendaciones

`cita_reagendaciones(id, cita_id, propuesto_por_id, inicio_anterior, fin_anterior, inicio_propuesto, fin_propuesto, motivo, estado, creado_en, resuelto_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de la propuesta |
| cita_id | UUID | FK, NN | Referencia a citas.id |
| propuesto_por_id | UUID | FK, NN | Referencia a usuarios.id |
| inicio_anterior | TIMESTAMPTZ | NN | Inicio antes de la modificación |
| fin_anterior | TIMESTAMPTZ | NN | Fin antes de la modificación |
| inicio_propuesto | TIMESTAMPTZ | NN | Nuevo inicio propuesto |
| fin_propuesto | TIMESTAMPTZ | NN | Nuevo fin propuesto |
| motivo | TEXT | Opcional | Motivo de la propuesta |
| estado | VARCHAR(20) | NN | Estado de la propuesta |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de propuesta |
| resuelto_en | TIMESTAMPTZ | Opcional | Fecha de resolución |

Estados:

- pendiente
- aceptada
- rechazada
- cancelada

Restricciones:

- El usuario que propone el cambio deberá participar en la cita.
- Solo podrá existir una propuesta pendiente por cita.
- La nueva fecha de finalización deberá ser posterior al nuevo inicio.
- El horario previamente confirmado se conservará hasta aceptar la reagendación.
- Antes de aceptar una propuesta deberá comprobarse nuevamente la disponibilidad.
- La modificación de la cita deberá realizarse mediante una transacción.
- Se conservará el historial de propuestas.

- Índice único parcial por cita_id WHERE estado = 'pendiente'. Validar también fin_anterior > inicio_anterior. Al aceptar, actualizar cita, reservas y recordatorios atómicamente; si hay conflicto, no cambiar el horario original.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_cita_reagendaciones PRIMARY KEY (id)
CONSTRAINT ck_cita_reagendaciones_intervalo_anterior_valido CHECK (fin_anterior > inicio_anterior)
CONSTRAINT ck_cita_reagendaciones_intervalo_propuesto_valido CHECK (fin_propuesto > inicio_propuesto)
CONSTRAINT ck_cita_reagendaciones_estado_valido CHECK (estado IN ('pendiente', 'aceptada', 'rechazada', 'cancelada'))
CONSTRAINT ck_cita_reagendaciones_fecha_resolucion_valida CHECK (resuelto_en >= creado_en)
CONSTRAINT fk_cita_reagendaciones_cita_id_citas FOREIGN KEY(cita_id) REFERENCES citas (id)
CONSTRAINT fk_cita_reagendaciones_propuesto_por_id_usuarios FOREIGN KEY(propuesto_por_id) REFERENCES usuarios (id)
CREATE UNIQUE INDEX uq_cita_reagendaciones_pendiente ON cita_reagendaciones (cita_id) WHERE estado = 'pendiente'
```

### 9.4. reagendacion_respuestas

`reagendacion_respuestas(reagendacion_id, usuario_id, estado, respondido_en)`

**PK:** reagendacion_id, usuario_id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| reagendacion_id | UUID | PK, FK | Referencia a cita_reagendaciones.id |
| usuario_id | UUID | PK, FK | Referencia a usuarios.id |
| estado | VARCHAR(20) | NN | Pendiente, aceptada o rechazada |
| respondido_en | TIMESTAMPTZ | Opcional | Fecha de respuesta |

Restricciones:

- El usuario deberá participar en la cita correspondiente.
- Cada participante tendrá una sola respuesta por propuesta.
- Se deberán obtener las confirmaciones requeridas antes de modificar el horario original.
- Las respuestas de una propuesta no modificarán las respuestas de propuestas anteriores.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_reagendacion_respuestas PRIMARY KEY (reagendacion_id, usuario_id)
CONSTRAINT ck_reagendacion_respuestas_estado_valido CHECK (estado IN ('pendiente', 'aceptada', 'rechazada'))
CONSTRAINT fk_reagendacion_respuestas_reagendacion_id_cita_reagendaciones FOREIGN KEY(reagendacion_id) REFERENCES cita_reagendaciones (id)
CONSTRAINT fk_reagendacion_respuestas_usuario_id_usuarios FOREIGN KEY(usuario_id) REFERENCES usuarios (id)
```

### 9.5. reservas_agenda_profesor

`reservas_agenda_profesor(id, profesor_id, cita_id, horario_clase_id, clase_virtual_id, inicio, fin, liberado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador |
| profesor_id | UUID | FK, NN | Referencia a profesores.usuario_id |
| cita_id | UUID | FK, Opcional | Referencia a citas.id |
| horario_clase_id | UUID | FK, Opcional | Referencia a horarios_clase.id |
| clase_virtual_id | UUID | FK, Opcional | Referencia a clases_virtuales.id |
| inicio | TIMESTAMPTZ | NN | Inicio reservado |
| fin | TIMESTAMPTZ | NN | Fin reservado |
| liberado_en | TIMESTAMPTZ | Opcional | Liberación de reserva |

Restricciones:

- Exactamente una de las tres referencias de origen debe existir; fin > inicio.
- Extensión btree_gist y EXCLUDE USING gist (profesor_id WITH =, tstzrange(inicio, fin, '[)') WITH &&) WHERE (liberado_en IS NULL). Los intervalos contiguos se permiten.
- Índices únicos parciales para una reserva vigente por profesor y cita, por profesor y clase virtual, y por profesor, horario recurrente e inicio de ocurrencia.
- Materializar clases recurrentes por fecha dentro del periodo, según calendario académico autorizado. Antes de confirmar una cita, garantizar que las ocurrencias de ese intervalo estén materializadas y comprobar franjas y bloqueos.
- Todas las escrituras que afecten la agenda (incluidas importaciones, excepciones y cambios de clases) deben bloquear las filas de profesores afectados en orden estable y validar conflictos en una transacción. Un bloqueo nuevo no cancela citas existentes automáticamente.
- Una sustitución virtual libera la reserva de la ocurrencia presencial correspondiente y crea la virtual atómicamente. Si existe conflicto, revertir la operación y solicitar revisión.
- Conservar reservas de citas aceptadas mientras exista una propuesta pendiente; liberar o sustituir al cancelar o confirmar el cambio. Validar coincidencia de profesor, intervalo y origen. No exponer detalles privados de reservas a terceros.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_reservas_agenda_profesor PRIMARY KEY (id)
CONSTRAINT ck_reservas_agenda_profesor_intervalo_valido CHECK (fin > inicio)
CONSTRAINT ck_reservas_agenda_profesor_origen_unico CHECK (num_nonnulls(cita_id, horario_clase_id, clase_virtual_id) = 1)
CONSTRAINT ex_reservas_agenda_profesor_superpuestas EXCLUDE USING gist (profesor_id WITH =, tstzrange(inicio, fin, '[)') WITH &&) WHERE (liberado_en IS NULL)
CONSTRAINT fk_reservas_agenda_profesor_profesor_id_profesores FOREIGN KEY(profesor_id) REFERENCES profesores (usuario_id)
CONSTRAINT fk_reservas_agenda_profesor_cita_id_citas FOREIGN KEY(cita_id) REFERENCES citas (id)
CONSTRAINT fk_reservas_agenda_profesor_horario_clase_id_horarios_clase FOREIGN KEY(horario_clase_id) REFERENCES horarios_clase (id)
CONSTRAINT fk_reservas_agenda_profesor_clase_virtual_id_clases_virtuales FOREIGN KEY(clase_virtual_id) REFERENCES clases_virtuales (id)
CREATE UNIQUE INDEX uq_reservas_profesor_cita_activa ON reservas_agenda_profesor (profesor_id, cita_id) WHERE liberado_en IS NULL AND cita_id IS NOT NULL
CREATE UNIQUE INDEX uq_reservas_profesor_clase_virtual_activa ON reservas_agenda_profesor (profesor_id, clase_virtual_id) WHERE liberado_en IS NULL AND clase_virtual_id IS NOT NULL
CREATE UNIQUE INDEX uq_reservas_profesor_horario_ocurrencia ON reservas_agenda_profesor (profesor_id, horario_clase_id, inicio) WHERE liberado_en IS NULL AND horario_clase_id IS NOT NULL
```

### 10.1. amistades

`amistades(id, solicitante_id, destinatario_id, estado, creado_en, respondido_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de la relación |
| solicitante_id | UUID | FK, NN | Referencia a alumnos.usuario_id |
| destinatario_id | UUID | FK, NN | Referencia a alumnos.usuario_id |
| estado | VARCHAR(20) | NN | Estado de la solicitud |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de solicitud |
| respondido_en | TIMESTAMPTZ | Opcional | Fecha de respuesta |

Estados:

- pendiente
- aceptada
- rechazada
- eliminada

Restricciones:

- Un alumno no podrá enviarse una solicitud a sí mismo.
- No se permitirán relaciones duplicadas entre dos alumnos, independientemente de quién haya enviado la solicitud.
- Únicamente el destinatario podrá aceptar o rechazar una solicitud pendiente.
- Cualquiera de los alumnos podrá eliminar una amistad aceptada.
- Una amistad aceptada no implicará acceso a información privada.

- Índice único sobre LEAST(solicitante_id, destinatario_id), GREATEST(solicitante_id, destinatario_id). Para eliminar una amistad, revocar permisos y conservar la referencia histórica mediante estado eliminada; una nueva solicitud reutiliza la relación existente. Esta política de reintento es provisional.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_amistades PRIMARY KEY (id)
CONSTRAINT ck_amistades_usuarios_diferentes CHECK (solicitante_id <> destinatario_id)
CONSTRAINT ck_amistades_estado_valido CHECK (estado IN ('pendiente', 'aceptada', 'rechazada', 'eliminada'))
CONSTRAINT ck_amistades_fecha_respuesta_valida CHECK (respondido_en >= creado_en)
CONSTRAINT fk_amistades_solicitante_id_alumnos FOREIGN KEY(solicitante_id) REFERENCES alumnos (usuario_id)
CONSTRAINT fk_amistades_destinatario_id_alumnos FOREIGN KEY(destinatario_id) REFERENCES alumnos (usuario_id)
CREATE UNIQUE INDEX uq_amistades_par_alumnos ON amistades (least(solicitante_id, destinatario_id), greatest(solicitante_id, destinatario_id))
```

### 10.2. codigos_amistad

`codigos_amistad(id, alumno_id, codigo, activo, creado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador del registro |
| alumno_id | UUID | FK, NN | Referencia a alumnos.usuario_id |
| codigo | VARCHAR(20) | NN, UQ | Código para agregar al alumno |
| activo | BOOLEAN | NN, DEFAULT TRUE | Estado del código |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de generación |

Restricciones:

- Cada alumno podrá tener únicamente un código activo.
- Los códigos deberán generarse de manera aleatoria.
- Los códigos no deberán contener la boleta ni otros datos personales.
- El código permitirá localizar al alumno, pero no establecerá automáticamente una amistad.

- Índice único parcial por alumno_id WHERE activo. Limitar intentos de búsqueda de códigos.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_codigos_amistad PRIMARY KEY (id)
CONSTRAINT fk_codigos_amistad_alumno_id_alumnos FOREIGN KEY(alumno_id) REFERENCES alumnos (usuario_id)
CONSTRAINT uq_codigos_amistad_codigo UNIQUE (codigo)
CREATE UNIQUE INDEX uq_codigos_amistad_alumno_activo ON codigos_amistad (alumno_id) WHERE activo = true
```

### 10.3. permisos_horario

`permisos_horario(id, propietario_id, destinatario_id, compartir_clases, compartir_disponibilidad, actualizado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador del permiso |
| propietario_id | UUID | FK, NN | Alumno propietario del horario |
| destinatario_id | UUID | FK, NN | Alumno autorizado para consultarlo |
| compartir_clases | BOOLEAN | NN, DEFAULT FALSE | Permite consultar horarios de clases |
| compartir_disponibilidad | BOOLEAN | NN, DEFAULT FALSE | Permite consultar intervalos libres y ocupados |
| actualizado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Última modificación |

Restricciones:

- UNIQUE (propietario_id, destinatario_id).
- Ambos usuarios deberán mantener una amistad aceptada.
- Los permisos serán independientes para cada dirección de la relación.
- El propietario podrá modificar o revocar los permisos.
- No se compartirán motivos de citas, enlaces privados ni información de otros participantes.
- Al eliminar una amistad se revocarán los permisos correspondientes.

- propietario_id y destinatario_id referencian alumnos.usuario_id; deben ser distintos. Verificar amistad aceptada en cada consulta, incluso si existe un permiso previo.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_permisos_horario PRIMARY KEY (id)
CONSTRAINT uq_permisos_horario_propietario_destinatario UNIQUE (propietario_id, destinatario_id)
CONSTRAINT ck_permisos_horario_usuarios_diferentes CHECK (propietario_id <> destinatario_id)
CONSTRAINT fk_permisos_horario_propietario_id_alumnos FOREIGN KEY(propietario_id) REFERENCES alumnos (usuario_id)
CONSTRAINT fk_permisos_horario_destinatario_id_alumnos FOREIGN KEY(destinatario_id) REFERENCES alumnos (usuario_id)
```

### 11.1. equipos

`equipos(id, grupo_materia_id, nombre, lider_id, descripcion, activo, creado_en, actualizado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador del equipo |
| grupo_materia_id | UUID | FK, NN | Referencia a grupo_materia.id |
| nombre | VARCHAR(150) | NN | Nombre del equipo |
| lider_id | UUID | FK, NN | Referencia a alumnos.usuario_id |
| descripcion | TEXT | Opcional | Información adicional |
| activo | BOOLEAN | NN, DEFAULT FALSE | Estado del equipo |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de creación |
| actualizado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Última modificación |

Restricciones:

- Cada equipo estará asociado a una materia impartida.
- El líder deberá estar inscrito en la materia correspondiente.
- El líder deberá pertenecer al equipo.
- Un equipo académico activo deberá contar con al menos dos integrantes.
- El líder podrá solicitar citas grupales con el profesor de la materia.
- Los equipos académicos serán independientes de los equipos de Trabajo Terminal.
- El periodo escolar se obtendrá mediante la asignación académica correspondiente.

- Crear equipo e integrantes en una transacción; activar solo con líder activo y mínimo de dos integrantes inscritos. Validar estas condiciones también al retirar integrantes.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_equipos PRIMARY KEY (id)
CONSTRAINT fk_equipos_grupo_materia_id_grupo_materia FOREIGN KEY(grupo_materia_id) REFERENCES grupo_materia (id)
CONSTRAINT fk_equipos_lider_id_alumnos FOREIGN KEY(lider_id) REFERENCES alumnos (usuario_id)
```

### 11.2. equipo_integrantes

`equipo_integrantes(id, equipo_id, alumno_id, incorporado_en, retirado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador del periodo de participación |
| equipo_id | UUID | FK, NN | Referencia a equipos.id |
| alumno_id | UUID | FK, NN | Referencia a alumnos.usuario_id |
| incorporado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de incorporación |
| retirado_en | TIMESTAMPTZ | Opcional | Fecha de salida |

Restricciones:

- Un alumno no podrá tener dos participaciones vigentes en el mismo equipo.
- Todos los integrantes deberán estar inscritos en la misma materia impartida.
- Los integrantes podrán pertenecer a equipos de diferentes materias.
- El líder deberá ser un integrante activo.
- Si el líder abandona el equipo, deberá transferirse el liderazgo o desactivarse el equipo.
- La incorporación y retiro de integrantes deberán conservar la integridad del equipo.
- Las modificaciones posteriores del equipo no alterarán el historial de participantes de citas anteriores.

- Índice único parcial sobre (equipo_id, alumno_id) WHERE retirado_en IS NULL. Conservar registros cerrados; validar orden de fechas y ausencia de periodos superpuestos.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_equipo_integrantes PRIMARY KEY (id)
CONSTRAINT ck_equipo_integrantes_fecha_retiro_valida CHECK (retirado_en >= incorporado_en)
CONSTRAINT fk_equipo_integrantes_equipo_id_equipos FOREIGN KEY(equipo_id) REFERENCES equipos (id)
CONSTRAINT fk_equipo_integrantes_alumno_id_alumnos FOREIGN KEY(alumno_id) REFERENCES alumnos (usuario_id)
CREATE UNIQUE INDEX uq_equipo_integrantes_activos ON equipo_integrantes (equipo_id, alumno_id) WHERE retirado_en IS NULL
```

### 12.1. trabajos_terminales

`trabajos_terminales(id, numero_tt, titulo, descripcion, periodo_inicio_id, estado, creado_en, actualizado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador interno del TT |
| numero_tt | VARCHAR(30) | NN, UQ | Número institucional del TT |
| titulo | VARCHAR(500) | NN | Título del proyecto |
| descripcion | TEXT | Opcional | Descripción del proyecto |
| periodo_inicio_id | UUID | FK, NN | Referencia a periodos_escolares.id |
| estado | VARCHAR(20) | NN | Estado del proyecto |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de registro |
| actualizado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Última modificación |

Estados:

- borrador
- activo
- finalizado
- cancelado

Restricciones:

- Cada TT tendrá un número institucional único.
- Se conservará el mismo identificador durante TT I y TT II.
- Un TT podrá permanecer en borrador mientras se completan sus asignaciones.
- Para activar un TT deberán cumplirse las reglas de integración de alumnos y profesores.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_trabajos_terminales PRIMARY KEY (id)
CONSTRAINT ck_trabajos_terminales_estado_valido CHECK (estado IN ('borrador', 'activo', 'finalizado', 'cancelado'))
CONSTRAINT uq_trabajos_terminales_numero_tt UNIQUE (numero_tt)
CONSTRAINT fk_trabajos_terminales_periodo_inicio_id_periodos_escolares FOREIGN KEY(periodo_inicio_id) REFERENCES periodos_escolares (id)
```

### 12.2. tt_integrantes

`tt_integrantes(id, tt_id, alumno_id, es_lider, incorporado_en, retirado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador del periodo de participación |
| tt_id | UUID | FK, NN | Referencia a trabajos_terminales.id |
| alumno_id | UUID | FK, NN | Referencia a alumnos.usuario_id |
| es_lider | BOOLEAN | NN, DEFAULT FALSE | Indica si representa al equipo |
| incorporado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de incorporación |
| retirado_en | TIMESTAMPTZ | Opcional | Fecha de retiro |

Restricciones:

- Cada TT activo tendrá entre uno y cuatro alumnos activos.
- Un alumno no podrá tener dos participaciones vigentes en el mismo TT.
- Cada TT tendrá como máximo un líder activo.
- El líder deberá pertenecer al equipo.
- La designación del líder será realizada por un director autorizado.
- Se conservará el historial de integrantes.

- Índice único parcial sobre (tt_id, alumno_id) WHERE retirado_en IS NULL. Conservar registros cerrados; validar orden de fechas y ausencia de periodos superpuestos.

- Índice único parcial por tt_id WHERE es_lider AND retirado_en IS NULL.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_tt_integrantes PRIMARY KEY (id)
CONSTRAINT ck_tt_integrantes_fecha_retiro_valida CHECK (retirado_en >= incorporado_en)
CONSTRAINT fk_tt_integrantes_tt_id_trabajos_terminales FOREIGN KEY(tt_id) REFERENCES trabajos_terminales (id)
CONSTRAINT fk_tt_integrantes_alumno_id_alumnos FOREIGN KEY(alumno_id) REFERENCES alumnos (usuario_id)
CREATE UNIQUE INDEX uq_tt_integrantes_activos ON tt_integrantes (tt_id, alumno_id) WHERE retirado_en IS NULL
CREATE UNIQUE INDEX uq_tt_integrantes_lider_activo ON tt_integrantes (tt_id) WHERE es_lider = true AND retirado_en IS NULL
```

### 12.3. tt_profesores

`tt_profesores(id, tt_id, profesor_id, rol, asignado_en, retirado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de la asignación histórica |
| tt_id | UUID | FK, NN | Referencia a trabajos_terminales.id |
| profesor_id | UUID | FK, NN | Referencia a profesores.usuario_id |
| rol | VARCHAR(20) | NN | Función dentro del TT |
| asignado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de asignación |
| retirado_en | TIMESTAMPTZ | Opcional | Fecha de retiro |

Roles:

- director
- sinodal
- seguimiento

Restricciones:

- Cada TT activo tendrá uno o dos directores.
- Cada TT activo tendrá exactamente tres sinodales.
- Cada TT activo tendrá exactamente un profesor de seguimiento.
- Un profesor únicamente podrá desempeñar una función dentro del mismo TT.
- Un profesor podrá desempeñar funciones diferentes en distintos TT.
- Las reuniones de TT se incorporarán a la agenda general del profesor.

- Índice único parcial sobre (tt_id, profesor_id) WHERE retirado_en IS NULL. Conservar registros cerrados; validar orden de fechas y ausencia de periodos superpuestos.

- Fuente única del rol docente vigente. Índice único parcial por tt_id WHERE rol = 'seguimiento' AND retirado_en IS NULL. Validar cupos y exclusividad bajo bloqueo del TT; los cambios históricos de rol quedan sujetos a autorización institucional.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_tt_profesores PRIMARY KEY (id)
CONSTRAINT uq_tt_profesores_id_tt UNIQUE (id, tt_id)
CONSTRAINT ck_tt_profesores_rol_valido CHECK (rol IN ('director', 'sinodal', 'seguimiento'))
CONSTRAINT ck_tt_profesores_fecha_retiro_valida CHECK (retirado_en >= asignado_en)
CONSTRAINT fk_tt_profesores_tt_id_trabajos_terminales FOREIGN KEY(tt_id) REFERENCES trabajos_terminales (id)
CONSTRAINT fk_tt_profesores_profesor_id_profesores FOREIGN KEY(profesor_id) REFERENCES profesores (usuario_id)
CREATE UNIQUE INDEX uq_tt_profesores_activos ON tt_profesores (tt_id, profesor_id) WHERE retirado_en IS NULL
CREATE UNIQUE INDEX uq_tt_profesores_seguimiento_activo ON tt_profesores (tt_id) WHERE rol = 'seguimiento' AND retirado_en IS NULL
```

### 12.4. grupos_seguimiento

`grupos_seguimiento(id, periodo_id, codigo, etapa, activo)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador del grupo |
| periodo_id | UUID | FK, NN | Referencia a periodos_escolares.id |
| codigo | VARCHAR(30) | NN | Código del grupo de seguimiento |
| etapa | SMALLINT | NN | TT I o TT II |
| activo | BOOLEAN | NN, DEFAULT FALSE | Estado del grupo |

Restricciones:

- UNIQUE (periodo_id, codigo, etapa).
- La etapa deberá ser 1 o 2.
- Cada grupo activo tendrá entre uno y cuatro profesores de seguimiento.
- Los grupos de seguimiento serán independientes de los grupos académicos ordinarios.
- La capacidad dependerá de la cantidad de profesores asignados.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_grupos_seguimiento PRIMARY KEY (id)
CONSTRAINT uq_grupos_seguimiento_periodo_codigo_etapa UNIQUE (periodo_id, codigo, etapa)
CONSTRAINT ck_grupos_seguimiento_etapa_valida CHECK (etapa IN (1, 2))
CONSTRAINT fk_grupos_seguimiento_periodo_id_periodos_escolares FOREIGN KEY(periodo_id) REFERENCES periodos_escolares (id)
```

### 12.5. grupo_seguimiento_profesores

`grupo_seguimiento_profesores(grupo_seguimiento_id, profesor_id, asignado_en)`

**PK:** grupo_seguimiento_id, profesor_id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| grupo_seguimiento_id | UUID | PK, FK | Referencia a grupos_seguimiento.id |
| profesor_id | UUID | PK, FK | Referencia a profesores.usuario_id |
| asignado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de asignación |

Restricciones:

- Cada profesor podrá aparecer una sola vez dentro del mismo grupo.
- Cada grupo tendrá como máximo cuatro profesores.
- Cada profesor podrá atender hasta cuatro TT dentro del mismo grupo.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_grupo_seguimiento_profesores PRIMARY KEY (grupo_seguimiento_id, profesor_id)
CONSTRAINT fk_grupo_seguimiento_profesores_grupo_seguimiento_id_gr_6408 FOREIGN KEY(grupo_seguimiento_id) REFERENCES grupos_seguimiento (id)
CONSTRAINT fk_grupo_seguimiento_profesores_profesor_id_profesores FOREIGN KEY(profesor_id) REFERENCES profesores (usuario_id)
```

### 12.6. tt_seguimiento

`tt_seguimiento(id, tt_id, grupo_seguimiento_id, tt_profesor_id, asignado_en, finalizado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de la asignación |
| tt_id | UUID | FK, NN | Referencia a trabajos_terminales.id |
| grupo_seguimiento_id | UUID | FK, NN | Referencia a grupos_seguimiento.id |
| tt_profesor_id | UUID | FK, NN | Referencia a tt_profesores.id (asignación de seguimiento) |
| asignado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de asignación |
| finalizado_en | TIMESTAMPTZ | Opcional | Fecha de finalización |

Restricciones:

- El profesor deberá pertenecer al grupo de seguimiento correspondiente.
- El profesor deberá tener asignado el rol seguimiento en el TT mientras la asignación esté vigente.
- Un TT únicamente podrá tener una asignación de seguimiento vigente.
- Cada profesor podrá atender hasta cuatro TT simultáneamente dentro del mismo grupo.
- Un grupo podrá atender como máximo dieciséis TT simultáneamente.
- Se conservará el historial de seguimiento durante TT I y TT II.
- Los cambios de profesor deberán actualizar las asignaciones relacionadas mediante una transacción.

- Derivar profesor_id desde tt_profesores; verificar que corresponda al mismo TT y al grupo. Índice único parcial por tt_id WHERE finalizado_en IS NULL. Bloquear TT y grupo al modificar cupos. No cerrar una asignación docente vigente sin cerrar su seguimiento asociado.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_tt_seguimiento PRIMARY KEY (id)
CONSTRAINT fk_tt_seguimiento_profesor_tt FOREIGN KEY(tt_profesor_id, tt_id) REFERENCES tt_profesores (id, tt_id)
CONSTRAINT ck_tt_seguimiento_fecha_finalizacion_valida CHECK (finalizado_en >= asignado_en)
CONSTRAINT fk_tt_seguimiento_tt_id_trabajos_terminales FOREIGN KEY(tt_id) REFERENCES trabajos_terminales (id)
CONSTRAINT fk_tt_seguimiento_grupo_seguimiento_id_grupos_seguimiento FOREIGN KEY(grupo_seguimiento_id) REFERENCES grupos_seguimiento (id)
CREATE UNIQUE INDEX uq_tt_seguimiento_vigente ON tt_seguimiento (tt_id) WHERE finalizado_en IS NULL
```

### 12.7. bitacoras

`bitacoras(id, tt_id, cita_id, creado_por_id, resumen, observaciones, creado_en, actualizado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de la bitácora |
| tt_id | UUID | FK, NN | Referencia a trabajos_terminales.id |
| cita_id | UUID | FK, NN, UQ | Referencia a citas.id |
| creado_por_id | UUID | FK, NN | Referencia a usuarios.id |
| resumen | TEXT | NN | Descripción de la reunión |
| observaciones | TEXT | Opcional | Observaciones adicionales |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de registro |
| actualizado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Última modificación |

Restricciones:

- La cita deberá corresponder al mismo TT.
- Solo los participantes autorizados podrán registrar o modificar la bitácora.
- Cada reunión tendrá como máximo una bitácora.
- Las bitácoras no serán visibles para usuarios ajenos al TT.

- tt_id se conserva como referencia explícita; garantizar coincidencia con citas.tt_id mediante FK compuesta o validación de integridad equivalente.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_bitacoras PRIMARY KEY (id)
CONSTRAINT fk_bitacoras_cita_tt FOREIGN KEY(cita_id, tt_id) REFERENCES citas (id, tt_id)
CONSTRAINT fk_bitacoras_tt_id_trabajos_terminales FOREIGN KEY(tt_id) REFERENCES trabajos_terminales (id)
CONSTRAINT uq_bitacoras_cita_id UNIQUE (cita_id)
CONSTRAINT fk_bitacoras_creado_por_id_usuarios FOREIGN KEY(creado_por_id) REFERENCES usuarios (id)
```

### 12.8. acuerdos_tt

`acuerdos_tt(id, bitacora_id, responsable_id, descripcion, fecha_limite, estado, creado_en, completado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador del acuerdo |
| bitacora_id | UUID | FK, NN | Referencia a bitacoras.id |
| responsable_id | UUID | FK, Opcional | Referencia a usuarios.id |
| descripcion | TEXT | NN | Descripción del compromiso |
| fecha_limite | DATE | Opcional | Fecha prevista de cumplimiento |
| estado | VARCHAR(20) | NN | Estado del acuerdo |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de registro |
| completado_en | TIMESTAMPTZ | Opcional | Fecha de cumplimiento |

Estados:

- pendiente
- en_proceso
- completado
- cancelado

Restricciones:

- El responsable deberá estar vinculado al TT correspondiente.
- Una bitácora podrá contener varios acuerdos.
- Los acuerdos podrán consultarse durante reuniones posteriores.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_acuerdos_tt PRIMARY KEY (id)
CONSTRAINT ck_acuerdos_tt_estado_valido CHECK (estado IN ('pendiente', 'en_proceso', 'completado', 'cancelado'))
CONSTRAINT ck_acuerdos_tt_fecha_cumplimiento_valida CHECK (completado_en >= creado_en)
CONSTRAINT ck_acuerdos_tt_cumplimiento_valido CHECK (estado <> 'completado' OR completado_en IS NOT NULL)
CONSTRAINT fk_acuerdos_tt_bitacora_id_bitacoras FOREIGN KEY(bitacora_id) REFERENCES bitacoras (id)
CONSTRAINT fk_acuerdos_tt_responsable_id_usuarios FOREIGN KEY(responsable_id) REFERENCES usuarios (id)
```

### 12.9. asistencias

`asistencias(cita_id, usuario_id, estado, metodo, registrado_por_id, registrado_en)`

**PK:** cita_id, usuario_id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| cita_id | UUID | PK, FK | Referencia a citas.id |
| usuario_id | UUID | PK, FK | Referencia a usuarios.id |
| estado | VARCHAR(20) | NN | Estado de asistencia |
| metodo | VARCHAR(20) | NN | Método de registro |
| registrado_por_id | UUID | FK, NN | Usuario responsable del registro |
| registrado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de registro |

Estados:

- presente
- ausente
- justificada

Métodos:

- manual
- qr

Restricciones:

- La cita deberá corresponder a un Trabajo Terminal.
- El usuario deberá pertenecer a los participantes de la cita.
- Cada participante tendrá un único registro de asistencia por reunión.
- La confirmación de una cita no equivaldrá automáticamente a la asistencia.
- El registro mediante QR deberá contar con mecanismos de validación y vigencia.

- FK compuesta (cita_id, usuario_id) hacia cita_participantes. QR queda como ampliación pendiente de autorización y diseño.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_asistencias PRIMARY KEY (cita_id, usuario_id)
CONSTRAINT fk_asistencias_cita_participante FOREIGN KEY(cita_id, usuario_id) REFERENCES cita_participantes (cita_id, usuario_id)
CONSTRAINT ck_asistencias_estado_valido CHECK (estado IN ('presente', 'ausente', 'justificada'))
CONSTRAINT ck_asistencias_metodo_valido CHECK (metodo IN ('manual', 'qr'))
CONSTRAINT fk_asistencias_registrado_por_id_usuarios FOREIGN KEY(registrado_por_id) REFERENCES usuarios (id)
```

### 13.1. notificaciones

`notificaciones(id, usuario_id, emisor_id, cita_id, tt_id, amistad_id, equipo_id, clase_virtual_id, material_id, tipo, titulo, mensaje, creado_en, leido_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de la notificación |
| usuario_id | UUID | FK, NN | Usuario destinatario |
| emisor_id | UUID | FK, Opcional | Usuario que originó el evento |
| cita_id | UUID | FK, Opcional | Referencia a citas.id |
| tt_id | UUID | FK, Opcional | Referencia a trabajos_terminales.id |
| amistad_id | UUID | FK, Opcional | Referencia a amistades.id |
| equipo_id | UUID | FK, Opcional | Referencia a equipos.id |
| material_id | UUID | FK, Opcional | Referencia a materiales.id |
| clase_virtual_id | UUID | FK, Opcional | Referencia a clases_virtuales.id |
| tipo | VARCHAR(40) | NN | Tipo de notificación |
| titulo | VARCHAR(150) | NN | Título de la notificación |
| mensaje | TEXT | NN | Contenido de la notificación |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de generación |
| leido_en | TIMESTAMPTZ | Opcional | Fecha de lectura |

Tipos iniciales:

- solicitud_cita
- cita_aceptada
- cita_rechazada
- cita_cancelada
- propuesta_reagendacion
- reagendacion_aceptada
- reagendacion_rechazada
- recordatorio_cita
- solicitud_amistad
- amistad_aceptada
- actualizacion_equipo
- reunion_tt
- acuerdo_tt
- aviso_academico
- aviso_sistema
- clase_virtual_programada
- clase_virtual_modificada
- clase_virtual_cancelada
- material_publicado
- material_actualizado

Restricciones:

- Cada notificación tendrá un destinatario específico.
- El emisor podrá ser nulo cuando la notificación sea generada por el sistema.
- Únicamente el destinatario podrá consultar y marcar como leída su notificación.
- Una notificación podrá existir sin estar asociada a una cita.
- Los destinatarios de las notificaciones serán independientes de los participantes de una reunión.
- No se incluirá información sensible innecesaria en las notificaciones.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_notificaciones PRIMARY KEY (id)
CONSTRAINT ck_notificaciones_fecha_lectura_valida CHECK (leido_en >= creado_en)
CONSTRAINT fk_notificaciones_usuario_id_usuarios FOREIGN KEY(usuario_id) REFERENCES usuarios (id)
CONSTRAINT fk_notificaciones_emisor_id_usuarios FOREIGN KEY(emisor_id) REFERENCES usuarios (id)
CONSTRAINT fk_notificaciones_cita_id_citas FOREIGN KEY(cita_id) REFERENCES citas (id)
CONSTRAINT fk_notificaciones_tt_id_trabajos_terminales FOREIGN KEY(tt_id) REFERENCES trabajos_terminales (id)
CONSTRAINT fk_notificaciones_amistad_id_amistades FOREIGN KEY(amistad_id) REFERENCES amistades (id)
CONSTRAINT fk_notificaciones_equipo_id_equipos FOREIGN KEY(equipo_id) REFERENCES equipos (id)
CONSTRAINT fk_notificaciones_clase_virtual_id_clases_virtuales FOREIGN KEY(clase_virtual_id) REFERENCES clases_virtuales (id)
CONSTRAINT fk_notificaciones_material_id_materiales FOREIGN KEY(material_id) REFERENCES materiales (id)
```

### 13.2. dispositivos

`dispositivos(id, usuario_id, sesion_id, token_fcm, plataforma, activo, creado_en, actualizado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador del dispositivo registrado |
| usuario_id | UUID | FK, NN | Referencia a usuarios.id |
| sesion_id | UUID | FK, NN | Referencia a sesiones.id |
| token_fcm | TEXT | NN, UQ | Token de mensajería |
| plataforma | VARCHAR(20) | NN | Sistema operativo |
| activo | BOOLEAN | NN, DEFAULT TRUE | Estado del registro |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de registro |
| actualizado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Última actualización |

Restricciones:

- Un usuario podrá registrar varios dispositivos.
- La sesión deberá pertenecer al usuario asociado.
- Los tokens FCM deberán actualizarse cuando sean renovados.
- Los tokens inválidos deberán desactivarse.
- Al cerrar sesión deberá desactivarse el registro de notificaciones correspondiente.
- Los tokens FCM no serán visibles para otros usuarios.
- No se utilizarán identificadores permanentes de hardware.

- FK compuesta (sesion_id, usuario_id) hacia sesiones(id, usuario_id), con UNIQUE correspondiente en sesiones. Comprobar vigencia y revocación antes de enviar; reasociar token al iniciar sesión sin mantener acceso de la cuenta anterior.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_dispositivos PRIMARY KEY (id)
CONSTRAINT fk_dispositivos_sesion_usuario FOREIGN KEY(sesion_id, usuario_id) REFERENCES sesiones (id, usuario_id)
CONSTRAINT fk_dispositivos_usuario_id_usuarios FOREIGN KEY(usuario_id) REFERENCES usuarios (id)
CONSTRAINT uq_dispositivos_token_fcm UNIQUE (token_fcm)
```

### 13.3. preferencias_notificacion

`preferencias_notificacion(usuario_id, notificaciones_push, recordatorios_citas, avisos_amistad, avisos_equipos, avisos_tt, avisos_academicos, actualizado_en)`

**PK:** usuario_id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| usuario_id | UUID | PK, FK | Referencia a usuarios.id |
| notificaciones_push | BOOLEAN | NN, DEFAULT TRUE | Habilita notificaciones remotas |
| recordatorios_citas | BOOLEAN | NN, DEFAULT TRUE | Habilita recordatorios |
| avisos_amistad | BOOLEAN | NN, DEFAULT TRUE | Habilita avisos de amistad |
| avisos_equipos | BOOLEAN | NN, DEFAULT TRUE | Habilita avisos de equipos |
| avisos_tt | BOOLEAN | NN, DEFAULT TRUE | Habilita avisos de TT |
| avisos_academicos | BOOLEAN | NN, DEFAULT TRUE | Habilita avisos académicos |
| actualizado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Última modificación |

Restricciones:

- Cada usuario tendrá una configuración de preferencias.
- Las preferencias podrán modificarse desde el perfil.
- Desactivar las notificaciones remotas no eliminará el historial de notificaciones internas.
- El envío de notificaciones dependerá también de los permisos del sistema operativo.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_preferencias_notificacion PRIMARY KEY (usuario_id)
CONSTRAINT fk_preferencias_notificacion_usuario_id_usuarios FOREIGN KEY(usuario_id) REFERENCES usuarios (id)
```

### 13.4. recordatorios

`recordatorios(id, cita_id, usuario_id, anticipacion_minutos, programado_para, estado, creado_en, enviado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador del recordatorio |
| cita_id | UUID | FK, NN | Referencia a citas.id |
| usuario_id | UUID | FK, NN | Usuario destinatario |
| anticipacion_minutos | INTEGER | NN | Minutos de anticipación |
| programado_para | TIMESTAMPTZ | NN | Fecha y hora del recordatorio |
| estado | VARCHAR(20) | NN | Estado del recordatorio |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de creación |
| enviado_en | TIMESTAMPTZ | Opcional | Fecha de envío |

Estados:

- pendiente
- enviado
- cancelado
- fallido

Configuración inicial:

- Una semana antes: 10080 minutos.
- Un día antes: 1440 minutos.
- Treinta minutos antes: 30 minutos.

Restricciones:

- UNIQUE (cita_id, usuario_id, anticipacion_minutos).
- La anticipación deberá ser mayor que cero.
- El destinatario deberá participar en la cita.
- Los recordatorios se generarán para citas confirmadas.
- No se programarán recordatorios cuya fecha ya haya transcurrido.
- Al cancelar una cita deberán cancelarse sus recordatorios pendientes.
- Al aceptar una reagendación deberán actualizarse los recordatorios correspondientes.
- Se evitará la duplicación de recordatorios locales y remotos.
- El estado enviado no garantizará que el usuario haya recibido o leído la notificación.

- Estrategia inicial propuesta: recordatorios locales, sincronizados por id y horario; FCM para cambios de citas y avisos, no para duplicar el mismo recordatorio. estado y enviado_en describen únicamente envíos del servidor cuando se habiliten; no acreditan entrega local. Al reagendar, recalcular y reiniciar los recordatorios aplicables, cancelar los vencidos y sustituir los identificadores locales programados. FK compuesta (cita_id, usuario_id) hacia cita_participantes.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_recordatorios PRIMARY KEY (id)
CONSTRAINT uq_recordatorios_cita_usuario_anticipacion UNIQUE (cita_id, usuario_id, anticipacion_minutos)
CONSTRAINT fk_recordatorios_cita_participante FOREIGN KEY(cita_id, usuario_id) REFERENCES cita_participantes (cita_id, usuario_id)
CONSTRAINT ck_recordatorios_anticipacion_positiva CHECK (anticipacion_minutos > 0)
CONSTRAINT ck_recordatorios_estado_valido CHECK (estado IN ('pendiente', 'enviado', 'cancelado', 'fallido'))
CONSTRAINT ck_recordatorios_fecha_envio_valida CHECK (enviado_en >= creado_en)
CONSTRAINT ck_recordatorios_envio_valido CHECK (estado <> 'enviado' OR enviado_en IS NOT NULL)
```

### 14.1. clases_virtuales

`clases_virtuales(id, grupo_materia_id, profesor_id, horario_clase_id, fecha_sesion_original, titulo, descripcion, inicio, fin, plataforma, enlace_virtual, estado, creado_en, actualizado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador de la clase virtual |
| grupo_materia_id | UUID | FK, NN | Referencia a grupo_materia.id |
| profesor_id | UUID | FK, NN | Referencia a profesores.usuario_id |
| horario_clase_id | UUID | FK, Opcional | Referencia a horarios_clase.id |
| fecha_sesion_original | DATE | Opcional | Fecha local de la sesión presencial sustituida |
| titulo | VARCHAR(200) | NN | Título de la sesión |
| descripcion | TEXT | Opcional | Información adicional |
| inicio | TIMESTAMPTZ | NN | Fecha y hora de inicio |
| fin | TIMESTAMPTZ | NN | Fecha y hora de finalización |
| plataforma | VARCHAR(30) | NN | Plataforma de videoconferencia |
| enlace_virtual | TEXT | Opcional | Enlace de acceso |
| estado | VARCHAR(20) | NN | Estado de la sesión |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de registro |
| actualizado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Última modificación |

Plataformas iniciales:

- Google Meet
- Zoom
- Otra plataforma autorizada

Estados:

- programada
- cancelada
- finalizada

Restricciones:

- El profesor deberá estar autorizado para impartir la materia correspondiente.
- La fecha y hora de finalización deberán ser posteriores al inicio.
- Únicamente los alumnos inscritos y autorizados podrán consultar el enlace de acceso.
- Una clase virtual podrá sustituir una sesión presencial o representar una sesión adicional.
- Las clases virtuales deberán considerarse dentro de la agenda unificada del profesor.
- No se contabilizará dos veces una sesión cuando una clase virtual sustituya una clase presencial.
- Los alumnos recibirán avisos sobre la programación, modificación o cancelación de la sesión.
- Los enlaces de acceso deberán utilizar HTTPS.

- horario_clase_id y fecha_sesion_original deben existir juntos o ambos ser nulos. Validar día semanal, periodo y grupo_materia. Índice único parcial sobre (horario_clase_id, fecha_sesion_original) WHERE estado <> 'cancelada'. Al cancelar una sustitución, restaurar la sesión original solo tras verificar conflictos.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_clases_virtuales PRIMARY KEY (id)
CONSTRAINT uq_clases_virtuales_id_grupo_materia UNIQUE (id, grupo_materia_id)
CONSTRAINT fk_clases_virtuales_horario_grupo FOREIGN KEY(horario_clase_id, grupo_materia_id) REFERENCES horarios_clase (id, grupo_materia_id)
CONSTRAINT ck_clases_virtuales_intervalo_valido CHECK (fin > inicio)
CONSTRAINT ck_clases_virtuales_estado_valido CHECK (estado IN ('programada', 'cancelada', 'finalizada'))
CONSTRAINT ck_clases_virtuales_sustitucion_valida CHECK ((horario_clase_id IS NULL AND fecha_sesion_original IS NULL) OR (horario_clase_id IS NOT NULL AND fecha_sesion_original IS NOT NULL))
CONSTRAINT ck_clases_virtuales_enlace_https CHECK (enlace_virtual IS NULL OR enlace_virtual ~* '^https://[^[:space:]]+$')
CONSTRAINT fk_clases_virtuales_grupo_materia_id_grupo_materia FOREIGN KEY(grupo_materia_id) REFERENCES grupo_materia (id)
CONSTRAINT fk_clases_virtuales_profesor_id_profesores FOREIGN KEY(profesor_id) REFERENCES profesores (usuario_id)
CREATE UNIQUE INDEX uq_clases_virtuales_sesion_original ON clases_virtuales (horario_clase_id, fecha_sesion_original) WHERE estado <> 'cancelada'
```

### 14.2. materiales

`materiales(id, grupo_materia_id, clase_virtual_id, publicado_por_id, titulo, descripcion, tipo, nombre_archivo, clave_almacenamiento, url_externa, tipo_mime, tamanio_bytes, activo, creado_en, actualizado_en)`

**PK:** id.

| Atributo | Dominio SQL | Restricciones | Referencia / significado |
|---|---|---|---|
| id | UUID | PK | Identificador del material |
| grupo_materia_id | UUID | FK, NN | Referencia a grupo_materia.id |
| clase_virtual_id | UUID | FK, Opcional | Referencia a clases_virtuales.id |
| publicado_por_id | UUID | FK, NN | Referencia a profesores.usuario_id |
| titulo | VARCHAR(200) | NN | Título del recurso |
| descripcion | TEXT | Opcional | Descripción del contenido |
| tipo | VARCHAR(20) | NN | Archivo o enlace |
| nombre_archivo | VARCHAR(255) | Opcional | Nombre original del archivo |
| clave_almacenamiento | TEXT | Opcional | Identificador del archivo almacenado |
| url_externa | TEXT | Opcional | Dirección del recurso externo |
| tipo_mime | VARCHAR(100) | Opcional | Formato del archivo |
| tamanio_bytes | BIGINT | Opcional | Tamaño del archivo |
| activo | BOOLEAN | NN, DEFAULT TRUE | Disponibilidad del recurso |
| creado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Fecha de publicación |
| actualizado_en | TIMESTAMPTZ | NN, DEFAULT NOW() | Última modificación |

Tipos:

- archivo
- enlace

Restricciones:

- El profesor deberá estar autorizado para publicar materiales de la materia.
- Los materiales podrán asociarse a una clase virtual específica o directamente a la materia impartida.
- La clase virtual asociada deberá corresponder a la misma materia impartida.
- Los archivos deberán contar con una referencia de almacenamiento válida.
- Los recursos externos deberán contar con una URL válida.
- Un material deberá tener exactamente una fuente: archivo almacenado o enlace externo.
- El tamaño del archivo deberá ser positivo cuando corresponda.
- Se validarán los formatos y tamaños permitidos.
- Únicamente los usuarios autorizados podrán consultar o descargar los materiales.
- Los archivos no se almacenarán directamente como contenido binario en PostgreSQL.
- La eliminación de materiales deberá considerar tanto el registro de la base de datos como el archivo almacenado.

- CHECK según tipo: archivo requiere clave_almacenamiento, nombre_archivo y tamanio_bytes positivo, sin url_externa; enlace requiere url_externa y no admite metadatos de archivo. Validar HTTPS y autorización de acceso.

**Restricciones físicas del ORM (SQL exportado):**

```sql
CONSTRAINT pk_materiales PRIMARY KEY (id)
CONSTRAINT fk_materiales_clase_virtual_grupo FOREIGN KEY(clase_virtual_id, grupo_materia_id) REFERENCES clases_virtuales (id, grupo_materia_id)
CONSTRAINT ck_materiales_tipo_valido CHECK (tipo IN ('archivo', 'enlace'))
CONSTRAINT ck_materiales_fuente_valida CHECK ((tipo = 'archivo' AND clave_almacenamiento IS NOT NULL AND nombre_archivo IS NOT NULL AND tamanio_bytes IS NOT NULL AND tamanio_bytes > 0 AND url_externa IS NULL) OR (tipo = 'enlace' AND url_externa IS NOT NULL AND clave_almacenamiento IS NULL AND nombre_archivo IS NULL AND tipo_mime IS NULL AND tamanio_bytes IS NULL))
CONSTRAINT ck_materiales_url_https CHECK (url_externa IS NULL OR url_externa ~* '^https://[^[:space:]]+$')
CONSTRAINT fk_materiales_grupo_materia_id_grupo_materia FOREIGN KEY(grupo_materia_id) REFERENCES grupo_materia (id)
CONSTRAINT fk_materiales_publicado_por_id_profesores FOREIGN KEY(publicado_por_id) REFERENCES profesores (usuario_id)
```

## Integridad transversal

- Aplicar CHECK explícitos para estados, fechas, contadores y valores enumerados; NN para campos obligatorios. Las reglas entre tablas se validarán con FK compuestas, transacciones y triggers cuando corresponda, no con CHECK que consulte otras tablas.
- Indexar FK y consultas frecuentes por usuario, periodo, profesor, estado e intervalo. Actualizar actualizado_en en cada modificación.
- Usar ON DELETE RESTRICT para registros académicos e históricos; definir borrado de datos personales y dependencias efímeras conforme a autorización y política de conservación. No eliminar historial por cascada indiscriminada.
- Validar cupos TT y equipos bajo bloqueo de la entidad principal. Las reglas de activación se comprueban al finalizar la transacción.
- Pendientes: autorización SAES, identidad docente, calendario oficial y excepciones, claves y equivalencias curriculares, límites de citas, invitaciones y cupos de equipos, cambios de roles TT, políticas de cancelación, QR, almacenamiento y notificaciones remotas. No se consideran resueltos por este diseño.
- El diseño de 52 tablas es preliminar; las restricciones aún deben implementarse y probarse en PostgreSQL.

## Orden lógico de implementación

Crear primero catálogos y usuarios, después asignaciones académicas, equipos y TT, luego citas, clases virtuales, reservas y notificaciones. Resolver dependencias circulares mediante creación de restricciones FK en una segunda operación cuando sea necesario. El orden exacto se determinará a partir de las FK declaradas en SQLAlchemy.

Las referencias descritas en lenguaje natural deberán traducirse a FK explícitas durante la implementación; no se presume que las restricciones ya estén ejecutadas.
