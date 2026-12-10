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
