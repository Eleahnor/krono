-- =============================================================================
--  ESCOMeet · Esquema de base de datos para Supabase (PostgreSQL 15+)
-- =============================================================================
--
--  Uso: Supabase Dashboard → SQL Editor → New query → pegar TODO este archivo
--  → Run. El script es re-ejecutable: usa `create table if not exists`,
--  `create or replace function`, `drop policy/trigger if exists`, etc.
--  (Si una tabla ya existía con otra definición, este script NO la altera.)
--
--  Este archivo es la unión de supabase/migrations/ en orden (esquema inicial
--  + migración 2: registro verificado y listas de grupo). Con la CLI usa
--  `supabase db push --remote`; este archivo es para el SQL Editor.
--
--  Contrato con la app (offline-first, RF-22):
--   * Cada colección local de SQLite es una tabla con el MISMO nombre
--     (clase `Tablas` en lib/data/repositories/repositorios_impl.dart).
--   * La app sube el JSON de `toJson()` con `upsert` de PostgREST, así que las
--     columnas se llaman EXACTAMENTE como las claves de `toJson()` (snake_case).
--   * Todos los `id` son text (la app los genera, p. ej. 'C1700000…'). El id de
--     `perfiles` es el uuid de auth.users convertido a texto.
--   * Enums de Dart → text con CHECK sobre `Enum.name`.
--   * Horas 'HH:mm' → time (PostgreSQL responde 'HH:mm:ss'; la app recorta).
--   * Fechas ISO-8601 UTC → timestamptz. Listas de ids → text[]. Listas de
--     objetos (cierres de cita) → jsonb.
--
--  Requisitos cubiertos:
--   * RNF-08  Row Level Security en TODAS las tablas (sección 6) y horario
--             compartido solo con amigos (política de `inscripciones`).
--   * RNF-09  Concurrencia: índice único parcial de citas activas + trigger de
--             traslape con candado por profesor + columna `version` (control
--             optimista: la app hace UPDATE … WHERE id = ? AND version = ?).
--   * RN-01/02/03  Formato de boleta / boleta de movilidad / núm. de empleado.
--   * RN-04   Correos únicos (índices únicos parciales con lower()).
--   * RN-05   Formato de clave de grupo.
--   * RN-06   Integración de TT (cardinalidad de alumnos/directores/sinodales).
--   * RN-10   ESCOMeet NO guarda calificaciones: en este esquema no existe, ni debe
--             agregarse, ninguna tabla o columna de calificaciones.
--
--  IMPORTANTE · upsert + RLS (comprobado con PostgREST):
--   `upsert` se traduce a INSERT … ON CONFLICT (id) DO UPDATE, y entonces:
--    1) la fila PROPUESTA debe cumplir la política INSERT aunque termine
--       actualizando una fila existente;
--    2) la fila resultante debe ser visible según la política SELECT, incluso
--       cuando se inserta;
--    3) en la rama de actualización aplican USING / WITH CHECK de UPDATE;
--    4) los triggers BEFORE INSERT se ejecutan en ambos casos, pero los AFTER
--       INSERT solo cuando realmente se inserta.
--   Por eso algunas políticas INSERT son más amplias que la regla de "alta" y
--   esa regla se valida en un trigger AFTER INSERT (amistades), y la tabla
--   `notificaciones` lleva una columna extra `emisor_id` para que quien envía
--   pueda "ver" lo que insertó.
--
--  Convenciones de seguridad:
--   * Las funciones `security definer` fijan `search_path = public`.
--   * "Administrador" = sesión sin usuario de la app (SQL Editor o
--     service_role): auth.uid() es null y los triggers no aplican restricciones.
--   * Los errores de permiso lanzados por triggers usan SQLSTATE 42501 (la app
--     muestra "No tienes permiso…") y los choques de horario 23505 (la app los
--     traduce a ConflictoException).
-- =============================================================================


-- =============================================================================
-- 1. TABLAS (en orden de dependencias)
-- =============================================================================

-- Perfiles de usuario (lib/domain/models/usuario.dart · Usuario.toJson) ------
create table if not exists public.perfiles (
  id                        text primary key,            -- auth.users.id::text
  nombre                    text not null,
  apodo                     text,
  identificador             text not null default '',    -- boleta / núm. empleado
  rol                       text not null default 'alumno',
  turno                     text not null default 'matutino',
  genero                    text not null default 'noEspecificado',
  correo                    text,
  correo_institucional      text,
  foto_path                 text,
  trabaja                   boolean not null default false,
  horario_laboral           text,
  mostrar_situacion_laboral boolean not null default false,
  carrera                   text,
  semestre                  integer,
  tutor_id                  text references public.perfiles (id) on delete set null,
  cubiculo                  text,
  estado_profesor           text not null default 'disponible',
  anticipacion_horas        integer not null default 24,
  es_tutor                  boolean not null default false,

  constraint perfiles_rol_chk
    check (rol in ('alumno', 'profesor', 'directorExterno', 'catt', 'moderador')),
  constraint perfiles_turno_chk
    check (turno in ('matutino', 'vespertino', 'mixto')),
  constraint perfiles_genero_chk
    check (genero in ('masculino', 'femenino', 'noEspecificado')),
  constraint perfiles_carrera_chk
    check (carrera is null or carrera in ('isc', 'lcd', 'iia')),
  constraint perfiles_semestre_chk
    check (semestre is null or semestre between 1 and 12),
  constraint perfiles_estado_profesor_chk
    check (estado_profesor in ('disponible', 'ocupado', 'enClase', 'fuera')),
  constraint perfiles_anticipacion_chk
    check (anticipacion_horas between 0 and 168),
  -- RN-01 boleta AAAAUUCCCC · RN-02 movilidad DAE63?#### · RN-03 empleado 5-10
  -- dígitos. Vacío permitido (director externo y cuentas creadas con Google,
  -- que aún no capturan su identificador).
  constraint perfiles_identificador_chk check (
    identificador = ''
    or rol = 'directorExterno'
    or (rol = 'alumno' and identificador ~ '^(\d{4}\d{2}\d{4}|DAE63[A-Z0-9]\d{4})$')
    or (rol in ('profesor', 'catt', 'moderador') and identificador ~ '^\d{5,10}$')
  )
);

-- Unidades de aprendizaje (Materia.toJson) -----------------------------------
create table if not exists public.materias (
  id     text primary key,
  nombre text not null check (btrim(nombre) <> ''),
  clave  text not null default ''
);

-- Grupo + materia en un periodo (Grupo.toJson, RF-07) -------------------------
create table if not exists public.grupos (
  id          text primary key,
  clave       text not null,
  materia_id  text not null references public.materias (id) on delete restrict,
  profesor_id text references public.perfiles (id) on delete set null,
  periodo     text not null default '',
  carrera     text,
  semestre    integer,
  creado_por  text references public.perfiles (id) on delete set null,

  -- RN-05: p. ej. 3CM1 (semestre, carrera A/B/C, turno M/V, número).
  constraint grupos_clave_chk check (clave ~ '^[1-9][ABC][MV][1-9]\d?$'),
  constraint grupos_carrera_chk check (carrera is null or carrera in ('isc', 'lcd', 'iia')),
  constraint grupos_semestre_chk check (semestre is null or semestre between 1 and 12)
);

-- Sesiones semanales de un grupo (ClaseHorario.toJson) -----------------------
create table if not exists public.clases (
  id             text primary key,
  grupo_id       text not null references public.grupos (id) on delete cascade,
  dia_semana     smallint not null check (dia_semana between 1 and 7),  -- 1 = lunes
  hora_inicio    time not null,
  hora_fin       time not null,
  salon          text not null default '',
  es_laboratorio boolean not null default false,
  constraint clases_rango_chk check (hora_fin > hora_inicio)
);

-- Alumno ↔ grupo (Inscripcion.toJson; id = '<alumno>_<grupo>') ---------------
create table if not exists public.inscripciones (
  id        text primary key,
  alumno_id text not null references public.perfiles (id) on delete cascade,
  grupo_id  text not null references public.grupos (id) on delete cascade,
  constraint inscripciones_alumno_grupo_key unique (alumno_id, grupo_id)
);

-- Franjas de disponibilidad del profesor (Franja.toJson, RF-16) ---------------
create table if not exists public.franjas (
  id          text primary key,
  profesor_id text not null references public.perfiles (id) on delete cascade,
  dia_semana  smallint not null check (dia_semana between 1 and 7),
  hora_inicio time not null,
  hora_fin    time not null,
  lugar       text,
  constraint franjas_rango_chk check (hora_fin > hora_inicio)
);

-- Puntos del croquis (Edificio.toJson, RF-11). Coordenadas relativas 0..1 ------
create table if not exists public.edificios (
  id     text primary key,
  nombre text not null,
  x      double precision not null check (x between 0 and 1),
  y      double precision not null check (y between 0 and 1),
  pisos  integer not null default 3 check (pisos between 1 and 20)
);

-- Trabajos Terminales (TrabajoTerminal.toJson) --------------------------------
create table if not exists public.trabajos_terminales (
  id             text primary key,
  folio          text not null,
  titulo         text not null,
  etapa          text not null,
  periodo        text not null default '',
  alumno_ids     text[] not null default '{}',
  director_ids   text[] not null default '{}',
  sinodal_ids    text[] not null default '{}',
  seguimiento_id text references public.perfiles (id) on delete set null,
  responsable_id text references public.perfiles (id) on delete set null,
  creado_por     text references public.perfiles (id) on delete set null,

  constraint trabajos_terminales_folio_key unique (folio),
  constraint tt_etapa_chk check (etapa in ('tt1', 'tt2', 'ttr')),
  -- RN-06 (los profesores pueden dejar sinodales pendientes: máximo 3).
  constraint tt_alumnos_chk check (cardinality(alumno_ids) between 1 and 4),
  constraint tt_directores_chk check (cardinality(director_ids) between 1 and 2),
  constraint tt_sinodales_chk check (cardinality(sinodal_ids) <= 3)
);

