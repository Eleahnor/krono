BEGIN;

-- 1. Catálogo de carreras
CREATE TABLE public.carreras (
    id text PRIMARY KEY,
    nombre text NOT NULL UNIQUE
);

-- 2. Planes de estudio
CREATE TABLE public.planes_estudio (
    id text PRIMARY KEY,
    carrera_id text NOT NULL
        REFERENCES public.carreras(id),
    anio integer NOT NULL,
    organizacion text NOT NULL
        CHECK (organizacion IN ('nivel', 'semestre')),
    total_etapas integer NOT NULL
        CHECK (total_etapas > 0),
    UNIQUE (carrera_id, anio)
);

-- 3. Materias por plan de estudios
CREATE TABLE public.plan_materias (
    id text PRIMARY KEY,
    plan_id text NOT NULL
        REFERENCES public.planes_estudio(id),
    materia_id text NOT NULL
        REFERENCES public.materias(id),
    etapa integer NOT NULL CHECK (etapa > 0),
    tipo text NOT NULL DEFAULT 'obligatoria'
        CHECK (tipo IN (
            'obligatoria',
            'optativa',
            'electiva'
        )),
    UNIQUE (plan_id, materia_id, etapa)
);

-- 4. Periodos escolares
CREATE TABLE public.periodos_escolares (
    id text PRIMARY KEY,
    nombre text NOT NULL,
    fecha_inicio date NOT NULL,
    fecha_fin date NOT NULL,
    activo boolean NOT NULL DEFAULT false,
    CHECK (fecha_fin >= fecha_inicio)
);

-- 5. Grupos académicos
CREATE TABLE public.grupos_academicos (
    id text PRIMARY KEY,
    clave text NOT NULL,
    periodo_id text NOT NULL
        REFERENCES public.periodos_escolares(id),
    plan_id text
        REFERENCES public.planes_estudio(id),
    UNIQUE (clave, periodo_id)
);

-- 6. Ampliación de las tablas existentes
ALTER TABLE public.perfiles
    ADD COLUMN plan_id text
        REFERENCES public.planes_estudio(id);

ALTER TABLE public.grupos
    ADD COLUMN grupo_academico_id text
        REFERENCES public.grupos_academicos(id);

CREATE INDEX idx_perfiles_plan
    ON public.perfiles(plan_id);

CREATE INDEX idx_grupos_academico
    ON public.grupos(grupo_academico_id);

-- 7. Catálogos iniciales
INSERT INTO public.carreras (id, nombre)
VALUES
    ('ISC', 'Ingeniería en Sistemas Computacionales'),
    ('IIA', 'Ingeniería en Inteligencia Artificial'),
    ('LCD', 'Licenciatura en Ciencia de Datos');

INSERT INTO public.planes_estudio (
    id,
    carrera_id,
    anio,
    organizacion,
    total_etapas
)
VALUES
    ('ISC2009', 'ISC', 2009, 'nivel', 5),
    ('ISC2020', 'ISC', 2020, 'semestre', 8),
    ('IIA2020', 'IIA', 2020, 'semestre', 8),
    ('LCD2020', 'LCD', 2020, 'semestre', 8);

-- 8. Seguridad
ALTER TABLE public.carreras
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.planes_estudio
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.plan_materias
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.periodos_escolares
    ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.grupos_academicos
    ENABLE ROW LEVEL SECURITY;

GRANT SELECT ON
    public.carreras,
    public.planes_estudio,
    public.plan_materias,
    public.periodos_escolares,
    public.grupos_academicos
TO authenticated;

CREATE POLICY carreras_lectura
ON public.carreras
FOR SELECT TO authenticated
USING (true);

CREATE POLICY planes_lectura
ON public.planes_estudio
FOR SELECT TO authenticated
USING (true);

CREATE POLICY plan_materias_lectura
ON public.plan_materias
FOR SELECT TO authenticated
USING (true);

CREATE POLICY periodos_lectura
ON public.periodos_escolares
FOR SELECT TO authenticated
USING (true);

CREATE POLICY grupos_academicos_lectura
ON public.grupos_academicos
FOR SELECT TO authenticated
USING (true);

COMMIT;