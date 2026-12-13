BEGIN;

CREATE TABLE alembic_version (
    version_num VARCHAR(32) NOT NULL, 
    CONSTRAINT alembic_version_pkc PRIMARY KEY (version_num)
);

-- Running upgrade  -> 4523091bedc7

CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE carreras (
    id UUID NOT NULL, 
    clave VARCHAR(10) NOT NULL, 
    nombre VARCHAR(150) NOT NULL, 
    activo BOOLEAN DEFAULT true NOT NULL, 
    CONSTRAINT pk_carreras PRIMARY KEY (id), 
    CONSTRAINT uq_carreras_clave UNIQUE (clave)
);

CREATE TABLE edificios (
    id UUID NOT NULL, 
    codigo VARCHAR(20) NOT NULL, 
    nombre VARCHAR(150) NOT NULL, 
    descripcion TEXT, 
    activo BOOLEAN DEFAULT true NOT NULL, 
    CONSTRAINT pk_edificios PRIMARY KEY (id), 
    CONSTRAINT uq_edificios_codigo UNIQUE (codigo)
);

CREATE TABLE materias (
    id UUID NOT NULL, 
    nombre VARCHAR(250) NOT NULL, 
    descripcion TEXT, 
    activo BOOLEAN DEFAULT true NOT NULL, 
    CONSTRAINT pk_materias PRIMARY KEY (id)
);

CREATE TABLE periodos_escolares (
    id UUID NOT NULL, 
    codigo VARCHAR(10) NOT NULL, 
    fecha_inicio DATE NOT NULL, 
    fecha_fin DATE NOT NULL, 
    estado VARCHAR(20) NOT NULL, 
    CONSTRAINT pk_periodos_escolares PRIMARY KEY (id), 
    CONSTRAINT ck_periodos_escolares_estado_valido CHECK (estado IN ('programado', 'vigente', 'finalizado')), 
    CONSTRAINT ck_periodos_escolares_fechas_validas CHECK (fecha_fin > fecha_inicio), 
    CONSTRAINT uq_periodos_escolares_codigo UNIQUE (codigo)
);

CREATE TABLE usuarios (
    id UUID NOT NULL, 
    nombre_completo VARCHAR(200) NOT NULL, 
    apodo VARCHAR(80), 
    correo_institucional VARCHAR(254) NOT NULL, 
    password_hash TEXT NOT NULL, 
    telefono VARCHAR(20), 
    foto_url TEXT, 
    genero VARCHAR(30), 
    rol VARCHAR(20) NOT NULL, 
    correo_verificado BOOLEAN DEFAULT false NOT NULL, 
    activo BOOLEAN DEFAULT true NOT NULL, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    CONSTRAINT pk_usuarios PRIMARY KEY (id), 
    CONSTRAINT ck_usuarios_rol_valido CHECK (rol IN ('alumno', 'profesor'))
);

CREATE UNIQUE INDEX uq_usuarios_correo_institucional_lower ON usuarios (lower(correo_institucional));

CREATE TABLE espacios (
    id UUID NOT NULL, 
    edificio_id UUID, 
    codigo VARCHAR(30) NOT NULL, 
    nombre VARCHAR(150) NOT NULL, 
    piso SMALLINT, 
    tipo VARCHAR(30) NOT NULL, 
    descripcion TEXT, 
    activo BOOLEAN DEFAULT true NOT NULL, 
    CONSTRAINT pk_espacios PRIMARY KEY (id), 
    CONSTRAINT ck_espacios_tipo_valido CHECK (tipo IN ('salon', 'laboratorio', 'cubiculo', 'oficina', 'auditorio', 'punto_encuentro', 'otro')), 
    CONSTRAINT fk_espacios_edificio_id_edificios FOREIGN KEY(edificio_id) REFERENCES edificios (id), 
    CONSTRAINT uq_espacios_codigo UNIQUE (codigo)
);

CREATE TABLE grupos (
    id UUID NOT NULL, 
    periodo_id UUID NOT NULL, 
    carrera_id UUID NOT NULL, 
    codigo VARCHAR(20) NOT NULL, 
    turno VARCHAR(20), 
    activo BOOLEAN DEFAULT true NOT NULL, 
    CONSTRAINT pk_grupos PRIMARY KEY (id), 
    CONSTRAINT fk_grupos_carrera_id_carreras FOREIGN KEY(carrera_id) REFERENCES carreras (id), 
    CONSTRAINT fk_grupos_periodo_id_periodos_escolares FOREIGN KEY(periodo_id) REFERENCES periodos_escolares (id), 
    CONSTRAINT uq_grupos_periodo_carrera_codigo UNIQUE (periodo_id, carrera_id, codigo)
);

CREATE TABLE grupos_seguimiento (
    id UUID NOT NULL, 
    periodo_id UUID NOT NULL, 
    codigo VARCHAR(30) NOT NULL, 
    etapa SMALLINT NOT NULL, 
    activo BOOLEAN DEFAULT false NOT NULL, 
    CONSTRAINT pk_grupos_seguimiento PRIMARY KEY (id), 
    CONSTRAINT ck_grupos_seguimiento_etapa_valida CHECK (etapa IN (1, 2)), 
    CONSTRAINT fk_grupos_seguimiento_periodo_id_periodos_escolares FOREIGN KEY(periodo_id) REFERENCES periodos_escolares (id), 
    CONSTRAINT uq_grupos_seguimiento_periodo_codigo_etapa UNIQUE (periodo_id, codigo, etapa)
);

CREATE TABLE planes_estudio (
    id UUID NOT NULL, 
    carrera_id UUID NOT NULL, 
    anio SMALLINT NOT NULL, 
    organizacion VARCHAR(10) NOT NULL, 
    cantidad_etapas SMALLINT NOT NULL, 
    creditos_totales NUMERIC(6, 2), 
    activo BOOLEAN DEFAULT true NOT NULL, 
    CONSTRAINT pk_planes_estudio PRIMARY KEY (id), 
    CONSTRAINT ck_planes_estudio_organizacion_valida CHECK (organizacion IN ('nivel', 'semestre')), 
    CONSTRAINT ck_planes_estudio_cantidad_etapas_positiva CHECK (cantidad_etapas > 0), 
    CONSTRAINT fk_planes_estudio_carrera_id_carreras FOREIGN KEY(carrera_id) REFERENCES carreras (id), 
    CONSTRAINT uq_planes_estudio_carrera_anio UNIQUE (carrera_id, anio)
);

CREATE TABLE preferencias_notificacion (
    usuario_id UUID NOT NULL, 
    notificaciones_push BOOLEAN DEFAULT true NOT NULL, 
    recordatorios_citas BOOLEAN DEFAULT true NOT NULL, 
    avisos_amistad BOOLEAN DEFAULT true NOT NULL, 
    avisos_equipos BOOLEAN DEFAULT true NOT NULL, 
    avisos_tt BOOLEAN DEFAULT true NOT NULL, 
    avisos_academicos BOOLEAN DEFAULT true NOT NULL, 
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    CONSTRAINT pk_preferencias_notificacion PRIMARY KEY (usuario_id), 
    CONSTRAINT fk_preferencias_notificacion_usuario_id_usuarios FOREIGN KEY(usuario_id) REFERENCES usuarios (id)
);