-- Equipos de clase (Equipo.toJson) --------------------------------------------
create table if not exists public.equipos (
  id             text primary key,
  nombre         text not null,
  materia_id     text not null references public.materias (id) on delete restrict,
  lider_id       text not null references public.perfiles (id) on delete cascade,
  integrante_ids text[] not null default '{}',
  constraint equipos_lider_integrante_chk check (lider_id = any (integrante_ids)),
  constraint equipos_minimo_chk check (cardinality(integrante_ids) >= 2)
);

-- Citas (Cita.toJson, RF-17..RF-25) -------------------------------------------
-- solicitante_id / profesor_id / alumno_ids no tienen llave foránea a
-- `perfiles` a propósito: si se elimina una cuenta, el historial de la otra
-- parte se conserva (la app muestra "Usuario" para ids desconocidos).
create table if not exists public.citas (
  id              text primary key,
  solicitante_id  text not null,
  alumno_ids      text[] not null default '{}',
  profesor_id     text not null,
  fecha_hora      timestamptz not null,
  duracion_min    integer not null default 30,
  proposito       text not null,
  proposito_otro  text,
  contexto        text not null,
  grupo_id        text references public.grupos (id) on delete set null,
  tt_id           text references public.trabajos_terminales (id) on delete set null,
  equipo_id       text references public.equipos (id) on delete set null,
  motivo          text not null default '',
  lugar           text,
  estado          text not null default 'pendiente',
  respuesta       text,
  propuesta_fecha timestamptz,
  propuesta_de_id text,
  serie_id        text,
  cierres         jsonb not null default '[]'::jsonb,   -- lista de CierreCita.toJson
  asistentes      text[] not null default '{}',
  qr_token        text,
  qr_expira       timestamptz,
  creado_por      text,
  creada_en       timestamptz not null default now(),
  actualizada_en  timestamptz not null default now(),
  version         integer not null default 0,            -- RNF-09 (optimista)

  constraint citas_estado_chk check (
    estado in ('pendiente', 'aceptada', 'rechazada', 'reagendada', 'cancelada', 'finalizada')),
  constraint citas_proposito_chk check (
    proposito in ('revisionTT', 'asesoriaPersonal', 'asesoriaGrupal',
                  'solicitudDireccion', 'tutoria', 'otro')),
  constraint citas_contexto_chk check (contexto in ('equipoTT', 'clase', 'tutorado', 'otro')),
  constraint citas_duracion_chk check (duracion_min between 5 and 480),
  constraint citas_alumnos_chk check (cardinality(alumno_ids) >= 1),
  constraint citas_cierres_chk check (jsonb_typeof(cierres) = 'array'),
  constraint citas_version_chk check (version >= 0)
);

-- Notificaciones internas (Notificacion.toJson) -------------------------------
-- `emisor_id` NO está en el modelo Dart: la llena el servidor (trigger) y
-- permite que quien envía pase la verificación SELECT que exige `upsert`.
create table if not exists public.notificaciones (
  id         text primary key,
  usuario_id text not null references public.perfiles (id) on delete cascade,
  cita_id    text references public.citas (id) on delete cascade,
  titulo     text not null check (char_length(titulo) <= 200),
  mensaje    text not null check (char_length(mensaje) <= 2000),
  creada_en  timestamptz not null default now(),
  leida      boolean not null default false,
  emisor_id  text
);

-- Amistades (Amistad.toJson, RF-26) -------------------------------------------
create table if not exists public.amistades (
  id      text primary key,
  de_id   text not null references public.perfiles (id) on delete cascade,
  para_id text not null references public.perfiles (id) on delete cascade,
  estado  text not null default 'pendiente',
  constraint amistades_estado_chk check (estado in ('pendiente', 'aceptada', 'rechazada')),
  constraint amistades_distintos_chk check (de_id <> para_id)
);

-- Alertas personalizadas de una cita (AlertaPersonalizada.toJson, RF-21) ------
create table if not exists public.alertas (
  id            text primary key,
  cita_id       text not null references public.citas (id) on delete cascade,
  usuario_id    text not null references public.perfiles (id) on delete cascade,
  minutos_antes integer not null check (minutos_antes between 1 and 259200)  -- ≤ 180 días
);


-- =============================================================================
-- 2. ÍNDICES
-- =============================================================================

-- RN-04: correos únicos (sin distinguir mayúsculas).
create unique index if not exists perfiles_correo_uidx
  on public.perfiles (lower(correo)) where correo is not null;
create unique index if not exists perfiles_correo_institucional_uidx
  on public.perfiles (lower(correo_institucional)) where correo_institucional is not null;
-- RN-01/RN-03: una cuenta por boleta / número de empleado (necesario para
-- iniciar sesión con el identificador).
create unique index if not exists perfiles_identificador_uidx
  on public.perfiles (upper(identificador)) where identificador <> '';
create index if not exists perfiles_rol_idx on public.perfiles (rol);

create unique index if not exists materias_nombre_uidx on public.materias (lower(nombre));

-- RF-07: un grupo por clave + materia + periodo (autocompletado).
create unique index if not exists grupos_clave_materia_periodo_uidx
  on public.grupos (clave, materia_id, periodo);
create index if not exists grupos_profesor_idx on public.grupos (profesor_id);
create index if not exists grupos_materia_idx on public.grupos (materia_id);

create index if not exists clases_grupo_idx on public.clases (grupo_id);
create index if not exists inscripciones_grupo_idx on public.inscripciones (grupo_id);
create index if not exists franjas_profesor_idx on public.franjas (profesor_id, dia_semana);

create index if not exists tt_alumnos_gin on public.trabajos_terminales using gin (alumno_ids);
create index if not exists tt_directores_gin on public.trabajos_terminales using gin (director_ids);
create index if not exists tt_sinodales_gin on public.trabajos_terminales using gin (sinodal_ids);

create index if not exists equipos_integrantes_gin on public.equipos using gin (integrante_ids);

-- RNF-09: dos solicitudes activas no pueden ocupar el mismo inicio con el mismo
-- profesor. Si dos alumnos reservan a la vez, el segundo recibe 23505.
create unique index if not exists citas_franja_activa_uidx
  on public.citas (profesor_id, fecha_hora)
  where estado in ('pendiente', 'aceptada', 'reagendada');
create index if not exists citas_profesor_idx on public.citas (profesor_id, fecha_hora);
create index if not exists citas_solicitante_idx on public.citas (solicitante_id);
create index if not exists citas_alumnos_gin on public.citas using gin (alumno_ids);
create index if not exists citas_equipo_idx on public.citas (equipo_id) where equipo_id is not null;

create index if not exists notificaciones_usuario_idx
  on public.notificaciones (usuario_id, creada_en desc);
create index if not exists notificaciones_emisor_idx on public.notificaciones (emisor_id);

-- Un solo vínculo (solicitud o amistad) por par de usuarios.
create unique index if not exists amistades_par_uidx
  on public.amistades (least(de_id, para_id), greatest(de_id, para_id));
create index if not exists amistades_para_idx on public.amistades (para_id);

create index if not exists alertas_usuario_idx on public.alertas (usuario_id);
create index if not exists alertas_cita_idx on public.alertas (cita_id);


-- =============================================================================
-- 3. FUNCIONES AUXILIARES PARA RLS (security definer, estables)
--    Se crean después de las tablas porque las consultan.
-- =============================================================================

-- Id del usuario autenticado (uuid de auth.users como texto).
create or replace function public.mi_id()
returns text
language sql
stable
security definer
set search_path = public
as $$
  select auth.uid()::text
$$;

-- Rol del usuario autenticado (lee `perfiles` sin pasar por RLS).
create or replace function public.mi_rol()
returns text
language sql
stable
security definer
set search_path = public
as $$
  select p.rol from public.perfiles p where p.id = auth.uid()::text
$$;

-- ¿El usuario puede recibir citas? (profesor o director externo)
create or replace function public.atiende_citas(p_usuario text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.perfiles p
    where p.id = p_usuario and p.rol in ('profesor', 'directorExterno')
  )
$$;

