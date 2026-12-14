BEGIN;

-- =====================================================
-- KRONO: REGISTRO Y VALIDACION DEL PLAN DE ESTUDIOS
-- =====================================================

-- 1. Permitir consultar carreras antes de iniciar sesion.

GRANT SELECT ON public.carreras TO anon;

CREATE POLICY carreras_lectura_publica
ON public.carreras
FOR SELECT
TO anon
USING (true);


-- 2. Permitir consultar solamente planes activos
-- antes de iniciar sesion.

GRANT SELECT ON public.planes_estudio TO anon;

CREATE POLICY planes_activos_lectura_publica
ON public.planes_estudio
FOR SELECT
TO anon
USING (activo = true);


-- 3. Validar la informacion academica del perfil.

CREATE OR REPLACE FUNCTION public.validar_plan_perfil()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_plan public.planes_estudio%ROWTYPE;
BEGIN

    -- Los usuarios que no son alumnos no tienen
    -- un plan de estudios personal.

    IF NEW.rol <> 'alumno' THEN
        IF NEW.plan_id IS NOT NULL THEN
            RAISE EXCEPTION
                'Solamente los alumnos pueden tener un plan de estudios.'
                USING ERRCODE = '23514';
        END IF;

        RETURN NEW;
    END IF;

    -- Compatibilidad temporal con cuentas anteriores
    -- y registros mediante Google.

    IF NEW.plan_id IS NULL THEN
        RETURN NEW;
    END IF;

    SELECT *
    INTO v_plan
    FROM public.planes_estudio
    WHERE id = NEW.plan_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'El plan de estudios seleccionado no existe.'
            USING ERRCODE = '23514';
    END IF;

    -- Validar que el plan corresponda a la carrera.

    IF NEW.carrera IS NULL
       OR upper(NEW.carrera) <> v_plan.carrera_id THEN

        RAISE EXCEPTION
            'El plan de estudios no corresponde a la carrera.'
            USING ERRCODE = '23514';

    END IF;

    -- No asignar planes desactivados.
    -- Conservar asignaciones anteriores.

    IF NOT v_plan.activo THEN

        IF TG_OP = 'INSERT' THEN
            RAISE EXCEPTION
                'El plan de estudios no se encuentra activo.'
                USING ERRCODE = '23514';

        ELSIF NEW.plan_id IS DISTINCT FROM OLD.plan_id THEN
            RAISE EXCEPTION
                'El plan de estudios no se encuentra activo.'
                USING ERRCODE = '23514';
        END IF;

    END IF;

    -- Validar el nivel o semestre.

    IF NEW.semestre IS NULL
       OR NEW.semestre < 1
       OR NEW.semestre > v_plan.total_etapas THEN

        RAISE EXCEPTION
            'El nivel o semestre no corresponde al plan de estudios.'
            USING ERRCODE = '23514';

    END IF;

    RETURN NEW;

END;
$$;


-- 4. Aplicar la validacion al crear o modificar perfiles.

DROP TRIGGER IF EXISTS krono_validar_plan_perfil
ON public.perfiles;

CREATE TRIGGER krono_validar_plan_perfil
BEFORE INSERT OR UPDATE OF
    carrera,
    plan_id,
    semestre,
    rol
ON public.perfiles
FOR EACH ROW
EXECUTE FUNCTION public.validar_plan_perfil();


-- 5. Actualizar la funcion de registro existente.

CREATE OR REPLACE FUNCTION public.crear_perfil_de_usuario()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE

    meta jsonb := coalesce(
        new.raw_user_meta_data,
        '{}'::jsonb
    );

    v_pedido text := coalesce(
        meta ->> 'rol',
        'alumno'
    );

    v_rol text;

    v_ident text := upper(
        btrim(coalesce(meta ->> 'identificador', ''))
    );

    v_correo text := lower(btrim(new.email));

    v_inst boolean;

    v_sem text := meta ->> 'semestre';

    v_carrera text;

    v_plan_id text := nullif(
        btrim(meta ->> 'plan_id'),
        ''
    );

    v_plan public.planes_estudio%ROWTYPE;