CREATE TABLE sesiones (
    id UUID NOT NULL, 
    usuario_id UUID NOT NULL, 
    refresh_token_hash TEXT NOT NULL, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    expira_en TIMESTAMP WITH TIME ZONE NOT NULL, 
    revocado_en TIMESTAMP WITH TIME ZONE, 
    CONSTRAINT pk_sesiones PRIMARY KEY (id), 
    CONSTRAINT ck_sesiones_expiracion_valida CHECK (expira_en > creado_en), 
    CONSTRAINT ck_sesiones_revocacion_valida CHECK (revocado_en >= creado_en), 
    CONSTRAINT fk_sesiones_usuario_id_usuarios FOREIGN KEY(usuario_id) REFERENCES usuarios (id), 
    CONSTRAINT uq_sesiones_id_usuario UNIQUE (id, usuario_id), 
    CONSTRAINT uq_sesiones_refresh_token_hash UNIQUE (refresh_token_hash)
);

CREATE TABLE tokens_accion (
    id UUID NOT NULL, 
    usuario_id UUID NOT NULL, 
    token_hash TEXT NOT NULL, 
    tipo VARCHAR(30) NOT NULL, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    expira_en TIMESTAMP WITH TIME ZONE NOT NULL, 
    utilizado_en TIMESTAMP WITH TIME ZONE, 
    revocado_en TIMESTAMP WITH TIME ZONE, 
    CONSTRAINT pk_tokens_accion PRIMARY KEY (id), 
    CONSTRAINT ck_tokens_accion_tipo_valido CHECK (tipo IN ('verificar_correo', 'recuperar_password')), 
    CONSTRAINT ck_tokens_accion_expiracion_valida CHECK (expira_en > creado_en), 
    CONSTRAINT ck_tokens_accion_revocacion_valida CHECK (revocado_en >= creado_en), 
    CONSTRAINT ck_tokens_accion_utilizacion_valida CHECK (utilizado_en >= creado_en), 
    CONSTRAINT fk_tokens_accion_usuario_id_usuarios FOREIGN KEY(usuario_id) REFERENCES usuarios (id), 
    CONSTRAINT uq_tokens_accion_token_hash UNIQUE (token_hash)
);

CREATE TABLE trabajos_terminales (
    id UUID NOT NULL, 
    numero_tt VARCHAR(30) NOT NULL, 
    titulo VARCHAR(500) NOT NULL, 
    descripcion TEXT, 
    periodo_inicio_id UUID NOT NULL, 
    estado VARCHAR(20) NOT NULL, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    CONSTRAINT pk_trabajos_terminales PRIMARY KEY (id), 
    CONSTRAINT ck_trabajos_terminales_estado_valido CHECK (estado IN ('borrador', 'activo', 'finalizado', 'cancelado')), 
    CONSTRAINT fk_trabajos_terminales_periodo_inicio_id_periodos_escolares FOREIGN KEY(periodo_inicio_id) REFERENCES periodos_escolares (id), 
    CONSTRAINT uq_trabajos_terminales_numero_tt UNIQUE (numero_tt)
);

CREATE TABLE verificaciones_institucionales (
    id UUID NOT NULL, 
    usuario_id UUID NOT NULL, 
    periodo_id UUID, 
    tipo VARCHAR(40) NOT NULL, 
    estado VARCHAR(20) NOT NULL, 
    metodo VARCHAR(30) NOT NULL, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    verificado_en TIMESTAMP WITH TIME ZONE, 
    vigente_hasta TIMESTAMP WITH TIME ZONE, 
    CONSTRAINT pk_verificaciones_institucionales PRIMARY KEY (id), 
    CONSTRAINT ck_verificaciones_institucionales_estado_valido CHECK (estado IN ('pendiente', 'aprobada', 'rechazada', 'expirada')), 
    CONSTRAINT ck_verificaciones_institucionales_periodo_inscripcion_requerido CHECK (tipo <> 'inscripcion_escolar' OR periodo_id IS NOT NULL), 
    CONSTRAINT ck_verificaciones_institucionales_tipo_valido CHECK (tipo IN ('identidad_alumno', 'inscripcion_escolar', 'identidad_profesor')), 
    CONSTRAINT fk_verificaciones_institucionales_periodo_id_periodos_escolares FOREIGN KEY(periodo_id) REFERENCES periodos_escolares (id), 
    CONSTRAINT fk_verificaciones_institucionales_usuario_id_usuarios FOREIGN KEY(usuario_id) REFERENCES usuarios (id)
);

CREATE TABLE alumnos (
    usuario_id UUID NOT NULL, 
    boleta VARCHAR(10) NOT NULL, 
    plan_estudio_id UUID NOT NULL, 
    etapa_actual SMALLINT, 
    turno VARCHAR(20), 
    trabaja BOOLEAN DEFAULT false NOT NULL, 
    horario_laboral TEXT, 
    CONSTRAINT pk_alumnos PRIMARY KEY (usuario_id), 
    CONSTRAINT ck_alumnos_boleta_formato CHECK (boleta ~ '^[0-9]{10}$'), 
    CONSTRAINT ck_alumnos_etapa_actual_positiva CHECK (etapa_actual > 0), 
    CONSTRAINT fk_alumnos_plan_estudio_id_planes_estudio FOREIGN KEY(plan_estudio_id) REFERENCES planes_estudio (id), 
    CONSTRAINT fk_alumnos_usuario_id_usuarios FOREIGN KEY(usuario_id) REFERENCES usuarios (id), 
    CONSTRAINT uq_alumnos_boleta UNIQUE (boleta)
);

CREATE TABLE dispositivos (
    id UUID NOT NULL, 
    usuario_id UUID NOT NULL, 
    sesion_id UUID NOT NULL, 
    token_fcm TEXT NOT NULL, 
    plataforma VARCHAR(20) NOT NULL, 
    activo BOOLEAN DEFAULT true NOT NULL, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    CONSTRAINT pk_dispositivos PRIMARY KEY (id), 
    CONSTRAINT fk_dispositivos_sesion_usuario FOREIGN KEY(sesion_id, usuario_id) REFERENCES sesiones (id, usuario_id), 
    CONSTRAINT fk_dispositivos_usuario_id_usuarios FOREIGN KEY(usuario_id) REFERENCES usuarios (id), 
    CONSTRAINT uq_dispositivos_token_fcm UNIQUE (token_fcm)
);

CREATE TABLE plan_materias (
    id UUID NOT NULL, 
    plan_estudio_id UUID NOT NULL, 
    materia_id UUID NOT NULL, 
    clave_institucional VARCHAR(30), 
    etapa_curricular SMALLINT NOT NULL, 
    creditos NUMERIC(6, 2), 
    horas_teoria NUMERIC(5, 2), 
    horas_practica NUMERIC(5, 2), 
    tipo VARCHAR(20) NOT NULL, 
    CONSTRAINT pk_plan_materias PRIMARY KEY (id), 
    CONSTRAINT ck_plan_materias_tipo_valido CHECK (tipo IN ('obligatoria', 'optativa', 'electiva')), 
    CONSTRAINT ck_plan_materias_creditos_no_negativos CHECK (creditos >= 0), 
    CONSTRAINT ck_plan_materias_etapa_positiva CHECK (etapa_curricular > 0), 
    CONSTRAINT ck_plan_materias_horas_practica_no_negativas CHECK (horas_practica >= 0), 
    CONSTRAINT ck_plan_materias_horas_teoria_no_negativas CHECK (horas_teoria >= 0), 
    CONSTRAINT fk_plan_materias_materia_id_materias FOREIGN KEY(materia_id) REFERENCES materias (id), 
    CONSTRAINT fk_plan_materias_plan_estudio_id_planes_estudio FOREIGN KEY(plan_estudio_id) REFERENCES planes_estudio (id), 
    CONSTRAINT uq_plan_materias_plan_clave UNIQUE (plan_estudio_id, clave_institucional), 
    CONSTRAINT uq_plan_materias_plan_materia_etapa UNIQUE (plan_estudio_id, materia_id, etapa_curricular)
);