-- RNF-08: ¿a y b son amigos (amistad aceptada)? Solo responde si quien
-- pregunta es a o b (o un administrador), para no revelar amistades ajenas.
create or replace function public.son_amigos(a text, b text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select (auth.uid() is null or auth.uid()::text in (a, b))
     and exists (
       select 1 from public.amistades x
       where x.estado = 'aceptada'
         and ((x.de_id = a and x.para_id = b) or (x.de_id = b and x.para_id = a))
     )
$$;

-- Amigos aceptados del usuario autenticado.
create or replace function public.mis_amigos()
returns setof text
language sql
stable
security definer
set search_path = public
as $$
  select case when x.de_id = auth.uid()::text then x.para_id else x.de_id end
  from public.amistades x
  where x.estado = 'aceptada'
    and auth.uid()::text in (x.de_id, x.para_id)
$$;

-- Grupos en los que el usuario autenticado es profesor o está inscrito.
create or replace function public.mis_grupos()
returns setof text
language sql
stable
security definer
set search_path = public
as $$
  select g.id from public.grupos g where g.profesor_id = auth.uid()::text
  union
  select i.grupo_id from public.inscripciones i where i.alumno_id = auth.uid()::text
$$;

-- ¿El usuario autenticado y p_otro participan en la cita p_cita?
create or replace function public.comparten_cita(p_cita text, p_otro text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.citas c
    where c.id = p_cita
      and (c.profesor_id = auth.uid()::text
           or c.solicitante_id = auth.uid()::text
           or auth.uid()::text = any (c.alumno_ids))
      and (c.profesor_id = p_otro
           or c.solicitante_id = p_otro
           or p_otro = any (c.alumno_ids))
  )
$$;


-- =============================================================================
-- 4. TRIGGERS
-- =============================================================================

-- 4.1 Alta de perfil al registrarse (auth.users → perfiles) -------------------
-- La app llama a `signUp` con metadata {nombre, identificador, rol, turno,
-- genero, carrera, semestre}. Con Google (RF-02) llegan `full_name`/`name`.
-- Por seguridad solo se aceptan los roles 'alumno' o 'profesor'; los roles
-- catt, moderador y directorExterno los asigna un administrador (README).
create or replace function public.crear_perfil_de_usuario()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  meta     jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_rol    text := meta ->> 'rol';
  v_ident  text := upper(btrim(coalesce(meta ->> 'identificador', '')));
  v_correo text := lower(btrim(new.email));
  v_inst   boolean;
  v_sem    text := meta ->> 'semestre';
begin
  if v_rol is null or v_rol not in ('alumno', 'profesor') then
    v_rol := 'alumno';
  end if;

  if v_ident <> '' and exists (
    select 1 from public.perfiles p where upper(p.identificador) = v_ident
  ) then
    raise exception 'Ya existe una cuenta con esa boleta o número de empleado.'
      using errcode = 'unique_violation';
  end if;

  v_inst := coalesce(v_correo ~ '@([a-z0-9-]+\.)*ipn\.mx$', false);
  -- RN-04: si otro perfil ya declaró este correo (sin verificarlo), no se
  -- duplica en el perfil; el correo real de acceso vive en auth.users.
  if v_correo is not null and exists (
    select 1 from public.perfiles p
    where lower(p.correo) = v_correo or lower(p.correo_institucional) = v_correo
  ) then
    v_correo := null;
  end if;

  insert into public.perfiles (
    id, nombre, identificador, rol, turno, genero,
    correo, correo_institucional, carrera, semestre
  ) values (
    new.id::text,
    coalesce(
      nullif(btrim(meta ->> 'nombre'), ''),
      nullif(btrim(meta ->> 'full_name'), ''),
      nullif(btrim(meta ->> 'name'), ''),
      nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
      'Usuario'
    ),
    v_ident,
    v_rol,
    case when meta ->> 'turno' in ('matutino', 'vespertino', 'mixto')
         then meta ->> 'turno' else 'matutino' end,
    case when meta ->> 'genero' in ('masculino', 'femenino', 'noEspecificado')
         then meta ->> 'genero' else 'noEspecificado' end,
    case when v_inst then null else v_correo end,
    case when v_inst then v_correo else null end,
    case when v_rol = 'alumno' and meta ->> 'carrera' in ('isc', 'lcd', 'iia')
         then meta ->> 'carrera' end,
    case when v_rol = 'alumno' and v_sem ~ '^\d{1,2}$' and v_sem::int between 1 and 12
         then v_sem::int end
  )
  on conflict (id) do nothing;

  return new;
end;
$$;

drop trigger if exists escomeet_al_crear_usuario on auth.users;
create trigger escomeet_al_crear_usuario
  after insert on auth.users
  for each row execute function public.crear_perfil_de_usuario();

-- Al eliminar la cuenta de Auth se elimina su perfil (y en cascada sus
-- franjas, inscripciones, notificaciones, amistades, alertas y equipos).
create or replace function public.borrar_perfil_de_usuario()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  delete from public.perfiles where id = old.id::text;
  return old;
end;
$$;

drop trigger if exists escomeet_al_borrar_usuario on auth.users;
create trigger escomeet_al_borrar_usuario
  after delete on auth.users
  for each row execute function public.borrar_perfil_de_usuario();

-- 4.2 perfiles: el usuario no puede cambiar su rol ni su identificador --------
-- Solo un administrador (sin sesión de usuario) cambia `rol`. Ni siquiera
-- catt/moderador pueden cambiarlo desde la app: la política UPDATE solo deja
-- editar el propio perfil, así que permitirlo solo serviría para escalar de
-- un rol privilegiado a otro. El identificador solo se puede capturar una vez
-- (cuentas de Google que lo tienen vacío).
create or replace function public.perfiles_proteger()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if auth.uid() is null then
    return new;  -- administrador o trigger de registro
  end if;
  if tg_op = 'INSERT' then
    -- En el `upsert` del propio perfil (este trigger corre aunque termine en
    -- UPDATE) se conserva el rol vigente; en un alta real solo alumno/profesor.
    new.rol := coalesce(
      case when new.id = public.mi_id() then public.mi_rol() end,
      case when new.rol in ('alumno', 'profesor') then new.rol else 'alumno' end
    );
  else
    new.rol := old.rol;
    if old.identificador <> '' then
      new.identificador := old.identificador;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists perfiles_proteger on public.perfiles;
create trigger perfiles_proteger
  before insert or update on public.perfiles
  for each row execute function public.perfiles_proteger();

-- 4.3 grupos: `creado_por` lo fija el servidor y es inmutable -----------------
-- Un profesor que "reclama" un grupo sin profesor (RF-07) solo puede
-- asignarse a sí mismo, sin cambiar clave, materia ni periodo.
create or replace function public.grupos_proteger()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  yo text := public.mi_id();
begin
  if yo is null then
    return new;
  end if;
  if tg_op = 'INSERT' then
    new.creado_por := yo;
    return new;
  end if;
  new.creado_por := old.creado_por;
  if yo is distinct from old.creado_por and yo is distinct from old.profesor_id
     and (new.clave, new.materia_id, new.periodo, new.carrera, new.semestre)
         is distinct from (old.clave, old.materia_id, old.periodo, old.carrera, old.semestre)
  then
    raise exception 'Solo puedes asignarte como profesor de este grupo.'
      using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists grupos_proteger on public.grupos;
create trigger grupos_proteger
  before insert or update on public.grupos
  for each row execute function public.grupos_proteger();

-- 4.4 trabajos_terminales: `creado_por` lo fija el servidor -------------------
create or replace function public.tt_proteger()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  yo text := public.mi_id();
begin
  if yo is null then
    return new;
  end if;
  if tg_op = 'INSERT' then
    new.creado_por := yo;
  else
    new.creado_por := old.creado_por;
  end if;
  return new;
end;
$$;

drop trigger if exists tt_proteger on public.trabajos_terminales;
create trigger tt_proteger
  before insert or update on public.trabajos_terminales
  for each row execute function public.tt_proteger();

-- 4.5 notificaciones: emisor fijado por el servidor; el destinatario solo
--     puede marcarla como leída ---------------------------------------------
create or replace function public.notificaciones_proteger()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  yo text := public.mi_id();
begin
  if yo is null then
    return new;
  end if;
  if tg_op = 'INSERT' then
    new.emisor_id := yo;
  else
    new.usuario_id := old.usuario_id;
    new.cita_id    := old.cita_id;
    new.titulo     := old.titulo;
    new.mensaje    := old.mensaje;
    new.creada_en  := old.creada_en;
    new.emisor_id  := old.emisor_id;
  end if;
  return new;
end;
$$;

drop trigger if exists notificaciones_proteger on public.notificaciones;
create trigger notificaciones_proteger
  before insert or update on public.notificaciones
  for each row execute function public.notificaciones_proteger();

-- 4.6 amistades ----------------------------------------------------------------
-- La política INSERT acepta filas donde participo (necesario porque el
-- destinatario responde con `upsert`). La regla real de alta —solo puedo
-- enviar solicitudes a mi nombre y en estado pendiente— se valida AFTER
-- INSERT, que solo se dispara cuando de verdad se inserta.
create or replace function public.amistades_validar_alta()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  yo text := public.mi_id();
begin
  if yo is not null and (new.de_id is distinct from yo or new.estado <> 'pendiente') then
    raise exception 'Solo puedes enviar solicitudes de amistad a tu nombre.'
      using errcode = '42501';
  end if;
  return null;
end;
$$;

drop trigger if exists amistades_validar_alta on public.amistades;
create trigger amistades_validar_alta
  after insert on public.amistades
  for each row execute function public.amistades_validar_alta();

create or replace function public.amistades_proteger()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if auth.uid() is not null
     and (new.de_id is distinct from old.de_id or new.para_id is distinct from old.para_id) then
    raise exception 'No se pueden cambiar los participantes de una amistad.'
      using errcode = '42501';
  end if;
  return new;
end;
$$;

drop trigger if exists amistades_proteger on public.amistades;
create trigger amistades_proteger
  before update on public.amistades
  for each row execute function public.amistades_proteger();

-- 4.7 citas: alta ---------------------------------------------------------------
-- El servidor fija quién la creó y arranca el ciclo de vida limpio.
create or replace function public.citas_al_insertar()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  yo text := public.mi_id();
begin
  if yo is not null then
    new.creado_por := yo;
    new.version    := 0;
    new.cierres    := '[]'::jsonb;
    new.asistentes := '{}';
    new.qr_token   := null;
    new.qr_expira  := null;
  end if;
  return new;
end;
$$;

drop trigger if exists citas_01_al_insertar on public.citas;
create trigger citas_01_al_insertar
  before insert on public.citas
  for each row execute function public.citas_al_insertar();

-- 4.8 citas: cambios (RF-20, RF-24, RF-25, RN-09, RNF-09) ----------------------
-- Replica en el servidor las transiciones de lib/domain/rules/reglas_cita.dart
-- para que un participante no pueda, por ejemplo, aceptar su propia
-- solicitud o agregar a otras personas. Las reglas que dependen de la hora
-- (anticipación, 180 días, vigencia del QR) siguen en la app.
create or replace function public.citas_al_actualizar()
returns trigger
language plpgsql
set search_path = public
as $$
declare
  yo             text := public.mi_id();
  es_profesor    boolean := coalesce(yo = old.profesor_id, false);
  es_solicitante boolean := coalesce(yo = old.solicitante_id, false);
  es_alumno      boolean := coalesce(yo = any (old.alumno_ids), false);
  permitido      boolean;
begin
  -- RNF-09: la versión la incrementa siempre el servidor.
  new.version := old.version + 1;
  new.actualizada_en := now();

  if yo is null then
    return new;  -- administrador
  end if;

  -- Datos base inmutables.
  if (new.id, new.solicitante_id, new.alumno_ids, new.profesor_id, new.duracion_min,
      new.proposito, new.proposito_otro, new.contexto, new.motivo, new.serie_id,
      new.creado_por, new.creada_en)
     is distinct from
     (old.id, old.solicitante_id, old.alumno_ids, old.profesor_id, old.duracion_min,
      old.proposito, old.proposito_otro, old.contexto, old.motivo, old.serie_id,
      old.creado_por, old.creada_en)
  then
    raise exception 'Los datos base de la cita no se pueden modificar.' using errcode = '42501';
  end if;
  -- Grupo, TT y equipo solo pueden quedar en null (ON DELETE SET NULL).
  if (new.grupo_id is distinct from old.grupo_id and new.grupo_id is not null)
     or (new.tt_id is distinct from old.tt_id and new.tt_id is not null)
     or (new.equipo_id is distinct from old.equipo_id and new.equipo_id is not null)
  then
    raise exception 'Los datos base de la cita no se pueden modificar.' using errcode = '42501';
  end if;

  -- Lugar y QR dinámico (RF-24): solo el profesor.
  if not es_profesor
     and (new.lugar, new.qr_token, new.qr_expira) is distinct from (old.lugar, old.qr_token, old.qr_expira)
  then
    raise exception 'Solo el profesor puede cambiar el lugar o el código QR.' using errcode = '42501';
  end if;

  -- Asistencia (RF-24): cada alumno solo se agrega a sí mismo.
  if new.asistentes is distinct from old.asistentes then
    if not (new.asistentes @> old.asistentes)
       or not (es_alumno or es_solicitante)
       or exists (select 1 from unnest(new.asistentes) a
                  where a <> all (old.asistentes) and a is distinct from yo)
    then
      raise exception 'Solo puedes registrar tu propia asistencia.' using errcode = '42501';
    end if;
  end if;

  -- Encuesta de cierre (RF-25, RN-09): cada parte agrega solo la suya.
  if new.cierres is distinct from old.cierres then
    if old.estado <> 'aceptada'
       or not (new.cierres @> old.cierres)
       or not (es_profesor or es_solicitante
               or (old.solicitante_id = old.profesor_id and es_alumno))
       or exists (select 1 from jsonb_array_elements(new.cierres) e
                  where not (old.cierres @> jsonb_build_array(e))
                    and (e ->> 'usuario_id') is distinct from yo)
    then
      raise exception 'Solo puedes registrar tu propia encuesta de cierre.' using errcode = '42501';
    end if;
  end if;

  -- Transiciones de estado (RF-20).
  if new.estado is distinct from old.estado then
    permitido := case
      -- El profesor acepta o rechaza (con contrapropuesta opcional).
      when old.estado = 'pendiente' and new.estado in ('aceptada', 'rechazada') then
        es_profesor
      -- Quien solicitó acepta la contrapropuesta.
      when old.estado = 'rechazada' and new.estado = 'aceptada' then
        es_solicitante and new.fecha_hora = old.propuesta_fecha
      -- Profesor o responsable proponen otro horario.
      when old.estado = 'aceptada' and new.estado = 'reagendada' then
        (es_profesor or es_solicitante)
        and new.propuesta_fecha is not null and new.propuesta_de_id = yo
      -- La contraparte acepta (nueva fecha) o rechaza (fecha original).
      when old.estado = 'reagendada' and new.estado = 'aceptada' then
        (case when old.propuesta_de_id = old.profesor_id then es_solicitante else es_profesor end)
        and new.fecha_hora in (old.fecha_hora, old.propuesta_fecha)
      -- Cancelación (profesor/responsable) o reporte de no realizada (alumno).
      when new.estado = 'cancelada' and old.estado not in ('cancelada', 'finalizada') then
        es_profesor or es_solicitante or (es_alumno and old.estado = 'aceptada')
      -- Cierre mutuo: ya respondieron el profesor y la otra parte.
      when old.estado = 'aceptada' and new.estado = 'finalizada' then
        exists (select 1 from jsonb_array_elements(new.cierres) e
                where e ->> 'usuario_id' = old.profesor_id)
        and exists (select 1 from jsonb_array_elements(new.cierres) e
                    where e ->> 'usuario_id' <> old.profesor_id)
      else false
    end;
    if not coalesce(permitido, false) then
      raise exception 'No puedes cambiar la cita de "%" a "%".', old.estado, new.estado
        using errcode = '42501';
    end if;
  elsif (new.fecha_hora, new.respuesta, new.propuesta_fecha, new.propuesta_de_id)
        is distinct from
        (old.fecha_hora, old.respuesta, old.propuesta_fecha, old.propuesta_de_id)
  then
    raise exception 'La fecha o la respuesta solo cambian junto con el estado de la cita.'
      using errcode = '42501';
  end if;

  if new.fecha_hora is distinct from old.fecha_hora
     and not (new.estado = 'aceptada' and old.estado in ('rechazada', 'reagendada'))
  then
    raise exception 'La fecha solo cambia al aceptar una contrapropuesta o reagenda.'
      using errcode = '42501';
  end if;
  if new.propuesta_de_id is distinct from old.propuesta_de_id
     and new.propuesta_de_id is distinct from yo and new.propuesta_de_id is not null
  then
    raise exception 'Solo puedes proponer horarios a tu nombre.' using errcode = '42501';
  end if;

  return new;
end;
$$;

drop trigger if exists citas_02_al_actualizar on public.citas;
create trigger citas_02_al_actualizar
  before update on public.citas
  for each row execute function public.citas_al_actualizar();

-- 4.9 citas: sin traslapes en la agenda del profesor (RNF-09) ------------------
-- Complementa el índice único (que solo detecta el mismo inicio): con un
-- candado transaccional por profesor revisa traslapes de intervalos, incluida
-- la propuesta de reagenda. Responde 23505 como el índice.
create or replace function public.citas_sin_traslape()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  activos constant text[] := array['pendiente', 'aceptada', 'reagendada'];
  previos timestamptz[];
begin
  if not (new.estado = any (activos)) then
    return new;
  end if;

  -- Si ya estaba activa y no ocupa horarios nuevos, no hace falta revisar.
  if tg_op = 'UPDATE' and old.estado = any (activos)
     and new.duracion_min = old.duracion_min then
    previos := array[old.fecha_hora,
                     case when old.estado = 'reagendada' then old.propuesta_fecha end];
    if new.fecha_hora = any (previos)
       and (new.estado <> 'reagendada' or new.propuesta_fecha is null
            or new.propuesta_fecha = any (previos)) then
      return new;
    end if;
  end if;

  perform pg_advisory_xact_lock(hashtextextended('escomeet.citas.' || new.profesor_id, 0));

  if exists (
    select 1
    from public.citas c
    cross join lateral (values (c.fecha_hora),
                               (case when c.estado = 'reagendada' then c.propuesta_fecha end)) o (inicio)
    cross join lateral (values (new.fecha_hora),
                               (case when new.estado = 'reagendada' then new.propuesta_fecha end)) n (inicio)
    where c.profesor_id = new.profesor_id
      and c.id <> new.id
      and c.estado = any (activos)
      and o.inicio < n.inicio + make_interval(mins => new.duracion_min)
      and n.inicio < o.inicio + make_interval(mins => c.duracion_min)
  ) then
    raise exception 'Ese horario acaba de ser reservado.' using errcode = 'unique_violation';
  end if;

  return new;
end;
$$;

drop trigger if exists citas_09_sin_traslape on public.citas;
create trigger citas_09_sin_traslape
  before insert or update on public.citas
  for each row execute function public.citas_sin_traslape();


-- =============================================================================
-- 5. FUNCIONES RPC
-- =============================================================================

-- Intervalos ocupados de un profesor (CitaRepositoryImpl.ocupadosDe). Devuelve
-- solo (cita_id, inicio, fin) de citas activas —incluida la propuesta de
-- reagenda— sin exponer alumnos, motivos ni ningún otro dato.
create or replace function public.ocupados_de_profesor(p_profesor text)
returns table (cita_id text, inicio timestamptz, fin timestamptz)
language sql
stable
security definer
set search_path = public
as $$
  select o.id_cita, o.ini, o.ini + make_interval(mins => o.dur)
  from (
    select c.id as id_cita, c.fecha_hora as ini, c.duracion_min as dur
    from public.citas c
    where c.profesor_id = p_profesor
      and c.estado in ('pendiente', 'aceptada', 'reagendada')
    union all
    select c.id, c.propuesta_fecha, c.duracion_min
    from public.citas c
    where c.profesor_id = p_profesor
      and c.estado = 'reagendada'
      and c.propuesta_fecha is not null
  ) o
  where auth.uid() is not null
    and o.ini + make_interval(mins => o.dur) > now() - interval '1 day'
  order by o.ini
$$;

-- Inicio de sesión con boleta / núm. de empleado (SupabaseAuthRepository):
-- traduce el identificador al correo de acceso. Se ejecuta ANTES de iniciar
-- sesión, por eso también la puede llamar `anon` (ver riesgos en README).
create or replace function public.correo_por_identificador(p_identificador text)
returns text
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(u.email::text, p.correo_institucional, p.correo)
  from public.perfiles p
  left join auth.users u
    on u.id = case
                when p.id ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
                then p.id::uuid
              end
  where p.identificador <> ''
    and upper(p.identificador) = upper(btrim(p_identificador))
  limit 1
$$;


-- =============================================================================
-- 6. ROW LEVEL SECURITY (RNF-08) — habilitado en TODAS las tablas
--    Todas las políticas son `to authenticated`; `anon` no tiene acceso.
--    Las llamadas a funciones van dentro de (select …) para evaluarse una
--    sola vez por consulta.
-- =============================================================================

alter table public.perfiles            enable row level security;
alter table public.materias            enable row level security;
alter table public.grupos              enable row level security;
alter table public.clases              enable row level security;
alter table public.inscripciones       enable row level security;
alter table public.franjas             enable row level security;
alter table public.edificios           enable row level security;
alter table public.trabajos_terminales enable row level security;
alter table public.equipos             enable row level security;
alter table public.citas               enable row level security;
alter table public.notificaciones      enable row level security;
alter table public.amistades           enable row level security;
alter table public.alertas             enable row level security;

-- perfiles -------------------------------------------------------------------
-- Lectura para cualquier autenticado: la necesitan el buscador de profesores
-- (RF-15), los nombres en citas/horarios y la importación de TT de la CATT.
-- OJO: así cualquiera ve también correo, situación laboral, etc. Ver la vista
-- `perfiles_publicos` (sección 7) para la alternativa que la oculta.
drop policy if exists "perfiles: leer autenticados" on public.perfiles;
create policy "perfiles: leer autenticados" on public.perfiles
  for select to authenticated
  using (true);

-- Insertar solo el propio perfil (normalmente lo crea el trigger de registro;
-- la app usa `upsert`, que exige esta política también al actualizar).
drop policy if exists "perfiles: crear el propio" on public.perfiles;
create policy "perfiles: crear el propio" on public.perfiles
  for insert to authenticated
  with check (id = (select public.mi_id()));

-- Editar solo el propio perfil; `rol` e identificador los protege el trigger
-- perfiles_proteger.
drop policy if exists "perfiles: editar el propio" on public.perfiles;
create policy "perfiles: editar el propio" on public.perfiles
  for update to authenticated
  using (id = (select public.mi_id()))
  with check (id = (select public.mi_id()));

-- materias -------------------------------------------------------------------
drop policy if exists "materias: leer autenticados" on public.materias;
create policy "materias: leer autenticados" on public.materias
  for select to authenticated
  using (true);

-- RF-07: cualquier usuario puede dar de alta una materia al capturar su horario.
drop policy if exists "materias: alta por autenticados" on public.materias;
create policy "materias: alta por autenticados" on public.materias
  for insert to authenticated
  with check ((select auth.uid()) is not null);

drop policy if exists "materias: corregir moderador" on public.materias;
create policy "materias: corregir moderador" on public.materias
  for update to authenticated
  using ((select public.mi_rol()) = 'moderador')
  with check ((select public.mi_rol()) = 'moderador');

-- grupos ---------------------------------------------------------------------
drop policy if exists "grupos: leer autenticados" on public.grupos;
create policy "grupos: leer autenticados" on public.grupos
  for select to authenticated
  using (true);

-- RF-07: alta por cualquier autenticado; `creado_por` lo fija el trigger.
drop policy if exists "grupos: alta propia" on public.grupos;
create policy "grupos: alta propia" on public.grupos
  for insert to authenticated
  with check (creado_por = (select public.mi_id()));

drop policy if exists "grupos: editar creador o profesor" on public.grupos;
create policy "grupos: editar creador o profesor" on public.grupos
  for update to authenticated
  using (creado_por = (select public.mi_id()) or profesor_id = (select public.mi_id()))
  with check (creado_por = (select public.mi_id()) or profesor_id = (select public.mi_id()));

-- Un profesor puede "reclamar" un grupo sin profesor (HorarioViewModel.agregar).
drop policy if exists "grupos: profesor reclama grupo sin profesor" on public.grupos;
create policy "grupos: profesor reclama grupo sin profesor" on public.grupos
  for update to authenticated
  using (profesor_id is null
         and (select public.mi_rol()) in ('profesor', 'directorExterno'))
  with check (profesor_id = (select public.mi_id()));

-- clases ---------------------------------------------------------------------
drop policy if exists "clases: leer autenticados" on public.clases;
create policy "clases: leer autenticados" on public.clases
  for select to authenticated
  using (true);

-- RF-07: el horario se construye entre todos. La app agrega sesiones a grupos
-- existentes ANTES de inscribir al alumno, por eso el alta no exige ser
-- creador/profesor del grupo. Editar y borrar sí (o ser moderador, RF-10).
drop policy if exists "clases: alta por autenticados" on public.clases;
create policy "clases: alta por autenticados" on public.clases
  for insert to authenticated
  with check ((select auth.uid()) is not null);

drop policy if exists "clases: editar profesor, creador o moderador" on public.clases;
create policy "clases: editar profesor, creador o moderador" on public.clases
  for update to authenticated
  using (
    (select public.mi_rol()) = 'moderador'
    or exists (select 1 from public.grupos g
               where g.id = grupo_id
                 and (g.creado_por = (select public.mi_id())
                      or g.profesor_id = (select public.mi_id())))
  )
  with check (
    (select public.mi_rol()) = 'moderador'
    or exists (select 1 from public.grupos g
               where g.id = grupo_id
                 and (g.creado_por = (select public.mi_id())
                      or g.profesor_id = (select public.mi_id())))
  );

drop policy if exists "clases: borrar profesor, creador o moderador" on public.clases;
create policy "clases: borrar profesor, creador o moderador" on public.clases
  for delete to authenticated
  using (
    (select public.mi_rol()) = 'moderador'
    or exists (select 1 from public.grupos g
               where g.id = grupo_id
                 and (g.creado_por = (select public.mi_id())
                      or g.profesor_id = (select public.mi_id())))
  );

-- inscripciones (RNF-08: el horario solo se comparte con amigos) -------------
-- Ve las inscripciones: el propio alumno; el profesor del grupo; los amigos
-- aceptados (horario del amigo, RF-26); y los compañeros del MISMO grupo (solo
-- revela "quién está en mi grupo", necesario para formar equipos). Nadie más
-- puede reconstruir el horario de otro alumno.
drop policy if exists "inscripciones: leer propias, amigos, grupo" on public.inscripciones;
create policy "inscripciones: leer propias, amigos, grupo" on public.inscripciones
  for select to authenticated
  using (
    alumno_id = (select public.mi_id())
    or alumno_id in (select public.mis_amigos())
    or grupo_id in (select public.mis_grupos())
  );

drop policy if exists "inscripciones: alta propia" on public.inscripciones;
create policy "inscripciones: alta propia" on public.inscripciones
  for insert to authenticated
  with check (alumno_id = (select public.mi_id()));

drop policy if exists "inscripciones: editar propia" on public.inscripciones;
create policy "inscripciones: editar propia" on public.inscripciones
  for update to authenticated
  using (alumno_id = (select public.mi_id()))
  with check (alumno_id = (select public.mi_id()));

drop policy if exists "inscripciones: baja propia" on public.inscripciones;
create policy "inscripciones: baja propia" on public.inscripciones
  for delete to authenticated
  using (alumno_id = (select public.mi_id()));

-- franjas (RF-16) --------------------------------------------------------------
drop policy if exists "franjas: leer autenticados" on public.franjas;
create policy "franjas: leer autenticados" on public.franjas
  for select to authenticated
  using (true);

drop policy if exists "franjas: alta del profesor" on public.franjas;
create policy "franjas: alta del profesor" on public.franjas
  for insert to authenticated
  with check (profesor_id = (select public.mi_id())
              and (select public.mi_rol()) in ('profesor', 'directorExterno'));

drop policy if exists "franjas: editar del profesor" on public.franjas;
create policy "franjas: editar del profesor" on public.franjas
  for update to authenticated
  using (profesor_id = (select public.mi_id()))
  with check (profesor_id = (select public.mi_id()));

drop policy if exists "franjas: borrar del profesor" on public.franjas;
create policy "franjas: borrar del profesor" on public.franjas
  for delete to authenticated
  using (profesor_id = (select public.mi_id()));

-- edificios (RF-11) -------------------------------------------------------------
drop policy if exists "edificios: leer autenticados" on public.edificios;
create policy "edificios: leer autenticados" on public.edificios
  for select to authenticated
  using (true);

-- El moderador reubica edificios con `upsert` (requiere INSERT y UPDATE).
drop policy if exists "edificios: alta moderador" on public.edificios;
create policy "edificios: alta moderador" on public.edificios
  for insert to authenticated
  with check ((select public.mi_rol()) = 'moderador');

drop policy if exists "edificios: editar moderador" on public.edificios;
create policy "edificios: editar moderador" on public.edificios
  for update to authenticated
  using ((select public.mi_rol()) = 'moderador')
  with check ((select public.mi_rol()) = 'moderador');

drop policy if exists "edificios: borrar moderador" on public.edificios;
create policy "edificios: borrar moderador" on public.edificios
  for delete to authenticated
  using ((select public.mi_rol()) = 'moderador');

-- trabajos_terminales -----------------------------------------------------------
drop policy if exists "tt: leer participantes o catt" on public.trabajos_terminales;
create policy "tt: leer participantes o catt" on public.trabajos_terminales
  for select to authenticated
  using (
    (select public.mi_rol()) = 'catt'
    or alumno_ids @> array[(select public.mi_id())]
    or director_ids @> array[(select public.mi_id())]
    or sinodal_ids @> array[(select public.mi_id())]
    or seguimiento_id = (select public.mi_id())
    or responsable_id = (select public.mi_id())
  );

-- RF-13/RF-14: la CATT o un profesor que participa en el TT.
drop policy if exists "tt: alta catt o profesor participante" on public.trabajos_terminales;
create policy "tt: alta catt o profesor participante" on public.trabajos_terminales
  for insert to authenticated
  with check (
    (select public.mi_rol()) = 'catt'
    or ((select public.mi_rol()) in ('profesor', 'directorExterno')
        and (director_ids @> array[(select public.mi_id())]
             or sinodal_ids @> array[(select public.mi_id())]
             or seguimiento_id = (select public.mi_id())))
  );

drop policy if exists "tt: editar catt o profesor participante" on public.trabajos_terminales;
create policy "tt: editar catt o profesor participante" on public.trabajos_terminales
  for update to authenticated
  using (
    (select public.mi_rol()) = 'catt'
    or ((select public.mi_rol()) in ('profesor', 'directorExterno')
        and (director_ids @> array[(select public.mi_id())]
             or sinodal_ids @> array[(select public.mi_id())]
             or seguimiento_id = (select public.mi_id())))
  )
  with check (
    (select public.mi_rol()) = 'catt'
    or ((select public.mi_rol()) in ('profesor', 'directorExterno')
        and (director_ids @> array[(select public.mi_id())]
             or sinodal_ids @> array[(select public.mi_id())]
             or seguimiento_id = (select public.mi_id())))
  );

drop policy if exists "tt: borrar catt" on public.trabajos_terminales;
create policy "tt: borrar catt" on public.trabajos_terminales
  for delete to authenticated
  using ((select public.mi_rol()) = 'catt');

-- equipos -------------------------------------------------------------------------
-- Los ven sus integrantes y el profesor con quien el equipo tiene citas.
drop policy if exists "equipos: leer integrantes" on public.equipos;
create policy "equipos: leer integrantes" on public.equipos
  for select to authenticated
  using (
    integrante_ids @> array[(select public.mi_id())]
    or lider_id = (select public.mi_id())
    or exists (select 1 from public.citas c
               where c.equipo_id = equipos.id and c.profesor_id = (select public.mi_id()))
  );

drop policy if exists "equipos: alta del lider" on public.equipos;
create policy "equipos: alta del lider" on public.equipos
  for insert to authenticated
  with check (lider_id = (select public.mi_id())
              and integrante_ids @> array[(select public.mi_id())]);

drop policy if exists "equipos: editar el lider" on public.equipos;
create policy "equipos: editar el lider" on public.equipos
  for update to authenticated
  using (lider_id = (select public.mi_id()))
  with check (lider_id = (select public.mi_id())
              and integrante_ids @> array[(select public.mi_id())]);

drop policy if exists "equipos: borrar el lider" on public.equipos;
create policy "equipos: borrar el lider" on public.equipos
  for delete to authenticated
  using (lider_id = (select public.mi_id()));

-- citas -------------------------------------------------------------------------
-- Solo los participantes ven la cita. Para la agenda de otro profesor se usa
-- la RPC ocupados_de_profesor, que no expone datos.
drop policy if exists "citas: leer participantes" on public.citas;
create policy "citas: leer participantes" on public.citas
  for select to authenticated
  using (
    profesor_id = (select public.mi_id())
    or solicitante_id = (select public.mi_id())
    or alumno_ids @> array[(select public.mi_id())]
  );

-- Alta: (a) solicitud de un alumno a un profesor/director, en estado
-- pendiente y con el solicitante entre los asistentes; o (b) convocatoria del
-- propio profesor (es solicitante y profesor a la vez).
drop policy if exists "citas: solicitar o convocar" on public.citas;
create policy "citas: solicitar o convocar" on public.citas
  for insert to authenticated
  with check (
    (
      solicitante_id = (select public.mi_id())
      and alumno_ids @> array[(select public.mi_id())]
      and estado = 'pendiente'
      and profesor_id <> (select public.mi_id())
      and public.atiende_citas(profesor_id)
    )
    or (
      profesor_id = (select public.mi_id())
      and solicitante_id = (select public.mi_id())
      and estado in ('pendiente', 'aceptada')
      and (select public.mi_rol()) in ('profesor', 'directorExterno')
    )
  );

-- Cambios: solo participantes. Qué puede cambiar cada uno lo valida el
-- trigger citas_al_actualizar. No hay política DELETE: las citas no se borran
-- (se cancelan), así se conserva el historial.
drop policy if exists "citas: actualizar participantes" on public.citas;
create policy "citas: actualizar participantes" on public.citas
  for update to authenticated
  using (
    profesor_id = (select public.mi_id())
    or solicitante_id = (select public.mi_id())
    or alumno_ids @> array[(select public.mi_id())]
  )
  with check (
    profesor_id = (select public.mi_id())
    or solicitante_id = (select public.mi_id())
    or alumno_ids @> array[(select public.mi_id())]
  );

-- notificaciones ------------------------------------------------------------------
-- El destinatario ve las suyas; quien envía ve las que envió (requisito del
-- `upsert` de la app; la bandeja de la app filtra por usuario_id).
drop policy if exists "notificaciones: leer propias o enviadas" on public.notificaciones;
create policy "notificaciones: leer propias o enviadas" on public.notificaciones
  for select to authenticated
  using (usuario_id = (select public.mi_id()) or emisor_id = (select public.mi_id()));

-- Alta: a mí mismo (recordatorios); a quien participa conmigo en la cita
-- referida; o, sin cita, a alguien con quien tengo una solicitud/amistad
-- (RF-26). Riesgo residual: un participante puede enviar textos arbitrarios
-- a los demás participantes de esa cita (spam acotado, sin suplantación:
-- `emisor_id` lo fija el servidor).
drop policy if exists "notificaciones: enviar a participantes o amigos" on public.notificaciones;
create policy "notificaciones: enviar a participantes o amigos" on public.notificaciones
  for insert to authenticated
  with check (
    usuario_id = (select public.mi_id())
    or (cita_id is not null and public.comparten_cita(cita_id, usuario_id))
    or (cita_id is null and exists (
          select 1 from public.amistades a
          where (a.de_id = (select public.mi_id()) and a.para_id = usuario_id)
             or (a.para_id = (select public.mi_id()) and a.de_id = usuario_id)))
  );

-- Solo el destinatario la marca como leída (el trigger impide cambiar el resto).
drop policy if exists "notificaciones: marcar propias" on public.notificaciones;
create policy "notificaciones: marcar propias" on public.notificaciones
  for update to authenticated
  using (usuario_id = (select public.mi_id()))
  with check (usuario_id = (select public.mi_id()));

drop policy if exists "notificaciones: borrar propias" on public.notificaciones;
create policy "notificaciones: borrar propias" on public.notificaciones
  for delete to authenticated
  using (usuario_id = (select public.mi_id()));

-- amistades (RF-26) -----------------------------------------------------------------
drop policy if exists "amistades: leer las mias" on public.amistades;
create policy "amistades: leer las mias" on public.amistades
  for select to authenticated
  using (de_id = (select public.mi_id()) or para_id = (select public.mi_id()));

-- Ver trigger amistades_validar_alta: un alta real exige de_id = yo y estado
-- pendiente; esta política es más amplia por el `upsert` del destinatario.
drop policy if exists "amistades: alta si participo" on public.amistades;
create policy "amistades: alta si participo" on public.amistades
  for insert to authenticated
  with check (de_id = (select public.mi_id()) or para_id = (select public.mi_id()));

-- Solo el destinatario acepta o rechaza.
drop policy if exists "amistades: responder destinatario" on public.amistades;
create policy "amistades: responder destinatario" on public.amistades
  for update to authenticated
  using (para_id = (select public.mi_id()))
  with check (para_id = (select public.mi_id()));

drop policy if exists "amistades: borrar cualquiera de los dos" on public.amistades;
create policy "amistades: borrar cualquiera de los dos" on public.amistades
  for delete to authenticated
  using (de_id = (select public.mi_id()) or para_id = (select public.mi_id()));

-- alertas (RF-21): solo las propias --------------------------------------------------
drop policy if exists "alertas: leer propias" on public.alertas;
create policy "alertas: leer propias" on public.alertas
  for select to authenticated
  using (usuario_id = (select public.mi_id()));

drop policy if exists "alertas: alta propia" on public.alertas;
create policy "alertas: alta propia" on public.alertas
  for insert to authenticated
  with check (usuario_id = (select public.mi_id())
              and exists (select 1 from public.citas c where c.id = cita_id));

drop policy if exists "alertas: editar propia" on public.alertas;
create policy "alertas: editar propia" on public.alertas
  for update to authenticated
  using (usuario_id = (select public.mi_id()))
  with check (usuario_id = (select public.mi_id()));

drop policy if exists "alertas: borrar propia" on public.alertas;
create policy "alertas: borrar propia" on public.alertas
  for delete to authenticated
  using (usuario_id = (select public.mi_id()));


-- =============================================================================
-- 7. VISTA OPCIONAL `perfiles_publicos` (RF-04: situación laboral ocultable)
-- =============================================================================
-- Hoy la app descarga `perfiles` completo, así que cualquier autenticado ve
-- todas sus columnas. Esta vista enmascara lo sensible:
--   * trabaja / horario_laboral: solo si mostrar_situacion_laboral o soy yo;
--   * correo personal: solo de profesores/directores, propio o para la CATT;
--   * boleta de alumnos: solo propia o para la CATT (importación de TT).
-- Para que la protección sea real hay que (1) que la app LEA perfiles desde
-- `perfiles_publicos` (seguiría escribiendo en `perfiles`) y (2) restringir la
-- lectura directa de la tabla con:
--
--   drop policy if exists "perfiles: leer autenticados" on public.perfiles;
--   create policy "perfiles: leer el propio o catt" on public.perfiles
--     for select to authenticated
--     using (id = (select public.mi_id()) or (select public.mi_rol()) = 'catt');
--
-- La vista se ejecuta con los permisos de su dueño (no security_invoker) para
-- seguir mostrando a todos aunque se aplique esa restricción; por eso filtra
-- `auth.uid() is not null` y solo se concede a `authenticated`. (El linter de
-- Supabase la marcará como "security definer view": es intencional.)
create or replace view public.perfiles_publicos as
select
  p.id,
  p.nombre,
  p.apodo,
  case when p.id = public.mi_id() or p.rol <> 'alumno' or public.mi_rol() = 'catt'
       then p.identificador else '' end as identificador,
  p.rol,
  p.turno,
  p.genero,
  case when p.id = public.mi_id() or p.rol in ('profesor', 'directorExterno')
            or public.mi_rol() = 'catt'
       then p.correo end as correo,
  p.correo_institucional,
  p.foto_path,
  case when p.id = public.mi_id() or p.mostrar_situacion_laboral
       then p.trabaja else false end as trabaja,
  case when p.id = public.mi_id() or p.mostrar_situacion_laboral
       then p.horario_laboral end as horario_laboral,
  p.mostrar_situacion_laboral,
  p.carrera,
  p.semestre,
  p.tutor_id,
  p.cubiculo,
  p.estado_profesor,
  p.anticipacion_horas,
  p.es_tutor
from public.perfiles p
where auth.uid() is not null;


-- =============================================================================
-- 8. PERMISOS (además de RLS)
-- =============================================================================
-- `anon` no toca ninguna tabla; `authenticated` solo DML (RLS decide qué filas).
do $$
declare
  t text;
begin
  foreach t in array array[
    'perfiles', 'materias', 'grupos', 'clases', 'inscripciones', 'franjas',
    'edificios', 'trabajos_terminales', 'equipos', 'citas', 'notificaciones',
    'amistades', 'alertas'
  ] loop
    execute format('revoke all on table public.%I from anon', t);
    execute format('grant select, insert, update, delete on table public.%I to authenticated', t);
    execute format('revoke truncate, references, trigger on table public.%I from authenticated', t);
    execute format('grant all on table public.%I to service_role', t);
  end loop;
end;
$$;

revoke all on table public.perfiles_publicos from anon;
grant select on table public.perfiles_publicos to authenticated;

-- Funciones auxiliares y RPC: solo usuarios autenticados…
revoke execute on function public.mi_id() from public, anon;
revoke execute on function public.mi_rol() from public, anon;
revoke execute on function public.atiende_citas(text) from public, anon;
revoke execute on function public.son_amigos(text, text) from public, anon;
revoke execute on function public.mis_amigos() from public, anon;
revoke execute on function public.mis_grupos() from public, anon;
revoke execute on function public.comparten_cita(text, text) from public, anon;
revoke execute on function public.ocupados_de_profesor(text) from public, anon;
grant execute on function public.mi_id() to authenticated, service_role;
grant execute on function public.mi_rol() to authenticated, service_role;
grant execute on function public.atiende_citas(text) to authenticated, service_role;
grant execute on function public.son_amigos(text, text) to authenticated, service_role;
grant execute on function public.mis_amigos() to authenticated, service_role;
grant execute on function public.mis_grupos() to authenticated, service_role;
grant execute on function public.comparten_cita(text, text) to authenticated, service_role;
grant execute on function public.ocupados_de_profesor(text) to authenticated, service_role;

-- …excepto la traducción de identificador a correo, que se usa antes del login.
revoke execute on function public.correo_por_identificador(text) from public;
grant execute on function public.correo_por_identificador(text) to anon, authenticated, service_role;

-- Las funciones de trigger no se llaman directamente.
revoke execute on function public.crear_perfil_de_usuario() from public, anon, authenticated;
revoke execute on function public.borrar_perfil_de_usuario() from public, anon, authenticated;
revoke execute on function public.perfiles_proteger() from public, anon, authenticated;
revoke execute on function public.grupos_proteger() from public, anon, authenticated;
revoke execute on function public.tt_proteger() from public, anon, authenticated;
revoke execute on function public.notificaciones_proteger() from public, anon, authenticated;
revoke execute on function public.amistades_validar_alta() from public, anon, authenticated;
revoke execute on function public.amistades_proteger() from public, anon, authenticated;
revoke execute on function public.citas_al_insertar() from public, anon, authenticated;
revoke execute on function public.citas_al_actualizar() from public, anon, authenticated;
revoke execute on function public.citas_sin_traslape() from public, anon, authenticated;


-- =============================================================================
-- 9. REALTIME (SyncService.tablasRealtime)
-- =============================================================================
-- Supabase Realtime respeta RLS: cada cliente solo recibe cambios de filas que
-- puede leer. La app solo usa el evento para volver a descargar la tabla.
do $$
declare
  t text;
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    create publication supabase_realtime;
  end if;
  foreach t in array array['citas', 'notificaciones', 'franjas', 'perfiles'] loop
    if not exists (
      select 1 from pg_publication_tables
      where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t
    ) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end;
$$;


-- =============================================================================
-- 10. DATOS SEMILLA OPCIONALES (catálogos)
-- =============================================================================
-- Quita los comentarios y ejecuta este bloque si quieres precargar el
-- catálogo de materias y los puntos del croquis (mismos valores que
-- lib/data/seed/seed_data.dart). Es re-ejecutable.
--
-- insert into public.materias (id, nombre, clave) values
--   ('M1',  'Cálculo',                                'ISC-101'),
--   ('M2',  'Física',                                 'ISC-102'),
--   ('M3',  'Programación Orientada a Objetos',       'ISC-201'),
--   ('M4',  'Química',                                'ISC-103'),
--   ('M5',  'Ética y Legislación',                    'ISC-104'),
--   ('M6',  'Estadística Descriptiva',                'LCD-101'),
--   ('M7',  'Programación para Ciencia de Datos',     'LCD-201'),
--   ('M8',  'Fundamentos de Ciencia de Datos',        'LCD-102'),
--   ('M9',  'Fundamentos de Inteligencia Artificial', 'IIA-301'),
--   ('M10', 'Algoritmos Bioinspirados',               'IIA-302'),
--   ('M11', 'Aprendizaje Automático',                 'IIA-401'),
--   ('M12', 'Bases de Datos',                         'LCD-301')
-- on conflict (id) do update set nombre = excluded.nombre, clave = excluded.clave;
--
-- -- Coordenadas relativas (0..1) sobre assets/croquis/croquis_escom.webp.
-- insert into public.edificios (id, nombre, x, y, pisos) values
--   ('E1',  'Edificio 1',               0.575, 0.310, 3),
--   ('E2',  'Edificio 2',               0.574, 0.858, 3),
--   ('E3',  'Edificio 3',               0.325, 0.310, 3),
--   ('E4',  'Edificio 4',               0.324, 0.858, 3),
--   ('E5',  'Edificio 5',               0.137, 0.585, 3),
--   ('LAB', 'Edificio de Laboratorios', 0.391, 0.585, 3),
--   ('GOB', 'Edificio de Gobierno',     0.759, 0.584, 2),
--   ('AUD', 'Auditorio',                0.888, 0.585, 1),
--   ('CAF', 'Cafetería',                0.057, 0.109, 1)
-- on conflict (id) do update
--   set nombre = excluded.nombre, x = excluded.x, y = excluded.y, pisos = excluded.pisos;


-- =============================================================================
-- ESCOMeet · Migración 2 (2026-12-09)
--   A. Registro seguro (RN-04, RNF-07, RNF-08)
--      * Profesor solo con correo institucional @ipn.mx (o autorizado por un
--        administrador en app_metadata).
--      * El perfil se crea hasta que el correo está CONFIRMADO: una cuenta sin
--        verificar no existe para la app (no aparece en el buscador, no aparta
--        su boleta y no tiene rol).
--      * Un usuario no puede darse de alta como profesor insertando su propio
--        perfil por la API.
--   B. Listas de grupo del profesor (RF-09) con RLS.
-- Re-ejecutable: create or replace / drop … if exists.
-- =============================================================================


-- =============================================================================
-- A. REGISTRO SEGURO
-- =============================================================================

-- ¿El correo permite el rol de profesor? Solo el dominio exacto ipn.mx
-- (no @alumno.ipn.mx ni subdominios).
create or replace function public.es_correo_profesor(p_correo text)
returns boolean
language sql
immutable
set search_path = public
as $$
  select coalesce(lower(btrim(p_correo)) ~ '^[^@[:space:]]+@ipn\.mx$', false)
$$;

-- Rol con el que se da de alta una cuenta. `raw_app_meta_data` solo lo puede
-- escribir un administrador (service_role); el usuario controla
-- `raw_user_meta_data`, así que de ahí solo se toma lo que pide.
create or replace function public.rol_para_alta(
  p_pedido text,
  p_correo text,
  p_app_meta jsonb
)
returns text
language sql
immutable
set search_path = public
as $$
  select case
    when p_pedido = 'profesor'
         and (public.es_correo_profesor(p_correo)
              or coalesce(p_app_meta ->> 'escomeet_rol', '') = 'profesor')
    then 'profesor'
    else 'alumno'
  end
$$;

-- Alta del perfil (auth.users → perfiles).
--   INSERT: valida y, si el correo aún no está confirmado, NO crea el perfil.
--   UPDATE de email_confirmed_at (null → fecha): crea el perfil.
-- Google y las cuentas creadas por un administrador con email_confirm llegan
-- ya confirmadas, así que su perfil se crea en el INSERT.
create or replace function public.crear_perfil_de_usuario()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  meta     jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_pedido text := coalesce(meta ->> 'rol', 'alumno');
  v_rol    text;
  v_ident  text := upper(btrim(coalesce(meta ->> 'identificador', '')));
  v_correo text := lower(btrim(new.email));
  v_inst   boolean;
  v_sem    text := meta ->> 'semestre';
begin
  v_rol := public.rol_para_alta(v_pedido, v_correo, new.raw_app_meta_data);

  if tg_op = 'INSERT' then
    -- Aviso temprano (la app ya lo valida): nadie se registra como profesor
    -- con un correo que no sea @ipn.mx.
    if v_pedido = 'profesor' and v_rol <> 'profesor' then
      raise exception 'Para registrarte como profesor usa tu correo institucional @ipn.mx.'
        using errcode = '42501';
    end if;
    if v_ident <> '' and exists (
      select 1 from public.perfiles p where upper(p.identificador) = v_ident
    ) then
      raise exception 'Ya existe una cuenta con esa boleta o número de empleado.'
        using errcode = 'unique_violation';
    end if;
    if new.email_confirmed_at is null then
      return new;  -- el perfil se crea al confirmar el correo
    end if;
  end if;

  -- Si otra cuenta confirmó primero esa boleta / número de empleado, el
  -- perfil se crea sin identificador (no se rompe la confirmación).
  if v_ident <> '' and exists (
    select 1 from public.perfiles p where upper(p.identificador) = v_ident
  ) then
    v_ident := '';
  end if;

  v_inst := coalesce(v_correo ~ '@([a-z0-9-]+\.)*ipn\.mx$', false);
  if v_correo is not null and exists (
    select 1 from public.perfiles p
    where lower(p.correo) = v_correo or lower(p.correo_institucional) = v_correo
  ) then
    v_correo := null;
  end if;

  insert into public.perfiles (
    id, nombre, identificador, rol, turno, genero,
    correo, correo_institucional, carrera, semestre
  ) values (
    new.id::text,
    coalesce(
      nullif(btrim(meta ->> 'nombre'), ''),
      nullif(btrim(meta ->> 'full_name'), ''),
      nullif(btrim(meta ->> 'name'), ''),
      nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
      'Usuario'
    ),
    v_ident,
    v_rol,
    case when meta ->> 'turno' in ('matutino', 'vespertino', 'mixto')
         then meta ->> 'turno' else 'matutino' end,
    case when meta ->> 'genero' in ('masculino', 'femenino', 'noEspecificado')
         then meta ->> 'genero' else 'noEspecificado' end,
    case when v_inst then null else v_correo end,
    case when v_inst then v_correo else null end,
    case when v_rol = 'alumno' and meta ->> 'carrera' in ('isc', 'lcd', 'iia')
         then meta ->> 'carrera' end,
    case when v_rol = 'alumno' and v_sem ~ '^\d{1,2}$' and v_sem::int between 1 and 12
         then v_sem::int end
  )
  on conflict (id) do nothing;

  return new;
end;
$$;

drop trigger if exists escomeet_al_crear_usuario on auth.users;
create trigger escomeet_al_crear_usuario
  after insert on auth.users
  for each row execute function public.crear_perfil_de_usuario();

drop trigger if exists escomeet_al_confirmar_correo on auth.users;
create trigger escomeet_al_confirmar_correo
  after update of email_confirmed_at on auth.users
  for each row
  when (old.email_confirmed_at is null and new.email_confirmed_at is not null)
  execute function public.crear_perfil_de_usuario();

-- Rol permitido cuando el propio usuario inserta su perfil por la API (la
-- política "perfiles: crear el propio"). Antes bastaba con pedir 'profesor'.
create or replace function public.rol_de_alta_propia(p_pedido text)
returns text
language sql
stable
security definer
set search_path = public
as $$
  select coalesce((
    select public.rol_para_alta(p_pedido, u.email, u.raw_app_meta_data)
    from auth.users u
    where u.id = auth.uid() and u.email_confirmed_at is not null
  ), 'alumno')
$$;

create or replace function public.perfiles_proteger()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if auth.uid() is null then
    return new;  -- administrador o trigger de registro
  end if;
  if tg_op = 'INSERT' then
    -- En el `upsert` del propio perfil se conserva el rol vigente; en un alta
    -- real solo alumno, o profesor con correo @ipn.mx confirmado.
    new.rol := coalesce(
      case when new.id = public.mi_id() then public.mi_rol() end,
      public.rol_de_alta_propia(new.rol)
    );
  else
    new.rol := old.rol;
    if old.identificador <> '' then
      new.identificador := old.identificador;
    end if;
  end if;
  return new;
end;
$$;

-- Perfiles que el trigger anterior creó para cuentas sin confirmar.
delete from public.perfiles p
using auth.users u
where u.id::text = p.id
  and u.email_confirmed_at is null;

revoke execute on function public.crear_perfil_de_usuario() from public, anon, authenticated;
revoke execute on function public.perfiles_proteger() from public, anon, authenticated;
revoke execute on function public.rol_de_alta_propia(text) from public, anon;
grant execute on function public.rol_de_alta_propia(text) to authenticated, service_role;
grant execute on function public.es_correo_profesor(text) to authenticated, service_role;
grant execute on function public.rol_para_alta(text, text, jsonb) to authenticated, service_role;


-- =============================================================================
-- B. LISTAS DE GRUPO (RF-09)
--    El profesor sube o captura la lista (boleta, nombre) de cada grupo suyo.
--    Solo él la ve completa; cada alumno ve únicamente las filas con su
--    boleta (para saber en qué grupos aparece). RNF-08.
-- =============================================================================

create table if not exists public.listas_grupo (
  id         text primary key,                 -- '<grupo>_<boleta>'
  grupo_id   text not null references public.grupos (id) on delete cascade,
  boleta     text not null,
  nombre     text not null check (btrim(nombre) <> ''),
  creado_por text references public.perfiles (id) on delete set null,
  constraint listas_grupo_boleta_chk
    check (boleta ~ '^(\d{10}|DAE63[A-Z0-9]\d{4})$'),
  constraint listas_grupo_grupo_boleta_key unique (grupo_id, boleta)
);

create index if not exists listas_grupo_boleta_idx on public.listas_grupo (boleta);

-- Boleta / número de empleado del usuario autenticado.
create or replace function public.mi_identificador()
returns text
language sql
stable
security definer
set search_path = public
as $$
  select nullif(upper(p.identificador), '')
  from public.perfiles p
  where p.id = auth.uid()::text
$$;

-- ¿El usuario autenticado es el profesor del grupo?
create or replace function public.es_profesor_del_grupo(p_grupo text)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.grupos g
    where g.id = p_grupo and g.profesor_id = auth.uid()::text
  )