BEGIN

    v_rol := public.rol_para_alta(
        v_pedido,
        v_correo,
        new.raw_app_meta_data
    );

    -- Conservar la validacion del correo del profesor.

    IF tg_op = 'INSERT' THEN

        IF v_pedido = 'profesor'
           AND v_rol <> 'profesor' THEN

            RAISE EXCEPTION
                'Para registrarte como profesor usa tu correo institucional @ipn.mx.'
                USING ERRCODE = '42501';

        END IF;

        IF v_ident <> '' AND EXISTS (
            SELECT 1
            FROM public.perfiles p
            WHERE upper(p.identificador) = v_ident
        ) THEN

            RAISE EXCEPTION
                'Ya existe una cuenta con esa boleta o número de empleado.'
                USING ERRCODE = 'unique_violation';

        END IF;

    END IF;


    -- Validar la informacion academica.

    IF v_rol = 'alumno' THEN

        IF meta ->> 'carrera' IN ('isc', 'lcd', 'iia') THEN
            v_carrera := meta ->> 'carrera';
        END IF;

        IF v_plan_id IS NOT NULL THEN

            SELECT *
            INTO v_plan
            FROM public.planes_estudio
            WHERE id = v_plan_id;

            IF NOT FOUND THEN

                RAISE EXCEPTION
                    'El plan de estudios seleccionado no existe.'
                    USING ERRCODE = '23514';

            END IF;

            IF NOT v_plan.activo THEN

                RAISE EXCEPTION
                    'El plan de estudios no se encuentra activo.'
                    USING ERRCODE = '23514';

            END IF;

            IF v_carrera IS NULL
               OR upper(v_carrera) <> v_plan.carrera_id THEN

                RAISE EXCEPTION
                    'El plan de estudios no corresponde a la carrera.'
                    USING ERRCODE = '23514';

            END IF;

            IF v_sem IS NULL
               OR v_sem !~ '^[0-9]{1,2}$' THEN

                RAISE EXCEPTION
                    'Selecciona un nivel o semestre válido.'
                    USING ERRCODE = '23514';

            END IF;

            IF v_sem::int NOT BETWEEN 1 AND v_plan.total_etapas THEN

                RAISE EXCEPTION
                    'El nivel o semestre no corresponde al plan.'
                    USING ERRCODE = '23514';

            END IF;

        END IF;

    ELSE

        v_plan_id := NULL;
        v_carrera := NULL;

    END IF;


    -- Conservar la confirmacion por correo.

    IF tg_op = 'INSERT' THEN

        IF new.email_confirmed_at IS NULL THEN
            RETURN new;
        END IF;

    END IF;


    -- Conservar la resolucion de identificadores duplicados.

    IF v_ident <> '' AND EXISTS (
        SELECT 1
        FROM public.perfiles p
        WHERE upper(p.identificador) = v_ident
    ) THEN

        v_ident := '';

    END IF;


    -- Identificar correo institucional.

    v_inst := coalesce(
        v_correo ~ '@([a-z0-9-]+\.)*ipn\.mx$',
        false
    );

    IF v_correo IS NOT NULL AND EXISTS (
        SELECT 1
        FROM public.perfiles p
        WHERE lower(p.correo) = v_correo
           OR lower(p.correo_institucional) = v_correo
    ) THEN

        v_correo := NULL;

    END IF;


    -- Crear el perfil incluyendo el plan de estudios.

    INSERT INTO public.perfiles (

        id,
        nombre,
        identificador,
        rol,
        turno,
        genero,
        correo,
        correo_institucional,
        carrera,
        semestre,
        plan_id

    ) VALUES (

        new.id::text,

        coalesce(
            nullif(btrim(meta ->> 'nombre'), ''),
            nullif(btrim(meta ->> 'full_name'), ''),
            nullif(btrim(meta ->> 'name'), ''),
            nullif(
                split_part(coalesce(new.email, ''), '@', 1),
                ''
            ),
            'Usuario'
        ),

        v_ident,

        v_rol,

        CASE
            WHEN meta ->> 'turno'
                IN ('matutino', 'vespertino', 'mixto')
            THEN meta ->> 'turno'
            ELSE 'matutino'
        END,

        CASE
            WHEN meta ->> 'genero'
                IN ('masculino', 'femenino', 'noEspecificado')
            THEN meta ->> 'genero'
            ELSE 'noEspecificado'
        END,

        CASE
            WHEN v_inst THEN NULL
            ELSE v_correo
        END,

        CASE
            WHEN v_inst THEN v_correo
            ELSE NULL
        END,

        v_carrera,

        CASE
            WHEN v_rol = 'alumno'
             AND v_sem ~ '^[0-9]{1,2}$'
            THEN
                CASE
                    WHEN v_sem::int BETWEEN 1 AND 12
                    THEN v_sem::int
                END
        END,

        v_plan_id

    )

    ON CONFLICT (id) DO NOTHING;

    RETURN new;

END;
$function$;

COMMIT;