CREATE TABLE profesores (
    usuario_id UUID NOT NULL, 
    numero_empleado VARCHAR(10) NOT NULL, 
    espacio_atencion_id UUID, 
    ubicacion_atencion VARCHAR(250), 
    CONSTRAINT pk_profesores PRIMARY KEY (usuario_id), 
    CONSTRAINT ck_profesores_numero_empleado_formato CHECK (numero_empleado ~ '^[A-Za-z0-9]{4,10}$'), 
    CONSTRAINT fk_profesores_espacio_atencion_id_espacios FOREIGN KEY(espacio_atencion_id) REFERENCES espacios (id), 
    CONSTRAINT fk_profesores_usuario_id_usuarios FOREIGN KEY(usuario_id) REFERENCES usuarios (id), 
    CONSTRAINT uq_profesores_numero_empleado UNIQUE (numero_empleado)
);

CREATE TABLE trayectorias_optativas (
    id UUID NOT NULL, 
    plan_estudio_id UUID NOT NULL, 
    nombre VARCHAR(200) NOT NULL, 
    descripcion TEXT, 
    CONSTRAINT pk_trayectorias_optativas PRIMARY KEY (id), 
    CONSTRAINT fk_trayectorias_optativas_plan_estudio_id_planes_estudio FOREIGN KEY(plan_estudio_id) REFERENCES planes_estudio (id), 
    CONSTRAINT uq_trayectorias_optativas_plan_nombre UNIQUE (plan_estudio_id, nombre)
);

CREATE TABLE amistades (
    id UUID NOT NULL, 
    solicitante_id UUID NOT NULL, 
    destinatario_id UUID NOT NULL, 
    estado VARCHAR(20) NOT NULL, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    respondido_en TIMESTAMP WITH TIME ZONE, 
    CONSTRAINT pk_amistades PRIMARY KEY (id), 
    CONSTRAINT ck_amistades_estado_valido CHECK (estado IN ('pendiente', 'aceptada', 'rechazada', 'eliminada')), 
    CONSTRAINT ck_amistades_fecha_respuesta_valida CHECK (respondido_en >= creado_en), 
    CONSTRAINT ck_amistades_usuarios_diferentes CHECK (solicitante_id <> destinatario_id), 
    CONSTRAINT fk_amistades_destinatario_id_alumnos FOREIGN KEY(destinatario_id) REFERENCES alumnos (usuario_id), 
    CONSTRAINT fk_amistades_solicitante_id_alumnos FOREIGN KEY(solicitante_id) REFERENCES alumnos (usuario_id)
);

CREATE UNIQUE INDEX uq_amistades_par_alumnos ON amistades (least(solicitante_id, destinatario_id), greatest(solicitante_id, destinatario_id));

CREATE TABLE codigos_amistad (
    id UUID NOT NULL, 
    alumno_id UUID NOT NULL, 
    codigo VARCHAR(20) NOT NULL, 
    activo BOOLEAN DEFAULT true NOT NULL, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    CONSTRAINT pk_codigos_amistad PRIMARY KEY (id), 
    CONSTRAINT fk_codigos_amistad_alumno_id_alumnos FOREIGN KEY(alumno_id) REFERENCES alumnos (usuario_id), 
    CONSTRAINT uq_codigos_amistad_codigo UNIQUE (codigo)
);

CREATE UNIQUE INDEX uq_codigos_amistad_alumno_activo ON codigos_amistad (alumno_id) WHERE activo = true;

CREATE TABLE disponibilidad_profesor (
    id UUID NOT NULL, 
    profesor_id UUID NOT NULL, 
    periodo_id UUID NOT NULL, 
    acepta_citas BOOLEAN DEFAULT true NOT NULL, 
    duracion_preferida_minutos SMALLINT, 
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    CONSTRAINT pk_disponibilidad_profesor PRIMARY KEY (id), 
    CONSTRAINT ck_disponibilidad_profesor_duracion_positiva CHECK (duracion_preferida_minutos > 0), 
    CONSTRAINT fk_disponibilidad_profesor_periodo_id_periodos_escolares FOREIGN KEY(periodo_id) REFERENCES periodos_escolares (id), 
    CONSTRAINT fk_disponibilidad_profesor_profesor_id_profesores FOREIGN KEY(profesor_id) REFERENCES profesores (usuario_id), 
    CONSTRAINT uq_disponibilidad_profesor_periodo UNIQUE (profesor_id, periodo_id)
);

CREATE TABLE docentes_pendientes_vinculacion (
    id UUID NOT NULL, 
    nombre_reportado VARCHAR(250) NOT NULL, 
    profesor_id UUID, 
    estado VARCHAR(20) NOT NULL, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    vinculado_en TIMESTAMP WITH TIME ZONE, 
    CONSTRAINT pk_docentes_pendientes_vinculacion PRIMARY KEY (id), 
    CONSTRAINT ck_docentes_pendientes_vinculacion_vinculacion_valida CHECK (estado <> 'vinculado' OR (profesor_id IS NOT NULL AND vinculado_en IS NOT NULL)), 
    CONSTRAINT ck_docentes_pendientes_vinculacion_estado_valido CHECK (estado IN ('pendiente', 'vinculado', 'descartado')), 
    CONSTRAINT ck_docentes_pendientes_vinculacion_fecha_vinculacion_valida CHECK (vinculado_en >= creado_en), 
    CONSTRAINT fk_docentes_pendientes_vinculacion_profesor_id_profesores FOREIGN KEY(profesor_id) REFERENCES profesores (usuario_id)
);

CREATE TABLE excepciones_disponibilidad (
    id UUID NOT NULL, 
    profesor_id UUID NOT NULL, 
    inicio TIMESTAMP WITH TIME ZONE NOT NULL, 
    fin TIMESTAMP WITH TIME ZONE NOT NULL, 
    tipo VARCHAR(30) NOT NULL, 
    motivo VARCHAR(250), 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    CONSTRAINT pk_excepciones_disponibilidad PRIMARY KEY (id), 
    CONSTRAINT ck_excepciones_disponibilidad_tipo_valido CHECK (tipo IN ('bloqueo', 'disponibilidad_adicional')), 
    CONSTRAINT ck_excepciones_disponibilidad_intervalo_valido CHECK (fin > inicio), 
    CONSTRAINT fk_excepciones_disponibilidad_profesor_id_profesores FOREIGN KEY(profesor_id) REFERENCES profesores (usuario_id)
);

CREATE TABLE grupo_seguimiento_profesores (
    grupo_seguimiento_id UUID NOT NULL, 
    profesor_id UUID NOT NULL, 
    asignado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    CONSTRAINT pk_grupo_seguimiento_profesores PRIMARY KEY (grupo_seguimiento_id, profesor_id), 
    CONSTRAINT fk_grupo_seguimiento_profesores_grupo_seguimiento_id_gr_6408 FOREIGN KEY(grupo_seguimiento_id) REFERENCES grupos_seguimiento (id), 
    CONSTRAINT fk_grupo_seguimiento_profesores_profesor_id_profesores FOREIGN KEY(profesor_id) REFERENCES profesores (usuario_id)
);