$$;

-- `creado_por` lo fija el servidor.
create or replace function public.listas_grupo_proteger()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if auth.uid() is null then
    return new;
  end if;
  new.boleta := upper(btrim(new.boleta));
  new.nombre := btrim(new.nombre);
  if tg_op = 'INSERT' then
    new.creado_por := public.mi_id();
  else
    new.creado_por := old.creado_por;
  end if;
  return new;
end;
$$;

drop trigger if exists listas_grupo_proteger on public.listas_grupo;
create trigger listas_grupo_proteger
  before insert or update on public.listas_grupo
  for each row execute function public.listas_grupo_proteger();

alter table public.listas_grupo enable row level security;

drop policy if exists "listas: leer profesor o el propio alumno" on public.listas_grupo;
create policy "listas: leer profesor o el propio alumno" on public.listas_grupo
  for select to authenticated
  using (
    (select public.es_profesor_del_grupo(grupo_id))
    or ((select public.mi_rol()) = 'alumno' and boleta = (select public.mi_identificador()))
  );

drop policy if exists "listas: alta del profesor" on public.listas_grupo;
create policy "listas: alta del profesor" on public.listas_grupo
  for insert to authenticated
  with check ((select public.es_profesor_del_grupo(grupo_id)));

drop policy if exists "listas: editar del profesor" on public.listas_grupo;
create policy "listas: editar del profesor" on public.listas_grupo
  for update to authenticated
  using ((select public.es_profesor_del_grupo(grupo_id)))
  with check ((select public.es_profesor_del_grupo(grupo_id)));

drop policy if exists "listas: borrar del profesor" on public.listas_grupo;
create policy "listas: borrar del profesor" on public.listas_grupo
  for delete to authenticated
  using ((select public.es_profesor_del_grupo(grupo_id)));

revoke all on table public.listas_grupo from anon;
grant select, insert, update, delete on table public.listas_grupo to authenticated;
revoke truncate, references, trigger on table public.listas_grupo from authenticated;
grant all on table public.listas_grupo to service_role;

revoke execute on function public.mi_identificador() from public, anon;
revoke execute on function public.es_profesor_del_grupo(text) from public, anon;
revoke execute on function public.listas_grupo_proteger() from public, anon, authenticated;
grant execute on function public.mi_identificador() to authenticated, service_role;
grant execute on function public.es_profesor_del_grupo(text) to authenticated, service_role;