CREATE TABLE importaciones_horario (
    id UUID NOT NULL, 
    alumno_id UUID NOT NULL, 
    periodo_id UUID, 
    metodo VARCHAR(30) NOT NULL, 
    estado VARCHAR(20) NOT NULL, 
    fuente_verificada BOOLEAN DEFAULT false NOT NULL, 
    materias_detectadas INTEGER DEFAULT 0 NOT NULL, 
    inscripciones_procesadas INTEGER DEFAULT 0 NOT NULL, 
    detalle_resultado TEXT, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    finalizado_en TIMESTAMP WITH TIME ZONE, 
    CONSTRAINT pk_importaciones_horario PRIMARY KEY (id), 
    CONSTRAINT ck_importaciones_horario_estado_valido CHECK (estado IN ('pendiente', 'procesando', 'completada', 'revision_requerida', 'fallida')), 
    CONSTRAINT ck_importaciones_horario_metodo_valido CHECK (metodo IN ('qr_camara', 'qr_pdf', 'texto_pdf')), 
    CONSTRAINT ck_importaciones_horario_fecha_finalizacion_valida CHECK (finalizado_en >= creado_en), 
    CONSTRAINT ck_importaciones_horario_inscripciones_no_negativas CHECK (inscripciones_procesadas >= 0), 
    CONSTRAINT ck_importaciones_horario_materias_no_negativas CHECK (materias_detectadas >= 0), 
    CONSTRAINT fk_importaciones_horario_alumno_id_alumnos FOREIGN KEY(alumno_id) REFERENCES alumnos (usuario_id), 
    CONSTRAINT fk_importaciones_horario_periodo_id_periodos_escolares FOREIGN KEY(periodo_id) REFERENCES periodos_escolares (id)
);

CREATE TABLE permisos_horario (
    id UUID NOT NULL, 
    propietario_id UUID NOT NULL, 
    destinatario_id UUID NOT NULL, 
    compartir_clases BOOLEAN DEFAULT false NOT NULL, 
    compartir_disponibilidad BOOLEAN DEFAULT false NOT NULL, 
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    CONSTRAINT pk_permisos_horario PRIMARY KEY (id), 
    CONSTRAINT ck_permisos_horario_usuarios_diferentes CHECK (propietario_id <> destinatario_id), 
    CONSTRAINT fk_permisos_horario_destinatario_id_alumnos FOREIGN KEY(destinatario_id) REFERENCES alumnos (usuario_id), 
    CONSTRAINT fk_permisos_horario_propietario_id_alumnos FOREIGN KEY(propietario_id) REFERENCES alumnos (usuario_id), 
    CONSTRAINT uq_permisos_horario_propietario_destinatario UNIQUE (propietario_id, destinatario_id)
);

CREATE TABLE seriaciones (
    materia_previa_id UUID NOT NULL, 
    materia_posterior_id UUID NOT NULL, 
    CONSTRAINT pk_seriaciones PRIMARY KEY (materia_previa_id, materia_posterior_id), 
    CONSTRAINT ck_seriaciones_materias_diferentes CHECK (materia_previa_id <> materia_posterior_id), 
    CONSTRAINT fk_seriaciones_materia_posterior_id_plan_materias FOREIGN KEY(materia_posterior_id) REFERENCES plan_materias (id), 
    CONSTRAINT fk_seriaciones_materia_previa_id_plan_materias FOREIGN KEY(materia_previa_id) REFERENCES plan_materias (id)
);

CREATE TABLE trayectoria_materias (
    trayectoria_id UUID NOT NULL, 
    plan_materia_id UUID NOT NULL, 
    orden SMALLINT NOT NULL, 
    CONSTRAINT pk_trayectoria_materias PRIMARY KEY (trayectoria_id, plan_materia_id), 
    CONSTRAINT fk_trayectoria_materias_plan_materia_id_plan_materias FOREIGN KEY(plan_materia_id) REFERENCES plan_materias (id), 
    CONSTRAINT fk_trayectoria_materias_trayectoria_id_trayectorias_optativas FOREIGN KEY(trayectoria_id) REFERENCES trayectorias_optativas (id)
);

CREATE TABLE tt_integrantes (
    id UUID NOT NULL, 
    tt_id UUID NOT NULL, 
    alumno_id UUID NOT NULL, 
    es_lider BOOLEAN DEFAULT false NOT NULL, 
    incorporado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    retirado_en TIMESTAMP WITH TIME ZONE, 
    CONSTRAINT pk_tt_integrantes PRIMARY KEY (id), 
    CONSTRAINT ck_tt_integrantes_fecha_retiro_valida CHECK (retirado_en >= incorporado_en), 
    CONSTRAINT fk_tt_integrantes_alumno_id_alumnos FOREIGN KEY(alumno_id) REFERENCES alumnos (usuario_id), 
    CONSTRAINT fk_tt_integrantes_tt_id_trabajos_terminales FOREIGN KEY(tt_id) REFERENCES trabajos_terminales (id)
);

CREATE UNIQUE INDEX uq_tt_integrantes_activos ON tt_integrantes (tt_id, alumno_id) WHERE retirado_en IS NULL;

CREATE UNIQUE INDEX uq_tt_integrantes_lider_activo ON tt_integrantes (tt_id) WHERE es_lider = true AND retirado_en IS NULL;

CREATE TABLE tt_profesores (
    id UUID NOT NULL, 
    tt_id UUID NOT NULL, 
    profesor_id UUID NOT NULL, 
    rol VARCHAR(20) NOT NULL, 
    asignado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    retirado_en TIMESTAMP WITH TIME ZONE, 
    CONSTRAINT pk_tt_profesores PRIMARY KEY (id), 
    CONSTRAINT ck_tt_profesores_rol_valido CHECK (rol IN ('director', 'sinodal', 'seguimiento')), 
    CONSTRAINT ck_tt_profesores_fecha_retiro_valida CHECK (retirado_en >= asignado_en), 
    CONSTRAINT fk_tt_profesores_profesor_id_profesores FOREIGN KEY(profesor_id) REFERENCES profesores (usuario_id), 
    CONSTRAINT fk_tt_profesores_tt_id_trabajos_terminales FOREIGN KEY(tt_id) REFERENCES trabajos_terminales (id), 
    CONSTRAINT uq_tt_profesores_id_tt UNIQUE (id, tt_id)
);

CREATE UNIQUE INDEX uq_tt_profesores_activos ON tt_profesores (tt_id, profesor_id) WHERE retirado_en IS NULL;

CREATE UNIQUE INDEX uq_tt_profesores_seguimiento_activo ON tt_profesores (tt_id) WHERE rol = 'seguimiento' AND retirado_en IS NULL;

CREATE TABLE franjas_disponibilidad (
    id UUID NOT NULL, 
    disponibilidad_id UUID NOT NULL, 
    dia_semana SMALLINT NOT NULL, 
    hora_inicio TIME WITHOUT TIME ZONE NOT NULL, 
    hora_fin TIME WITHOUT TIME ZONE NOT NULL, 
    modalidad VARCHAR(20) NOT NULL, 
    espacio_id UUID, 
    ubicacion_adicional VARCHAR(250), 
    activo BOOLEAN DEFAULT true NOT NULL, 
    CONSTRAINT pk_franjas_disponibilidad PRIMARY KEY (id), 
    CONSTRAINT ex_franjas_disponibilidad_superpuestas EXCLUDE USING gist (disponibilidad_id WITH =, dia_semana WITH =, numrange(EXTRACT(EPOCH FROM hora_inicio), EXTRACT(EPOCH FROM hora_fin), '[)') WITH &&) WHERE (activo = true), 
    CONSTRAINT ck_franjas_disponibilidad_modalidad_valida CHECK (modalidad IN ('presencial', 'virtual', 'ambas')), 
    CONSTRAINT ck_franjas_disponibilidad_dia_semana_valido CHECK (dia_semana BETWEEN 1 AND 5), 
    CONSTRAINT ck_franjas_disponibilidad_horario_valido CHECK (hora_fin > hora_inicio), 
    CONSTRAINT fk_franjas_disponibilidad_disponibilidad_id_disponibili_42ae FOREIGN KEY(disponibilidad_id) REFERENCES disponibilidad_profesor (id), 
    CONSTRAINT fk_franjas_disponibilidad_espacio_id_espacios FOREIGN KEY(espacio_id) REFERENCES espacios (id)
);

CREATE TABLE grupo_materia (
    id UUID NOT NULL, 
    grupo_id UUID NOT NULL, 
    plan_materia_id UUID NOT NULL, 
    profesor_id UUID, 
    docente_pendiente_id UUID, 
    activo BOOLEAN DEFAULT true NOT NULL, 
    CONSTRAINT pk_grupo_materia PRIMARY KEY (id), 
    CONSTRAINT ck_grupo_materia_referencia_docente_unica CHECK (num_nonnulls(profesor_id, docente_pendiente_id) = 1), 
    CONSTRAINT fk_grupo_materia_docente_pendiente_id_docentes_pendient_4e85 FOREIGN KEY(docente_pendiente_id) REFERENCES docentes_pendientes_vinculacion (id), 
    CONSTRAINT fk_grupo_materia_grupo_id_grupos FOREIGN KEY(grupo_id) REFERENCES grupos (id), 
    CONSTRAINT fk_grupo_materia_plan_materia_id_plan_materias FOREIGN KEY(plan_materia_id) REFERENCES plan_materias (id), 
    CONSTRAINT fk_grupo_materia_profesor_id_profesores FOREIGN KEY(profesor_id) REFERENCES profesores (usuario_id), 
    CONSTRAINT uq_grupo_materia_grupo_plan_materia UNIQUE (grupo_id, plan_materia_id)
);

CREATE TABLE tt_seguimiento (
    id UUID NOT NULL, 
    tt_id UUID NOT NULL, 
    grupo_seguimiento_id UUID NOT NULL, 
    tt_profesor_id UUID NOT NULL, 
    asignado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    finalizado_en TIMESTAMP WITH TIME ZONE, 
    CONSTRAINT pk_tt_seguimiento PRIMARY KEY (id), 
    CONSTRAINT ck_tt_seguimiento_fecha_finalizacion_valida CHECK (finalizado_en >= asignado_en), 
    CONSTRAINT fk_tt_seguimiento_grupo_seguimiento_id_grupos_seguimiento FOREIGN KEY(grupo_seguimiento_id) REFERENCES grupos_seguimiento (id), 
    CONSTRAINT fk_tt_seguimiento_tt_id_trabajos_terminales FOREIGN KEY(tt_id) REFERENCES trabajos_terminales (id), 
    CONSTRAINT fk_tt_seguimiento_profesor_tt FOREIGN KEY(tt_profesor_id, tt_id) REFERENCES tt_profesores (id, tt_id)
);

CREATE UNIQUE INDEX uq_tt_seguimiento_vigente ON tt_seguimiento (tt_id) WHERE finalizado_en IS NULL;

CREATE TABLE cargas_listas_alumnos (
    id UUID NOT NULL, 
    profesor_id UUID NOT NULL, 
    grupo_materia_id UUID NOT NULL, 
    estado VARCHAR(20) NOT NULL, 
    alumnos_detectados INTEGER DEFAULT 0 NOT NULL, 
    alumnos_vinculados INTEGER DEFAULT 0 NOT NULL, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    finalizado_en TIMESTAMP WITH TIME ZONE, 
    CONSTRAINT pk_cargas_listas_alumnos PRIMARY KEY (id), 
    CONSTRAINT ck_cargas_listas_alumnos_estado_valido CHECK (estado IN ('pendiente', 'procesando', 'completada', 'revision_requerida', 'fallida')), 
    CONSTRAINT ck_cargas_listas_alumnos_detectados_no_negativos CHECK (alumnos_detectados >= 0), 
    CONSTRAINT ck_cargas_listas_alumnos_cantidad_vinculados_valida CHECK (alumnos_vinculados <= alumnos_detectados), 
    CONSTRAINT ck_cargas_listas_alumnos_vinculados_no_negativos CHECK (alumnos_vinculados >= 0), 
    CONSTRAINT ck_cargas_listas_alumnos_fecha_finalizacion_valida CHECK (finalizado_en >= creado_en), 
    CONSTRAINT fk_cargas_listas_alumnos_grupo_materia_id_grupo_materia FOREIGN KEY(grupo_materia_id) REFERENCES grupo_materia (id), 
    CONSTRAINT fk_cargas_listas_alumnos_profesor_id_profesores FOREIGN KEY(profesor_id) REFERENCES profesores (usuario_id), 
    CONSTRAINT uq_cargas_listas_id_grupo_materia UNIQUE (id, grupo_materia_id)
);

CREATE TABLE equipos (
    id UUID NOT NULL, 
    grupo_materia_id UUID NOT NULL, 
    nombre VARCHAR(150) NOT NULL, 
    lider_id UUID NOT NULL, 
    descripcion TEXT, 
    activo BOOLEAN DEFAULT false NOT NULL, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    CONSTRAINT pk_equipos PRIMARY KEY (id), 
    CONSTRAINT fk_equipos_grupo_materia_id_grupo_materia FOREIGN KEY(grupo_materia_id) REFERENCES grupo_materia (id), 
    CONSTRAINT fk_equipos_lider_id_alumnos FOREIGN KEY(lider_id) REFERENCES alumnos (usuario_id)
);

CREATE TABLE horarios_clase (
    id UUID NOT NULL, 
    grupo_materia_id UUID NOT NULL, 
    dia_semana SMALLINT NOT NULL, 
    hora_inicio TIME WITHOUT TIME ZONE NOT NULL, 
    hora_fin TIME WITHOUT TIME ZONE NOT NULL, 
    espacio_id UUID, 
    ubicacion_reportada VARCHAR(150), 
    CONSTRAINT pk_horarios_clase PRIMARY KEY (id), 
    CONSTRAINT ck_horarios_clase_dia_semana_valido CHECK (dia_semana BETWEEN 1 AND 7), 
    CONSTRAINT ck_horarios_clase_horario_valido CHECK (hora_fin > hora_inicio), 
    CONSTRAINT fk_horarios_clase_espacio_id_espacios FOREIGN KEY(espacio_id) REFERENCES espacios (id), 
    CONSTRAINT fk_horarios_clase_grupo_materia_id_grupo_materia FOREIGN KEY(grupo_materia_id) REFERENCES grupo_materia (id), 
    CONSTRAINT uq_horarios_clase_sesion UNIQUE (grupo_materia_id, dia_semana, hora_inicio, hora_fin), 
    CONSTRAINT uq_horarios_clase_id_grupo_materia UNIQUE (id, grupo_materia_id)
);

CREATE TABLE inscripciones (
    id UUID NOT NULL, 
    alumno_id UUID NOT NULL, 
    grupo_materia_id UUID NOT NULL, 
    estado VARCHAR(20) NOT NULL, 
    origen VARCHAR(30) NOT NULL, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    verificado_en TIMESTAMP WITH TIME ZONE, 
    CONSTRAINT pk_inscripciones PRIMARY KEY (id), 
    CONSTRAINT ck_inscripciones_estado_valido CHECK (estado IN ('pendiente', 'activa', 'baja', 'finalizada')), 
    CONSTRAINT ck_inscripciones_origen_valido CHECK (origen IN ('saes_qr', 'saes_pdf', 'lista_profesor', 'registro_autorizado')), 
    CONSTRAINT ck_inscripciones_fecha_verificacion_valida CHECK (verificado_en >= creado_en), 
    CONSTRAINT fk_inscripciones_alumno_id_alumnos FOREIGN KEY(alumno_id) REFERENCES alumnos (usuario_id), 
    CONSTRAINT fk_inscripciones_grupo_materia_id_grupo_materia FOREIGN KEY(grupo_materia_id) REFERENCES grupo_materia (id), 
    CONSTRAINT uq_inscripciones_alumno_grupo_materia UNIQUE (alumno_id, grupo_materia_id)
);

CREATE TABLE alumnos_pendientes_vinculacion (
    id UUID NOT NULL, 
    carga_id UUID NOT NULL, 
    grupo_materia_id UUID NOT NULL, 
    boleta VARCHAR(10) NOT NULL, 
    alumno_id UUID, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    vinculado_en TIMESTAMP WITH TIME ZONE, 
    CONSTRAINT pk_alumnos_pendientes_vinculacion PRIMARY KEY (id), 
    CONSTRAINT ck_alumnos_pendientes_vinculacion_boleta_formato CHECK (boleta ~ '^[0-9]{10}$'), 
    CONSTRAINT ck_alumnos_pendientes_vinculacion_vinculacion_valida CHECK ((alumno_id IS NULL AND vinculado_en IS NULL) OR (alumno_id IS NOT NULL AND vinculado_en IS NOT NULL)), 
    CONSTRAINT ck_alumnos_pendientes_vinculacion_fecha_vinculacion_valida CHECK (vinculado_en >= creado_en), 
    CONSTRAINT fk_alumnos_pendientes_vinculacion_alumno_id_alumnos FOREIGN KEY(alumno_id) REFERENCES alumnos (usuario_id), 
    CONSTRAINT fk_alumnos_pendientes_carga_grupo FOREIGN KEY(carga_id, grupo_materia_id) REFERENCES cargas_listas_alumnos (id, grupo_materia_id), 
    CONSTRAINT fk_alumnos_pendientes_vinculacion_grupo_materia_id_grup_235d FOREIGN KEY(grupo_materia_id) REFERENCES grupo_materia (id), 
    CONSTRAINT uq_alumnos_pendientes_grupo_boleta UNIQUE (grupo_materia_id, boleta)
);

CREATE TABLE citas (
    id UUID NOT NULL, 
    solicitante_id UUID NOT NULL, 
    periodo_id UUID NOT NULL, 
    grupo_materia_id UUID, 
    equipo_id UUID, 
    tt_id UUID, 
    motivo VARCHAR(250) NOT NULL, 
    descripcion TEXT, 
    inicio TIMESTAMP WITH TIME ZONE NOT NULL, 
    fin TIMESTAMP WITH TIME ZONE NOT NULL, 
    modalidad VARCHAR(20) NOT NULL, 
    espacio_id UUID, 
    ubicacion_adicional VARCHAR(250), 
    plataforma_virtual VARCHAR(30), 
    enlace_virtual TEXT, 
    estado VARCHAR(30) NOT NULL, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    cancelado_por_id UUID, 
    motivo_cancelacion TEXT, 
    CONSTRAINT pk_citas PRIMARY KEY (id), 
    CONSTRAINT ck_citas_cancelacion_valida CHECK (estado <> 'cancelada' OR cancelado_por_id IS NOT NULL), 
    CONSTRAINT ck_citas_estado_valido CHECK (estado IN ('pendiente', 'aceptada', 'rechazada', 'cancelada', 'pendiente_reagendacion_profesor', 'pendiente_reagendacion_alumno', 'finalizada')), 
    CONSTRAINT ck_citas_modalidad_valida CHECK (modalidad IN ('presencial', 'virtual')), 
    CONSTRAINT ck_citas_equipo_contexto_academico CHECK (equipo_id IS NULL OR grupo_materia_id IS NOT NULL), 
    CONSTRAINT ck_citas_intervalo_valido CHECK (fin > inicio), 
    CONSTRAINT ck_citas_contexto_academico_unico CHECK (num_nonnulls(grupo_materia_id, tt_id) = 1), 
    CONSTRAINT fk_citas_cancelado_por_id_usuarios FOREIGN KEY(cancelado_por_id) REFERENCES usuarios (id), 
    CONSTRAINT fk_citas_equipo_id_equipos FOREIGN KEY(equipo_id) REFERENCES equipos (id), 
    CONSTRAINT fk_citas_espacio_id_espacios FOREIGN KEY(espacio_id) REFERENCES espacios (id), 
    CONSTRAINT fk_citas_grupo_materia_id_grupo_materia FOREIGN KEY(grupo_materia_id) REFERENCES grupo_materia (id), 
    CONSTRAINT fk_citas_periodo_id_periodos_escolares FOREIGN KEY(periodo_id) REFERENCES periodos_escolares (id), 
    CONSTRAINT fk_citas_solicitante_id_usuarios FOREIGN KEY(solicitante_id) REFERENCES usuarios (id), 
    CONSTRAINT fk_citas_tt_id_trabajos_terminales FOREIGN KEY(tt_id) REFERENCES trabajos_terminales (id), 
    CONSTRAINT uq_citas_id_tt UNIQUE (id, tt_id)
);

CREATE TABLE clases_virtuales (
    id UUID NOT NULL, 
    grupo_materia_id UUID NOT NULL, 
    profesor_id UUID NOT NULL, 
    horario_clase_id UUID, 
    fecha_sesion_original DATE, 
    titulo VARCHAR(200) NOT NULL, 
    descripcion TEXT, 
    inicio TIMESTAMP WITH TIME ZONE NOT NULL, 
    fin TIMESTAMP WITH TIME ZONE NOT NULL, 
    plataforma VARCHAR(30) NOT NULL, 
    enlace_virtual TEXT, 
    estado VARCHAR(20) NOT NULL, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    CONSTRAINT pk_clases_virtuales PRIMARY KEY (id), 
    CONSTRAINT ck_clases_virtuales_enlace_https CHECK (enlace_virtual IS NULL OR enlace_virtual ~* '^https://[^[:space:]]+$'), 
    CONSTRAINT ck_clases_virtuales_estado_valido CHECK (estado IN ('programada', 'cancelada', 'finalizada')), 
    CONSTRAINT ck_clases_virtuales_sustitucion_valida CHECK ((horario_clase_id IS NULL AND fecha_sesion_original IS NULL) OR (horario_clase_id IS NOT NULL AND fecha_sesion_original IS NOT NULL)), 
    CONSTRAINT ck_clases_virtuales_intervalo_valido CHECK (fin > inicio), 
    CONSTRAINT fk_clases_virtuales_grupo_materia_id_grupo_materia FOREIGN KEY(grupo_materia_id) REFERENCES grupo_materia (id), 
    CONSTRAINT fk_clases_virtuales_horario_grupo FOREIGN KEY(horario_clase_id, grupo_materia_id) REFERENCES horarios_clase (id, grupo_materia_id), 
    CONSTRAINT fk_clases_virtuales_profesor_id_profesores FOREIGN KEY(profesor_id) REFERENCES profesores (usuario_id), 
    CONSTRAINT uq_clases_virtuales_id_grupo_materia UNIQUE (id, grupo_materia_id)
);

CREATE UNIQUE INDEX uq_clases_virtuales_sesion_original ON clases_virtuales (horario_clase_id, fecha_sesion_original) WHERE estado <> 'cancelada';

CREATE TABLE equipo_integrantes (
    id UUID NOT NULL, 
    equipo_id UUID NOT NULL, 
    alumno_id UUID NOT NULL, 
    incorporado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    retirado_en TIMESTAMP WITH TIME ZONE, 
    CONSTRAINT pk_equipo_integrantes PRIMARY KEY (id), 
    CONSTRAINT ck_equipo_integrantes_fecha_retiro_valida CHECK (retirado_en >= incorporado_en), 
    CONSTRAINT fk_equipo_integrantes_alumno_id_alumnos FOREIGN KEY(alumno_id) REFERENCES alumnos (usuario_id), 
    CONSTRAINT fk_equipo_integrantes_equipo_id_equipos FOREIGN KEY(equipo_id) REFERENCES equipos (id)
);

CREATE UNIQUE INDEX uq_equipo_integrantes_activos ON equipo_integrantes (equipo_id, alumno_id) WHERE retirado_en IS NULL;

CREATE TABLE bitacoras (
    id UUID NOT NULL, 
    tt_id UUID NOT NULL, 
    cita_id UUID NOT NULL, 
    creado_por_id UUID NOT NULL, 
    resumen TEXT NOT NULL, 
    observaciones TEXT, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    CONSTRAINT pk_bitacoras PRIMARY KEY (id), 
    CONSTRAINT fk_bitacoras_cita_tt FOREIGN KEY(cita_id, tt_id) REFERENCES citas (id, tt_id), 
    CONSTRAINT fk_bitacoras_creado_por_id_usuarios FOREIGN KEY(creado_por_id) REFERENCES usuarios (id), 
    CONSTRAINT fk_bitacoras_tt_id_trabajos_terminales FOREIGN KEY(tt_id) REFERENCES trabajos_terminales (id), 
    CONSTRAINT uq_bitacoras_cita_id UNIQUE (cita_id)
);

CREATE TABLE cita_participantes (
    cita_id UUID NOT NULL, 
    usuario_id UUID NOT NULL, 
    obligatorio BOOLEAN DEFAULT true NOT NULL, 
    estado_confirmacion VARCHAR(20) NOT NULL, 
    respondido_en TIMESTAMP WITH TIME ZONE, 
    agregado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    CONSTRAINT pk_cita_participantes PRIMARY KEY (cita_id, usuario_id), 
    CONSTRAINT ck_cita_participantes_confirmacion_valida CHECK (estado_confirmacion IN ('pendiente', 'aceptado', 'rechazado')), 
    CONSTRAINT ck_cita_participantes_fecha_respuesta_valida CHECK (respondido_en >= agregado_en), 
    CONSTRAINT fk_cita_participantes_cita_id_citas FOREIGN KEY(cita_id) REFERENCES citas (id), 
    CONSTRAINT fk_cita_participantes_usuario_id_usuarios FOREIGN KEY(usuario_id) REFERENCES usuarios (id)
);

CREATE TABLE cita_reagendaciones (
    id UUID NOT NULL, 
    cita_id UUID NOT NULL, 
    propuesto_por_id UUID NOT NULL, 
    inicio_anterior TIMESTAMP WITH TIME ZONE NOT NULL, 
    fin_anterior TIMESTAMP WITH TIME ZONE NOT NULL, 
    inicio_propuesto TIMESTAMP WITH TIME ZONE NOT NULL, 
    fin_propuesto TIMESTAMP WITH TIME ZONE NOT NULL, 
    motivo TEXT, 
    estado VARCHAR(20) NOT NULL, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    resuelto_en TIMESTAMP WITH TIME ZONE, 
    CONSTRAINT pk_cita_reagendaciones PRIMARY KEY (id), 
    CONSTRAINT ck_cita_reagendaciones_estado_valido CHECK (estado IN ('pendiente', 'aceptada', 'rechazada', 'cancelada')), 
    CONSTRAINT ck_cita_reagendaciones_intervalo_anterior_valido CHECK (fin_anterior > inicio_anterior), 
    CONSTRAINT ck_cita_reagendaciones_intervalo_propuesto_valido CHECK (fin_propuesto > inicio_propuesto), 
    CONSTRAINT ck_cita_reagendaciones_fecha_resolucion_valida CHECK (resuelto_en >= creado_en), 
    CONSTRAINT fk_cita_reagendaciones_cita_id_citas FOREIGN KEY(cita_id) REFERENCES citas (id), 
    CONSTRAINT fk_cita_reagendaciones_propuesto_por_id_usuarios FOREIGN KEY(propuesto_por_id) REFERENCES usuarios (id)
);

CREATE UNIQUE INDEX uq_cita_reagendaciones_pendiente ON cita_reagendaciones (cita_id) WHERE estado = 'pendiente';

CREATE TABLE materiales (
    id UUID NOT NULL, 
    grupo_materia_id UUID NOT NULL, 
    clase_virtual_id UUID, 
    publicado_por_id UUID NOT NULL, 
    titulo VARCHAR(200) NOT NULL, 
    descripcion TEXT, 
    tipo VARCHAR(20) NOT NULL, 
    nombre_archivo VARCHAR(255), 
    clave_almacenamiento TEXT, 
    url_externa TEXT, 
    tipo_mime VARCHAR(100), 
    tamanio_bytes BIGINT, 
    activo BOOLEAN DEFAULT true NOT NULL, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    actualizado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    CONSTRAINT pk_materiales PRIMARY KEY (id), 
    CONSTRAINT ck_materiales_fuente_valida CHECK ((tipo = 'archivo' AND clave_almacenamiento IS NOT NULL AND nombre_archivo IS NOT NULL AND tamanio_bytes IS NOT NULL AND tamanio_bytes > 0 AND url_externa IS NULL) OR (tipo = 'enlace' AND url_externa IS NOT NULL AND clave_almacenamiento IS NULL AND nombre_archivo IS NULL AND tipo_mime IS NULL AND tamanio_bytes IS NULL)), 
    CONSTRAINT ck_materiales_tipo_valido CHECK (tipo IN ('archivo', 'enlace')), 
    CONSTRAINT ck_materiales_url_https CHECK (url_externa IS NULL OR url_externa ~* '^https://[^[:space:]]+$'), 
    CONSTRAINT fk_materiales_clase_virtual_grupo FOREIGN KEY(clase_virtual_id, grupo_materia_id) REFERENCES clases_virtuales (id, grupo_materia_id), 
    CONSTRAINT fk_materiales_grupo_materia_id_grupo_materia FOREIGN KEY(grupo_materia_id) REFERENCES grupo_materia (id), 
    CONSTRAINT fk_materiales_publicado_por_id_profesores FOREIGN KEY(publicado_por_id) REFERENCES profesores (usuario_id)
);

CREATE TABLE reservas_agenda_profesor (
    id UUID NOT NULL, 
    profesor_id UUID NOT NULL, 
    cita_id UUID, 
    horario_clase_id UUID, 
    clase_virtual_id UUID, 
    inicio TIMESTAMP WITH TIME ZONE NOT NULL, 
    fin TIMESTAMP WITH TIME ZONE NOT NULL, 
    liberado_en TIMESTAMP WITH TIME ZONE, 
    CONSTRAINT pk_reservas_agenda_profesor PRIMARY KEY (id), 
    CONSTRAINT ex_reservas_agenda_profesor_superpuestas EXCLUDE USING gist (profesor_id WITH =, tstzrange(inicio, fin, '[)') WITH &&) WHERE (liberado_en IS NULL), 
    CONSTRAINT ck_reservas_agenda_profesor_intervalo_valido CHECK (fin > inicio), 
    CONSTRAINT ck_reservas_agenda_profesor_origen_unico CHECK (num_nonnulls(cita_id, horario_clase_id, clase_virtual_id) = 1), 
    CONSTRAINT fk_reservas_agenda_profesor_cita_id_citas FOREIGN KEY(cita_id) REFERENCES citas (id), 
    CONSTRAINT fk_reservas_agenda_profesor_clase_virtual_id_clases_virtuales FOREIGN KEY(clase_virtual_id) REFERENCES clases_virtuales (id), 
    CONSTRAINT fk_reservas_agenda_profesor_horario_clase_id_horarios_clase FOREIGN KEY(horario_clase_id) REFERENCES horarios_clase (id), 
    CONSTRAINT fk_reservas_agenda_profesor_profesor_id_profesores FOREIGN KEY(profesor_id) REFERENCES profesores (usuario_id)
);

CREATE UNIQUE INDEX uq_reservas_profesor_cita_activa ON reservas_agenda_profesor (profesor_id, cita_id) WHERE liberado_en IS NULL AND cita_id IS NOT NULL;

CREATE UNIQUE INDEX uq_reservas_profesor_clase_virtual_activa ON reservas_agenda_profesor (profesor_id, clase_virtual_id) WHERE liberado_en IS NULL AND clase_virtual_id IS NOT NULL;

CREATE UNIQUE INDEX uq_reservas_profesor_horario_ocurrencia ON reservas_agenda_profesor (profesor_id, horario_clase_id, inicio) WHERE liberado_en IS NULL AND horario_clase_id IS NOT NULL;

CREATE TABLE acuerdos_tt (
    id UUID NOT NULL, 
    bitacora_id UUID NOT NULL, 
    responsable_id UUID, 
    descripcion TEXT NOT NULL, 
    fecha_limite DATE, 
    estado VARCHAR(20) NOT NULL, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    completado_en TIMESTAMP WITH TIME ZONE, 
    CONSTRAINT pk_acuerdos_tt PRIMARY KEY (id), 
    CONSTRAINT ck_acuerdos_tt_cumplimiento_valido CHECK (estado <> 'completado' OR completado_en IS NOT NULL), 
    CONSTRAINT ck_acuerdos_tt_estado_valido CHECK (estado IN ('pendiente', 'en_proceso', 'completado', 'cancelado')), 
    CONSTRAINT ck_acuerdos_tt_fecha_cumplimiento_valida CHECK (completado_en >= creado_en), 
    CONSTRAINT fk_acuerdos_tt_bitacora_id_bitacoras FOREIGN KEY(bitacora_id) REFERENCES bitacoras (id), 
    CONSTRAINT fk_acuerdos_tt_responsable_id_usuarios FOREIGN KEY(responsable_id) REFERENCES usuarios (id)
);

CREATE TABLE asistencias (
    cita_id UUID NOT NULL, 
    usuario_id UUID NOT NULL, 
    estado VARCHAR(20) NOT NULL, 
    metodo VARCHAR(20) NOT NULL, 
    registrado_por_id UUID NOT NULL, 
    registrado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    CONSTRAINT pk_asistencias PRIMARY KEY (cita_id, usuario_id), 
    CONSTRAINT ck_asistencias_estado_valido CHECK (estado IN ('presente', 'ausente', 'justificada')), 
    CONSTRAINT ck_asistencias_metodo_valido CHECK (metodo IN ('manual', 'qr')), 
    CONSTRAINT fk_asistencias_cita_participante FOREIGN KEY(cita_id, usuario_id) REFERENCES cita_participantes (cita_id, usuario_id), 
    CONSTRAINT fk_asistencias_registrado_por_id_usuarios FOREIGN KEY(registrado_por_id) REFERENCES usuarios (id)
);

CREATE TABLE notificaciones (
    id UUID NOT NULL, 
    usuario_id UUID NOT NULL, 
    emisor_id UUID, 
    cita_id UUID, 
    tt_id UUID, 
    amistad_id UUID, 
    equipo_id UUID, 
    clase_virtual_id UUID, 
    material_id UUID, 
    tipo VARCHAR(40) NOT NULL, 
    titulo VARCHAR(150) NOT NULL, 
    mensaje TEXT NOT NULL, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    leido_en TIMESTAMP WITH TIME ZONE, 
    CONSTRAINT pk_notificaciones PRIMARY KEY (id), 
    CONSTRAINT ck_notificaciones_fecha_lectura_valida CHECK (leido_en >= creado_en), 
    CONSTRAINT fk_notificaciones_amistad_id_amistades FOREIGN KEY(amistad_id) REFERENCES amistades (id), 
    CONSTRAINT fk_notificaciones_cita_id_citas FOREIGN KEY(cita_id) REFERENCES citas (id), 
    CONSTRAINT fk_notificaciones_clase_virtual_id_clases_virtuales FOREIGN KEY(clase_virtual_id) REFERENCES clases_virtuales (id), 
    CONSTRAINT fk_notificaciones_emisor_id_usuarios FOREIGN KEY(emisor_id) REFERENCES usuarios (id), 
    CONSTRAINT fk_notificaciones_equipo_id_equipos FOREIGN KEY(equipo_id) REFERENCES equipos (id), 
    CONSTRAINT fk_notificaciones_material_id_materiales FOREIGN KEY(material_id) REFERENCES materiales (id), 
    CONSTRAINT fk_notificaciones_tt_id_trabajos_terminales FOREIGN KEY(tt_id) REFERENCES trabajos_terminales (id), 
    CONSTRAINT fk_notificaciones_usuario_id_usuarios FOREIGN KEY(usuario_id) REFERENCES usuarios (id)
);

CREATE TABLE reagendacion_respuestas (
    reagendacion_id UUID NOT NULL, 
    usuario_id UUID NOT NULL, 
    estado VARCHAR(20) NOT NULL, 
    respondido_en TIMESTAMP WITH TIME ZONE, 
    CONSTRAINT pk_reagendacion_respuestas PRIMARY KEY (reagendacion_id, usuario_id), 
    CONSTRAINT ck_reagendacion_respuestas_estado_valido CHECK (estado IN ('pendiente', 'aceptada', 'rechazada')), 
    CONSTRAINT fk_reagendacion_respuestas_reagendacion_id_cita_reagendaciones FOREIGN KEY(reagendacion_id) REFERENCES cita_reagendaciones (id), 
    CONSTRAINT fk_reagendacion_respuestas_usuario_id_usuarios FOREIGN KEY(usuario_id) REFERENCES usuarios (id)
);

CREATE TABLE recordatorios (
    id UUID NOT NULL, 
    cita_id UUID NOT NULL, 
    usuario_id UUID NOT NULL, 
    anticipacion_minutos INTEGER NOT NULL, 
    programado_para TIMESTAMP WITH TIME ZONE NOT NULL, 
    estado VARCHAR(20) NOT NULL, 
    creado_en TIMESTAMP WITH TIME ZONE DEFAULT now() NOT NULL, 
    enviado_en TIMESTAMP WITH TIME ZONE, 
    CONSTRAINT pk_recordatorios PRIMARY KEY (id), 
    CONSTRAINT ck_recordatorios_envio_valido CHECK (estado <> 'enviado' OR enviado_en IS NOT NULL), 
    CONSTRAINT ck_recordatorios_estado_valido CHECK (estado IN ('pendiente', 'enviado', 'cancelado', 'fallido')), 
    CONSTRAINT ck_recordatorios_anticipacion_positiva CHECK (anticipacion_minutos > 0), 
    CONSTRAINT ck_recordatorios_fecha_envio_valida CHECK (enviado_en >= creado_en), 
    CONSTRAINT fk_recordatorios_cita_participante FOREIGN KEY(cita_id, usuario_id) REFERENCES cita_participantes (cita_id, usuario_id), 
    CONSTRAINT uq_recordatorios_cita_usuario_anticipacion UNIQUE (cita_id, usuario_id, anticipacion_minutos)
);

INSERT INTO alembic_version (version_num) VALUES ('4523091bedc7') RETURNING alembic_version.version_num;

COMMIT;

